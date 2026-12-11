#!/usr/bin/env bash
# Milestone 11: export the design artifacts from the repository (canonical) to the share folder (export copy).
# usage: scripts/m11-export.sh <export-dir>   (or set M11_EXPORT_DIR; the owner's export folder, outside the repository)
#
# Non-destructive rules:
#  - It writes only the files listed below, plus EXPORT-MANIFEST.md / .json.
#  - It refuses to replace a file in the export folder that a previous manifest of this script did not write.
#  - It never deletes anything. Files from older exports that are no longer listed are reported, not removed.
#  - The source must be committed: the manifest records the commit, and uncommitted changes stop the export.
#  - After copying, every exported file is hashed again and compared with its repository original.
set -euo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
OUT=${1:-${M11_EXPORT_DIR:?usage: scripts/m11-export.sh <export-dir> (or set M11_EXPORT_DIR)}}
cd "$REPO"

# source path | export name | artifact version | validation status
LIST=$(cat <<'EOF'
design/OpTermix-Master-v2.figcraft|OpTermix-Master-v2.figcraft|UI/UX v2|see reports/MILESTONE-11-ACCEPTANCE.md (FigCraft gate)
design/system-map/SYSTEM-MAP-v2.pdf|OpTermix System Map v2.pdf|System Map v2|39 of 39 Mermaid diagrams rendered (Mermaid 12.4.1), searchable text
design/ui-ux/v2/UI-UX-v2-boards.pdf|OpTermix - UI UX v2 - boards.pdf|UI/UX v2|board PDF of the canvas
design/ROADMAP-v2.md|ROADMAP-v2.md|Roadmap v2 (M12-M30)|design, proposal
docs/milestones/M11/GITHUB-PLAN.md|reports/GITHUB-PLAN.md|M11|proposal, not applied
docs/milestones/M11/GITHUB-DRY-RUN.md|reports/GITHUB-DRY-RUN.md|M11|dry run, nothing applied
docs/milestones/M11/BUILD-ACTIVITY-LOG.md|reports/BUILD-ACTIVITY-LOG.md|M11|log
docs/milestones/M11/MILESTONE-11-PLAN.md|reports/MILESTONE-11-PLAN.md|M11|report
docs/milestones/M11/MILESTONE-11-AUDIT-REPORT.md|reports/MILESTONE-11-AUDIT-REPORT.md|M11|report
docs/milestones/M11/MILESTONE-11-IMPLEMENTATION-REPORT.md|reports/MILESTONE-11-IMPLEMENTATION-REPORT.md|M11|report
docs/milestones/M11/MILESTONE-11-TEST-REPORT.md|reports/MILESTONE-11-TEST-REPORT.md|M11|report
docs/milestones/M11/MILESTONE-11-SECURITY-REPORT.md|reports/MILESTONE-11-SECURITY-REPORT.md|M11|report
docs/milestones/M11/MILESTONE-11-UPSTREAM-REPORT.md|reports/MILESTONE-11-UPSTREAM-REPORT.md|M11|report
docs/milestones/M11/MILESTONE-11-ARTIFACT-REGISTER.md|reports/MILESTONE-11-ARTIFACT-REGISTER.md|M11|report
docs/milestones/M11/MILESTONE-11-BLOCKERS.md|reports/MILESTONE-11-BLOCKERS.md|M11|report
docs/milestones/M11/MILESTONE-11-ACCEPTANCE.md|reports/MILESTONE-11-ACCEPTANCE.md|M11|report
docs/milestones/M11/MILESTONE-11-HANDOVER.md|reports/MILESTONE-11-HANDOVER.md|M11|report
docs/milestones/M11/OWNER-DECISIONS-PENDING.md|reports/OWNER-DECISIONS-PENDING.md|M11|decisions for the owner
docs/milestones/M11/M12-SCOPE.md|reports/M12-SCOPE.md|M12 proposal|prepared, not started
docs/milestones/M11/PR-DESCRIPTION-DRAFT.md|reports/PR-DESCRIPTION-DRAFT.md|M11|pull request text
docs/milestones/M11/PRE-PUSH-REVIEW.md|reports/PRE-PUSH-REVIEW.md|M11|pre-push review and result
docs/milestones/M11/GITHUB-OC3-PROPOSAL.md|reports/GITHUB-OC3-PROPOSAL.md|M11|proposal, not applied
docs/milestones/M11/upstream-issue-drafts/README.md|reports/upstream-issue-drafts/README.md|M11|draft, not filed
docs/milestones/M11/upstream-issue-drafts/R6-resume-opt-out.md|reports/upstream-issue-drafts/R6-resume-opt-out.md|M11|draft, not filed
docs/milestones/M11/upstream-issue-drafts/R7-executable-resolution.md|reports/upstream-issue-drafts/R7-executable-resolution.md|M11|draft, not filed
docs/milestones/M11/evidence/final-storage/STORAGE-PLAN.md|reports/STORAGE-PLAN.md|M11|plan, nothing removed
EOF
)

if ! git diff --quiet || ! git diff --cached --quiet; then echo "uncommitted changes: commit first" >&2; exit 1; fi
COMMIT=$(git rev-parse HEAD); BRANCH=$(git branch --show-current); NOW=$(date -u +%Y-%m-%dT%H:%M:%SZ)
mkdir -p "$OUT/reports/upstream-issue-drafts"
PREV="$OUT/EXPORT-MANIFEST.json"
owned() { [ -f "$PREV" ] && python3 -c "import json,sys;sys.exit(0 if sys.argv[2] in [e['export'] for e in json.load(open(sys.argv[1]))['files']] else 1)" "$PREV" "$1"; }
legacy_ok() { # files written by the first, manual export of 2026-12-11 (before this script existed)
  case "$1" in OpTermix-Master-v2.figcraft|"OpTermix System Map v2.pdf"|"OpTermix - UI UX v2 - boards.pdf"|ROADMAP-v2.md|reports/*.md) return 0;; esac; return 1; }

ROWS=$(mktemp); trap 'rm -f "$ROWS"' EXIT
while IFS='|' read -r src name ver status; do
  [ -n "$src" ] || continue
  if [ ! -f "$src" ]; then echo "skip (not in repository yet): $src"; continue; fi
  dst="$OUT/$name"
  if [ -e "$dst" ] && ! owned "$name" && ! legacy_ok "$name"; then echo "refusing to replace a file this script does not own: $dst" >&2; exit 1; fi
  cp -p "$src" "$dst.tmp-export" && mv -f "$dst.tmp-export" "$dst"
  s1=$(sha256sum "$src" | cut -d' ' -f1); s2=$(sha256sum "$dst" | cut -d' ' -f1)
  [ "$s1" = "$s2" ] || { echo "checksum mismatch after copy: $name" >&2; exit 1; }
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$src" "$name" "$ver" "$(stat -c %s "$src")" "$s1" "$status" >> "$ROWS"
done <<< "$LIST"

python3 - "$ROWS" "$OUT" "$COMMIT" "$BRANCH" "$NOW" <<'PY'
import json, sys, pathlib
rows, out, commit, branch, now = sys.argv[1:6]
files = []
for line in pathlib.Path(rows).read_text().splitlines():
    src, name, ver, size, sha, status = line.split("\t")
    files.append({"source": src, "export": name, "version": ver, "bytes": int(size), "sha256": sha,
                  "source_commit": commit, "exported_utc": now, "validation": status})
out = pathlib.Path(out)
listed = {f["export"] for f in files} | {"EXPORT-MANIFEST.md", "EXPORT-MANIFEST.json"}
extra = sorted(str(p.relative_to(out)) for p in out.rglob("*") if p.is_file() and str(p.relative_to(out)) not in listed)
(out / "EXPORT-MANIFEST.json").write_text(json.dumps({"canonical_repository": "the OpTermix repository checkout on the build host", "branch": branch,
    "source_commit": commit, "exported_utc": now, "files": files, "not_written_by_this_export": extra}, indent=1) + "\n")
md = ["# OpTermix Milestone 11 artifact export", "",
      f"Canonical source: the repository checkout, branch `{branch}`, commit `{commit}`. This folder is an export copy; edit the repository, then run `scripts/m11-export.sh` again.", "",
      f"Exported {now} UTC. Every file below was hashed again after copying and matches its repository original.", "",
      "| Export file | Source | Version | Bytes | SHA-256 | Validation |", "|---|---|---|---|---|---|"]
md += [f"| {f['export']} | `{f['source']}` | {f['version']} | {f['bytes']:,} | `{f['sha256']}` | {f['validation']} |" for f in files]
if extra:
    md += ["", "Files in this folder that this export did not write (left untouched):", ""] + [f"- {e}" for e in extra]
(out / "EXPORT-MANIFEST.md").write_text("\n".join(md) + "\n")
print(f"exported {len(files)} files at {commit[:8]}; untouched other files: {len(extra)}")
PY
