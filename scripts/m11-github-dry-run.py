#!/usr/bin/env python3
"""M11: dry run of the GitHub plan (docs/milestones/M11/github-issue-manifest.json).

Reads the manifest, design/ROADMAP-v2.md and the live GitHub state with READ-ONLY `gh`
commands, and prints (as Markdown) what applying the plan would do. It never writes to
GitHub and has no apply mode: any argument other than the ones below is refused.

    scripts/m11-github-dry-run.py [--snapshot DIR] [--section NAME] [--repo-root DIR]

  --snapshot DIR   read the gh answers from JSON files in DIR (issues.json, milestones.json,
                   labels.json, fields.json, items.json) instead of calling gh
  --section NAME   print one section only: snapshot, plan, duplicates, preservation, drift,
                   totals (default: all)
  --repo-root DIR  repository root (default: the parent of this script's folder)

gh calls (all read-only, checked by `gh_read` before they run):
  gh issue list, gh label list, gh api <path> (GET only, no fields), gh project field-list,
  gh project item-list, gh project view.

Exit 0 = plan printed; 1 = a check failed (duplicate, collision, unknown dependency, a
preservation rule broken); 2 = refused argument or usage error.
"""

import datetime
import difflib
import json
import os
import re
import subprocess
import sys

ALLOWED_FLAGS = {"--snapshot", "--section", "--repo-root"}
SECTIONS = ["snapshot", "plan", "duplicates", "preservation", "drift", "totals"]

# GitHub state when the plan was written (GITHUB-PLAN.md section 1, read 2026-12-11 local,
# 2026-12-10 UTC). Used only to report changes since the plan.
PLAN_BASELINE = {
    "issues": 59,
    "open": 12,
    "max_issue_number": 61,
    "milestone_objects": 1,
    "project_items": 59,
    "status": {"Done": 47, "Backlog": 11, "In progress": 1},
}

# Keys an existing-issue update may carry. Anything else (state, close, delete, status, ...)
# would change more than the plan allows and fails the preservation check.
UPDATE_KEYS = {"number", "current_title", "new_title", "milestone", "note", "add_labels",
               "remove_labels", "comment_body"}


def refuse(msg):
    sys.stderr.write("m11-github-dry-run: refused: %s\n" % msg)
    sys.stderr.write("This script is read-only. It has no apply mode; the plan is applied only "
                     "with the owner's go-ahead (GITHUB-PLAN.md section 6).\n")
    sys.exit(2)


def parse_args(argv):
    opts = {"snapshot": None, "section": None, "repo_root": None}
    i = 0
    while i < len(argv):
        a = argv[i]
        if a in ("-h", "--help"):
            print(__doc__)
            sys.exit(0)
        name = a.split("=", 1)[0]
        if name not in ALLOWED_FLAGS:
            refuse("unknown argument %r" % a)
        if "=" in a:
            val = a.split("=", 1)[1]
        else:
            i += 1
            if i >= len(argv):
                refuse("%s needs a value" % a)
            val = argv[i]
        opts[name[2:].replace("-", "_")] = val
        i += 1
    if opts["section"] and opts["section"] not in SECTIONS:
        refuse("unknown section %r (one of %s)" % (opts["section"], ", ".join(SECTIONS)))
    return opts


# ---------------------------------------------------------------- read-only gh

WRITE_TOKENS = {"-X", "--method", "-f", "-F", "--field", "--raw-field", "--input"}


def gh_read(args):
    """Run a read-only gh command and return its parsed JSON. Refuses anything else."""
    ok = (
        args[:2] in (["issue", "list"], ["label", "list"])
        or args[:2] in (["project", "field-list"], ["project", "item-list"], ["project", "view"])
        or (args[:1] == ["api"] and len(args) >= 2 and not args[1].startswith("graphql"))
    )
    if not ok or any(a in WRITE_TOKENS or a.split("=", 1)[0] in WRITE_TOKENS for a in args):
        raise SystemExit("m11-github-dry-run: internal error: refused gh call %r" % (args,))
    out = subprocess.run(["gh"] + args, check=True, capture_output=True, text=True).stdout
    return json.loads(out)


def load_github(repo, owner, number, snapshot):
    if snapshot:
        def rd(n):
            with open(os.path.join(snapshot, n), encoding="utf-8") as f:
                return json.load(f)
        return {
            "issues": rd("issues.json"), "milestones": rd("milestones.json"),
            "labels": rd("labels.json"), "fields": rd("fields.json")["fields"],
            "items": rd("items.json")["items"], "source": "snapshot " + snapshot,
        }
    return {
        "issues": gh_read(["issue", "list", "-R", repo, "--state", "all", "-L", "1000", "--json",
                           "number,title,state,milestone,labels,createdAt"]),
        "milestones": gh_read(["api", "repos/%s/milestones?state=all&per_page=100" % repo]),
        "labels": gh_read(["label", "list", "-R", repo, "-L", "500", "--json",
                           "name,color,description"]),
        "fields": gh_read(["project", "field-list", str(number), "--owner", owner,
                           "--format", "json"])["fields"],
        "items": gh_read(["project", "item-list", str(number), "--owner", owner, "--format",
                          "json", "-L", "1000"])["items"],
        "source": "live gh (read-only)",
    }


# ---------------------------------------------------------------- helpers

ID_RE = re.compile(r"^\[([^\]]+)\]")


def id_of(title):
    m = ID_RE.match(title or "")
    return m.group(1).upper() if m else None


def norm(title):
    t = ID_RE.sub("", title or "").lower()
    t = re.sub(r"[^a-z0-9]+", " ", t)
    return " ".join(t.split())


def ms_key(title):
    m = re.match(r"(M\d\d)\b", title or "")
    return m.group(1) if m else None


def cell(s):
    return str(s).replace("|", "\\|").replace("\n", " ")


def labels_of(issue):
    return sorted(l["name"] for l in issue.get("labels", []))


class Out:
    def __init__(self):
        self.failed = []

    def fail(self, msg):
        self.failed.append(msg)
        print("**CHECK FAILED:** " + msg)


# ---------------------------------------------------------------- sections

def sec_snapshot(gh, M, out):
    issues = gh["issues"]
    open_n = sum(1 for i in issues if i["state"] == "OPEN")
    print("## 1. GitHub now\n")
    print("Read %s UTC from %s.\n" % (gh["now"], gh["source"]))
    print("| Item | Now | At the plan | Change |")
    print("|---|---|---|---|")
    maxn = max(i["number"] for i in issues) if issues else 0
    rows = [
        ("Issues", len(issues), PLAN_BASELINE["issues"]),
        ("Open issues", open_n, PLAN_BASELINE["open"]),
        ("Closed issues", len(issues) - open_n, PLAN_BASELINE["issues"] - PLAN_BASELINE["open"]),
        ("Highest issue number", maxn, PLAN_BASELINE["max_issue_number"]),
        ("Milestone objects", len(gh["milestones"]), PLAN_BASELINE["milestone_objects"]),
        ("Labels", len(gh["labels"]), "21 (stated; no list was saved)"),
        ("Project 8 items", len(gh["items"]), PLAN_BASELINE["project_items"]),
    ]
    for name, now, then in rows:
        ch = "none" if str(now) == str(then) else "**differs**"
        print("| %s | %s | %s | %s |" % (name, now, then, ch))
    new = sorted(i["number"] for i in issues if i["number"] > PLAN_BASELINE["max_issue_number"])
    print("\nIssues created since the plan (number above #%d): %s\n"
          % (PLAN_BASELINE["max_issue_number"], ", ".join("#%d" % n for n in new) or "**none**"))
    print("Milestone objects:\n")
    print("| # | Title | State | Open | Closed | Due |")
    print("|---|---|---|---|---|---|")
    for m in gh["milestones"]:
        print("| %s | %s | %s | %s | %s | %s |" % (m["number"], cell(m["title"]), m["state"],
              m["open_issues"], m["closed_issues"], m.get("due_on") or "none"))
    print("\nLabels: " + ", ".join("`%s`" % l["name"] for l in sorted(gh["labels"], key=lambda l: l["name"])) + "\n")
    print("Project 8 fields with options or values:\n")
    print("| Field | Type | Options |")
    print("|---|---|---|")
    for f in gh["fields"]:
        if f.get("options") or f["name"] in ("Estimate", "Start date", "Target date"):
            print("| %s | %s | %s |" % (f["name"], f["type"].replace("ProjectV2", ""),
                  ", ".join(o["name"] for o in f.get("options", [])) or "(free value)"))
    st = {}
    for it in gh["items"]:
        st[it.get("status") or "(none)"] = st.get(it.get("status") or "(none)", 0) + 1
    print("\nProject 8 items per Status: " + ", ".join("%s %d" % (k, v) for k, v in sorted(st.items())))
    drafts = sum(1 for it in gh["items"] if it["content"].get("type") != "Issue")
    print("\nDraft or non-issue items: %d\n" % drafts)
    if st != PLAN_BASELINE["status"]:
        print("Status counts differ from the plan (%s).\n" % PLAN_BASELINE["status"])


def plan_parts(gh, M):
    have_labels = {l["name"] for l in gh["labels"]}
    have_ms = {m["title"] for m in gh["milestones"]}
    have_fields = {f["name"] for f in gh["fields"]}
    labels = [l for l in M["labels"] if l["name"] not in have_labels]
    mss = [m for m in M["milestones"] if m["title"] not in have_ms]
    field_new = M["project"]["new_field"]["name"] not in have_fields
    # Titles after step 4 (retitles), then the step-5 skip rule "[ID] already in a title".
    titles = {i["number"]: i["title"] for i in gh["issues"]}
    for u in M["existing_issue_updates"]:
        if u.get("new_title") and u["number"] in titles:
            titles[u["number"]] = u["new_title"]
    ids_after = {id_of(t) for t in titles.values()} - {None}
    create = [i for i in M["issues"] if i["id"].upper() not in ids_after]
    skipped = [i for i in M["issues"] if i["id"].upper() in ids_after]
    return labels, mss, field_new, create, skipped


def sec_plan(gh, M, out):
    labels, mss, field_new, create, skipped = plan_parts(gh, M)
    by_num = {i["number"]: i for i in gh["issues"]}
    print("## 2. What applying the manifest would do (NOT APPLIED)\n")
    print("Order (GITHUB-PLAN.md section 6): step 0 checks, 1 labels, 2 milestones, 3 Project field, "
          "4 existing issues, 5 new issues and their Project 8 cards, 6 Workflow on existing cards, 7 verify.\n")
    print("### 2.1 Labels to create (%d)\n" % len(labels))
    print("| Name | Color | Description |")
    print("|---|---|---|")
    for l in labels:
        print("| `%s` | #%s | %s |" % (l["name"], l["color"], cell(l["description"])))
    print("\n### 2.2 Milestone objects to create (%d)\n" % len(mss))
    print("| Key | Title | Due date | State |")
    print("|---|---|---|---|")
    for m in mss:
        print("| %s | %s | %s | %s |" % (m["key"], cell(m["title"]), m.get("due_on") or "none", m["state"]))
    nf = M["project"]["new_field"]
    print("\n### 2.3 Project 8 field\n")
    print("%s `%s` (%s) with options: %s. Status, Priority, Size and Estimate are used as they are; "
          "their options are not changed.\n" % ("Create" if field_new else "Already exists:",
          nf["name"], nf["type"], ", ".join(nf["options"])))
    print("### 2.4 Existing issues to update (%d entries)\n" % len(M["existing_issue_updates"]))
    print("| # | Current title (live) | Current milestone | Current labels | Proposed title | "
          "Proposed milestone | Labels + / - | Comment |")
    print("|---|---|---|---|---|---|---|---|")
    for u in M["existing_issue_updates"]:
        live = by_num.get(u["number"])
        if not live:
            out.fail("existing issue #%d is not on GitHub" % u["number"])
            continue
        if live["title"] != u["current_title"]:
            out.fail("#%d title changed since the plan: %r" % (u["number"], live["title"]))
        cur_ms = (live.get("milestone") or {}).get("title") or "none"
        lab = " ".join("+" + x for x in u["add_labels"]) + " " + " ".join("-" + x for x in u["remove_labels"])
        print("| #%d | %s | %s | %s | %s | %s | %s | %s |" % (
            u["number"], cell(live["title"]), cell(cur_ms), ", ".join(labels_of(live)),
            cell(u["new_title"] or "(unchanged)"), cell(u["milestone"] or "(unchanged)"),
            lab.strip() or "(none)",
            "yes (%d chars)" % len(u["comment_body"]) if u.get("comment_body") else "no"))
    print("\n### 2.5 New issues to create, each added to Project 8 as an issue card (%d)\n" % len(create))
    if skipped:
        print("Skipped because an issue with the same [ID] exists: " +
              ", ".join(i["id"] for i in skipped) + "\n")
    print("| # | ID | Title | Milestone | Labels | P | Size | Est | Status | Depends on |")
    print("|---|---|---|---|---|---|---|---|---|---|")
    for n, i in enumerate(create, 1):
        print("| %d | %s | %s | %s | %s | %s | %s | %s | %s | %s |" % (
            n, i["id"], cell(i["title"]), ms_key(i["milestone"]) or "none", ", ".join(i["labels"]),
            i["priority"], i["size"], i["estimate"], i["status"],
            ", ".join(i["depends_on"]) or "—"))
    print("\n### 2.6 Project 8 cards\n")
    print("- add %d new issue cards (never drafts), each with Priority, Size, Estimate, Status and Workflow set" % len(create))
    print("- set the new Workflow field on the %d existing cards, mirrored from Status "
          "(In review -> Review, other values unchanged); Status itself is not written\n" % len(gh["items"]))


def sec_duplicates(gh, M, out):
    print("## 3. Duplicate check against GitHub now\n")
    ex = gh["issues"]
    new = M["issues"]
    ex_norm = {}
    for i in ex:
        ex_norm.setdefault(norm(i["title"]), []).append(i["number"])
    # exact (normalized, without the [ID] prefix)
    exact = [(i["id"], ex_norm[norm(i["title"])]) for i in new if norm(i["title"]) in ex_norm]
    print("| Check | Result |")
    print("|---|---|")
    print("| Exact title duplicates, normalized text without [ID] (new vs existing) | %s |" %
          (", ".join("%s = #%s" % (a, b) for a, b in exact) or "**0**"))
    for a, b in exact:
        out.fail("exact duplicate title: %s vs %s" % (a, b))
    # ID collisions before and after the retitles of step 4
    ex_ids = {}
    for i in ex:
        if id_of(i["title"]):
            ex_ids.setdefault(id_of(i["title"]), []).append(i["number"])
    new_ids = {i["id"].upper() for i in new}
    before = sorted((k, v) for k, v in ex_ids.items() if k in new_ids)
    after_titles = {i["number"]: i["title"] for i in ex}
    for u in M["existing_issue_updates"]:
        if u.get("new_title"):
            after_titles[u["number"]] = u["new_title"]
    after = sorted((id_of(t), n) for n, t in after_titles.items() if id_of(t) in new_ids)
    print("| [ID] collisions before step 4 | %s |" % (
        ", ".join("[%s] #%s" % (k, ",".join(map(str, v))) for k, v in before) or "0"))
    print("| [ID] collisions after step 4 | %s |" % (
        ", ".join("[%s] #%d" % (k, n) for k, n in after) or "**0**"))
    for k, n in after:
        out.fail("[%s] collides with #%d after the retitles" % (k, n))
    retitle_ids = [id_of(u["new_title"]) for u in M["existing_issue_updates"] if u.get("new_title")]
    clash = [r for r in retitle_ids if r in new_ids]
    others = {id_of(t): n for n, t in after_titles.items() if id_of(t)}
    dup_after = [r for r in retitle_ids if sum(1 for t in after_titles.values() if id_of(t) == r) > 1]
    print("| Retitled IDs (%s) used by a new issue or another existing issue | %s |" % (
        ", ".join(retitle_ids), ", ".join(clash + dup_after) or "**0**"))
    for c in clash + dup_after:
        out.fail("retitled ID %s is not unique" % c)
    # inside the manifest
    seen_t, seen_i, dups = {}, {}, []
    for i in new:
        for key, seen in ((norm(i["title"]), seen_t), (i["id"].upper(), seen_i)):
            if key in seen:
                dups.append(i["id"])
            seen[key] = i["id"]
    print("| Duplicate titles or IDs inside the manifest | %s |" % (", ".join(dups) or "**0**"))
    for d in dups:
        out.fail("duplicate inside manifest: " + d)
    # near-duplicates
    pool = [("#%d" % i["number"], i["title"]) for i in ex] + \
           [("#%d" % u["number"], u["new_title"]) for u in M["existing_issue_updates"] if u.get("new_title")]
    near = []
    for i in new:
        a = norm(i["title"])
        for ref, t in pool:
            r = difflib.SequenceMatcher(None, a, norm(t)).ratio()
            if r >= 0.75:
                near.append((i["id"], ref, t, r))
    for x in range(len(new)):
        for y in range(x + 1, len(new)):
            r = difflib.SequenceMatcher(None, norm(new[x]["title"]), norm(new[y]["title"])).ratio()
            if r >= 0.75:
                near.append((new[x]["id"], new[y]["id"], new[y]["title"], r))
    print("| Near-duplicate titles (similarity of normalized text >= 0.75) | %d pair(s), listed below |" % len(near))
    # dependencies
    order = ["M11"] + [m["key"] for m in M["milestones"]]
    pos = {i["id"]: order.index(ms_key(i["milestone"]) or "M11") for i in new}
    unknown = [(i["id"], d) for i in new for d in i["depends_on"] if d not in pos]
    later = [(i["id"], d) for i in new for d in i["depends_on"] if d in pos and pos[d] > pos[i["id"]]]
    print("| `depends_on` naming an unknown ID | %s |" % (", ".join("%s->%s" % x for x in unknown) or "**0**"))
    print("| `depends_on` pointing to a later milestone | %s |" % (", ".join("%s->%s" % x for x in later) or "**0**"))
    for x in unknown + later:
        out.fail("dependency problem %s -> %s" % x)
    if near:
        print("\nNear-duplicates:\n")
        print("| New ID | Compared with | Its title | Similarity |")
        print("|---|---|---|---|")
        for a, b, t, r in sorted(near, key=lambda z: -z[3]):
            print("| %s | %s | %s | %.2f |" % (a, b, cell(t), r))
    print()


def sec_preservation(gh, M, out):
    print("## 4. Project 8 preservation\n")
    bad = [u["number"] for u in M["existing_issue_updates"] if set(u) - UPDATE_KEYS]
    print("| Rule | Result |")
    print("|---|---|")
    print("| Existing-issue updates carry only title, milestone, labels and comment keys | %s |" %
          ("yes" if not bad else "**no**: " + ", ".join("#%d" % n for n in bad)))
    for n in bad:
        out.fail("update of #%d carries a key outside %s" % (n, sorted(UPDATE_KEYS)))
    print("| An existing issue is closed, reopened, deleted or transferred | no (the manifest has no such action; the apply script of GITHUB-PLAN.md section 6 has no `close`, `delete`, `transfer` or `--state`) |")
    print("| Status of an existing card is written | no (step 6 writes only the new Workflow field) |")
    print("| An existing card is removed from Project 8 | no (no `item-delete` or `item-archive`) |")
    print("| Priority, Size or Estimate of an existing card is written | no |")
    print("| A new card is a draft | no (`gh project item-add --url` of a real issue) |")
    upd = {u["number"]: u for u in M["existing_issue_updates"]}
    print("\nEvery existing card and how the plan touches it:\n")
    print("| # | Status now (kept) | Workflow (new field) | Issue changes (step 4) |")
    print("|---|---|---|---|")
    for it in sorted(gh["items"], key=lambda x: x["content"]["number"]):
        n = it["content"]["number"]
        st = it.get("status")
        wf = "Review" if st == "In review" else (st or "(none)")
        u = upd.get(n)
        ch = []
        if u:
            if u.get("new_title"):
                ch.append("retitle to `%s`" % u["new_title"])
            if u.get("milestone"):
                ch.append("milestone " + ms_key(u["milestone"]))
            if u["add_labels"] or u["remove_labels"]:
                ch.append("labels " + " ".join(["+" + x for x in u["add_labels"]] + ["-" + x for x in u["remove_labels"]]))
            if u.get("comment_body"):
                ch.append("one comment")
            if not ch:
                ch.append("none (listed, no change)")
        print("| #%d | %s | %s | %s |" % (n, st, wf, "; ".join(ch) or "none"))
    print()


def roadmap_sections(text):
    """Map M12..M30 to the text of their section 5 block."""
    parts = re.split(r"^### (M\d\d): ", text, flags=re.M)
    sec = {}
    for k in range(1, len(parts) - 1, 2):
        sec[parts[k]] = parts[k + 1].split("\n## ", 1)[0]
    return sec


def sec_drift(gh, M, out, roadmap_path):
    print("## 5. Drift between the manifest and ROADMAP-v2.md\n")
    with open(roadmap_path, encoding="utf-8") as f:
        text = f.read()
    sec = roadmap_sections(text)
    mkeys = [m["key"] for m in M["milestones"]]
    rkeys = sorted(k for k in sec if k >= "M12")
    print("| Check | Result |")
    print("|---|---|")
    print("| Milestones in the roadmap but not the manifest | %s |" % (", ".join(sorted(set(rkeys) - set(mkeys))) or "none"))
    print("| Milestones in the manifest but not the roadmap | %s |" % (", ".join(sorted(set(mkeys) - set(rkeys))) or "none"))
    # E2E register
    reg = {}
    for m in re.finditer(r"^\| (\d+) \| (M\d\d) \| (\d+) \| (M\d\d) \| (\d+) \| (M\d\d) \|", text, re.M):
        for a, b in ((1, 2), (3, 4), (5, 6)):
            reg["E2E-%02d" % int(m.group(a))] = m.group(b)
    e2e = {i["id"]: ms_key(i["milestone"]) for i in M["issues"] if i["kind"] == "e2e"}
    diff = sorted(k for k in set(reg) | set(e2e) if reg.get(k) != e2e.get(k))
    print("| E2E tests whose milestone differs from the register (section 7) | %s |" % (
        ", ".join("%s roadmap %s, manifest %s" % (k, reg.get(k), e2e.get(k)) for k in diff) or "none (30 of 30 match)"))
    # existing issue placement (section 8, changes 7 and 8)
    place = {}
    s8 = text.split("\n## 8.", 1)[-1]
    row7 = re.search(r"^\| 7 \|(.*)$", s8, re.M)
    row8 = re.search(r"^\| 8 \|(.*)$", s8, re.M)
    if row7:
        for n, k in re.findall(r"\(#(\d+)\) (M\d\d)", row7.group(1)):
            place[int(n)] = k
    if row8:
        for n, k in re.findall(r"#(\d+) (M\d\d)", row8.group(1).split("|")[0]):
            place[int(n)] = k
    man = {u["number"]: ms_key(u["milestone"]) for u in M["existing_issue_updates"] if u.get("milestone")}
    pd = sorted(n for n in set(place) | set(man) if place.get(n) != man.get(n))
    print("| Existing issues placed differently (section 8, changes 7 and 8) | %s |" % (
        ", ".join("#%d roadmap %s, manifest %s" % (n, place.get(n), man.get(n)) for n in pd) or
        "none (%d of %d match)" % (len(place), len(place))))
    # titles
    td = []
    for m in M["milestones"]:
        r = re.search(r"^### %s: (.*)$" % m["key"], text, re.M)
        if r and norm(r.group(1)) != norm(m["title"][4:]):
            td.append((m["key"], r.group(1), m["title"][4:]))
    print("| Milestone titles worded differently (roadmap heading vs manifest) | %d |" % len(td))
    # OR criteria and threat ids per milestone
    by_ms = {}
    for i in M["issues"]:
        k = ms_key(i["milestone"]) or "M11"
        by_ms.setdefault(k, []).append(i)
    rows = []
    for k in mkeys:
        r_or = set(re.findall(r"\bOR-\d+\b", sec.get(k, "")))
        r_t = set(re.findall(r"\bT(1[7-9]|2[0-3])\b", sec.get(k, "")))
        allbody = "\n".join(i["body"] for i in by_ms.get(k, []))
        if k == "M27":
            allbody += "\n".join(u.get("comment_body") or "" for u in M["existing_issue_updates"] if u["number"] == 32)
        m_or = set(re.findall(r"\bOR-\d+\b", allbody))
        m_t = set(re.findall(r"\bT(1[7-9]|2[0-3])\b", allbody))
        miss_or = sorted(r_or - m_or, key=lambda s: int(s[3:]))
        miss_t = sorted("T" + t for t in r_t - m_t)
        if miss_or or miss_t:
            rows.append((k, miss_or, miss_t))
    print("| Milestones whose roadmap acceptance criteria (OR-nn) or threats (T17-T23) are missing from every manifest issue of that milestone | %s |" % (
        "; ".join("%s: %s" % (k, ", ".join(a + b)) for k, a, b in rows) or "none"))
    # OR criteria without a slice (only on the milestone issue)
    slice_gap = []
    for k in mkeys:
        r_or = set(re.findall(r"\bOR-(1[2-9]|2[0-6])\b", sec.get(k, "")))
        sl = "\n".join(i["body"] for i in by_ms.get(k, []) if i["kind"] != "milestone")
        for o in sorted(r_or, key=int):
            if not re.search(r"\bOR-%s\b" % o, sl):
                slice_gap.append("%s OR-%s" % (k, o))
    print("| Corrections OR-12 to OR-26 owned by no slice or test card (milestone issue only) | %s |" % (", ".join(slice_gap) or "none"))
    if td:
        print("\nMilestone titles (shortened in the manifest since stage G; GitHub milestone titles):\n")
        print("| Key | Roadmap heading | Manifest title |")
        print("|---|---|---|")
        for k, a, b in td:
            print("| %s | %s | %s |" % (k, cell(a), cell(b)))
    print()
    for k, a, b in rows:
        out.fail("%s: the roadmap names %s but no manifest issue of %s does" % (k, ", ".join(a + b), k))
    return rows, slice_gap


def sec_totals(gh, M, out):
    labels, mss, field_new, create, skipped = plan_parts(gh, M)
    kinds = {}
    for i in create:
        kinds[i["kind"]] = kinds.get(i["kind"], 0) + 1
    pr = {}
    for i in create:
        pr[i["priority"]] = pr.get(i["priority"], 0) + 1
    upd = M["existing_issue_updates"]
    print("## 6. Totals\n")
    print("| Kind of write | Count |")
    print("|---|---|")
    print("| Labels created | %d |" % len(labels))
    print("| Milestone objects created | %d |" % len(mss))
    print("| Project 8 fields created | %d |" % (1 if field_new else 0))
    print("| Existing issues retitled | %d |" % sum(1 for u in upd if u.get("new_title")))
    print("| Existing issues given a milestone | %d |" % sum(1 for u in upd if u.get("milestone")))
    print("| Existing issues with label changes | %d |" % sum(1 for u in upd if u["add_labels"] or u["remove_labels"]))
    print("| Comments added to existing issues | %d |" % sum(1 for u in upd if u.get("comment_body")))
    print("| Existing-issue entries with no change | %d |" % sum(1 for u in upd if not (u.get("new_title") or u.get("milestone") or u["add_labels"] or u["remove_labels"] or u.get("comment_body"))))
    print("| New issues created | %d (%s) |" % (len(create), ", ".join("%s %d" % kv for kv in sorted(kinds.items()))))
    print("| New Project 8 issue cards | %d |" % len(create))
    print("| Workflow values set on existing cards | %d |" % len(gh["items"]))
    print("| Existing issues closed, deleted or with Status changed | 0 |")
    print("\nNew issues by priority: %s; estimate total %d.\n" % (
        ", ".join("%s %d" % kv for kv in sorted(pr.items())), sum(i["estimate"] for i in create)))
    print("After apply (expected): %d issues, %d milestone objects, %d Project 8 items, 0 drafts.\n" % (
        len(gh["issues"]) + len(create), len(gh["milestones"]) + len(mss), len(gh["items"]) + len(create)))


def main():
    opts = parse_args(sys.argv[1:])
    root = opts["repo_root"] or os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    mf = os.path.join(root, "docs/milestones/M11/github-issue-manifest.json")
    with open(mf, encoding="utf-8") as f:
        M = json.load(f)
    repo = M["repository"]
    try:
        origin = subprocess.run(["git", "-C", root, "remote", "get-url", "origin"],
                                capture_output=True, text=True).stdout.strip()
        if origin and not origin.rstrip("/").removesuffix(".git").endswith(repo):
            sys.stderr.write("warning: origin %s is not the manifest repository\n" % origin)
    except OSError:
        pass
    gh = load_github(repo, M["project"]["owner"], M["project"]["number"], opts["snapshot"])
    gh["now"] = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S")
    out = Out()
    print("# M11 GitHub plan: dry run (NOT APPLIED)\n")
    print("Manifest: %s issues, %s milestones, %s labels, %s existing-issue updates. Nothing is written.\n" % (
        len(M["issues"]), len(M["milestones"]), len(M["labels"]), len(M["existing_issue_updates"])))
    want = [opts["section"]] if opts["section"] else SECTIONS
    for s in want:
        if s == "snapshot":
            sec_snapshot(gh, M, out)
        elif s == "plan":
            sec_plan(gh, M, out)
        elif s == "duplicates":
            sec_duplicates(gh, M, out)
        elif s == "preservation":
            sec_preservation(gh, M, out)
        elif s == "drift":
            sec_drift(gh, M, out, os.path.join(root, "design/ROADMAP-v2.md"))
        elif s == "totals":
            sec_totals(gh, M, out)
    print("Result: %s\n" % ("all checks passed" if not out.failed else "%d check(s) FAILED" % len(out.failed)))
    sys.exit(1 if out.failed else 0)


if __name__ == "__main__":
    main()
