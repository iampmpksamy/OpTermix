// M14-S1 (#116): CONTROL-PLANE.md section 11 items 2 and 10, over the wire. A real Hub on PostgreSQL with a paired desktop and phone; the
// test takes the person's role and grants away in the database, one at a time, and calls every route that needs them. What a route needs
// is read from authz.rs, so that the table and the behaviour are compared. Started by scripts/m13/isolation-test.sh m14-rights.
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { randomBytes } from "node:crypto";
import { GRANT, allRoutes, body, needs, now, query, wire } from "./m13-routes.mjs";
import { NEW_HUB, PG_APP_FILE, base, browser, data, finish, nonce, pairDesktop, pairPhone, record, sha256, sql, start, stop } from "./m13-kit.mjs";

const PW = "a passphrase for the rights";
const CAPS = ["view", "arrange", "control", "start", "end", "files", "files_write", "git", "commit", "agent_answer"];
try {
  mkdirSync(`${data}/web`, { recursive: true }); writeFileSync(`${data}/web/index.html`, "<!doctype html><title>app</title>");
  await start(NEW_HUB, { OPTERMIX_HUB_DATABASE_URL_FILE: PG_APP_FILE, OPTERMIX_HUB_WEB: `${data}/web` });
  const A = browser();
  await A.call("POST", "/api/v1/setup", { token: readFileSync(`${data}/setup-token`, "utf8").trim(), username: "owner", password: PW });
  await A.login(PW);
  const stepUp = () => A.call("POST", "/api/v2/auth/reauth", { password: PW });
  await stepUp();
  await A.call("PUT", "/api/v2/settings/ecosystem", { connectors_enabled: true, mobile_enabled: true });
  const H = (await A.call("GET", "/api/v2/hub")).json;
  const mine = await pairDesktop(A, H, "My desktop"), phone = await pairPhone(A, H, "My phone");

  const answer = async (r) => { const t = await r.text(); let code = ""; try { code = JSON.parse(t).error?.code ?? ""; } catch {} return { s: r.status, code, t: `${r.status} ${t.slice(0, 300)}` }; };
  const asOwner = async (m, path, b) => {
    const h = { origin: base, cookie: A.cookie, "x-csrf-token": A.csrf }; if (b !== undefined) h["content-type"] = "application/json";
    return answer(await fetch(base + path, { method: m, headers: h, body: b === undefined ? undefined : JSON.stringify(b), signal: AbortSignal.timeout(20000) }));
  };
  const asPhone = async (path) => {
    const ts = now(), n = nonce(), sig = phone.sign(["rea-mobile-req.v1", H.hub_id, phone.id, "GET", path, sha256("").toString("hex"), String(ts), n].join("\n"));
    return answer(await fetch(base + path, { headers: { authorization: `Rea-Mobile v=1,device=${phone.id},ts=${ts},nonce=${n},sig=${sig}` } }));
  };
  const table = needs(), known = allRoutes();
  record("setup", `the table was read: ${table.length} lines for ${known.length} routes`, table.length === known.length && known.every(([m, p]) => table.some((t) => t[0] === m && t[1] === p)), `${table.length} ${known.length}`);
  const kind = (p) => (p.includes("/machines/{id}") ? "mc" : p.includes("/inbox/") ? null : "core");
  const machine = table.filter(([, p, k]) => k === "Machine" && p.startsWith("/api/v2") && kind(p));
  const manage = table.filter(([, p, k]) => k === "Manage" && p.startsWith("/api/v2"));
  record("setup", `${machine.length} routes need a grant, ${manage.length} need Owner or Administrator`, machine.length >= 24 && manage.length >= 12, `${machine.length} ${manage.length}`);
  const ids = { mc: mine.machine, core: mine.core }, none = () => ({ mc: wire("mc_"), core: randomBytes(16).toString("hex") });
  const ask = ([m, p], of) => { const id = of[kind(p) ?? "mc"]; return asOwner(m, p.replace("{id}", id).replace("{*address}", "t1").replace("{address}", "t1").replace("{grant_id}", GRANT) + query(p, id), body(m, p, id)); };
  // Forgetting or merging the machine would end the test: with the right to it only the refusals are asked.
  const ends = ([m, p]) => m === "DELETE" || p.endsWith("/merge") || p.endsWith("/rebind");
  const denied = (a) => a.code === "not_permitted" && a.s === 403;
  /** Calls the routes; `want(route)` is true where it must be refused. */
  const check = async (step, name, routes, want) => {
    await stepUp(); const bad = [];
    for (const r of routes) { const a = await ask(r, ids); if (denied(a) !== want(r)) bad.push(`${r[0]} ${r[1]}: ${a.t}`); }
    record(step, name, !bad.length, bad.join("\n    "));
  };
  const grant = (set) => sql(`UPDATE infrastructure.machine_grants SET ${set} WHERE machine_id = optermix.wire_to_uuid('${mine.machine}', 'mc_')`);
  const list = (caps) => `capabilities = ARRAY[${caps.map((c) => `'${c}'`)}]::text[]`;
  const role = (code, more = "") => sql(`UPDATE identity.memberships SET role_code = '${code}'${more}`);

  // ======== step 4: the grant
  await check("grant", "the owner with every capability is refused nowhere", [...machine, ...manage.filter((r) => !ends(r))], () => false);
  for (const cap of CAPS) {
    grant(list(CAPS.filter((c) => c !== cap)));
    const n = machine.filter((r) => r[3].includes(cap)).length;
    await check("grant", `without "${cap}" the ${n} route(s) that need it are refused, and no other`, machine, (r) => r[3].includes(cap));
  }
  const closing = (terminals) => asOwner("POST", `/api/v2/machines/${mine.machine}/workspace/ops`, { op_id: wire("op_"), issued_at: now(), base_version: null, edits: [{ op: "tab.remove", tab_id: "tb0123456789abcdef", terminals }] });
  grant(list(CAPS.filter((c) => c !== "end")));
  const [ends1, parks] = [await closing("end"), await closing("detach")];
  grant(list(CAPS));
  record("grant", 'closing a tab and ending its terminals needs "end"; closing it and leaving them running does not', denied(ends1) && !denied(parks) && !denied(await closing("end")), `${ends1.t} ${parks.t}`);
  grant("revoked_at = now()");
  await check("grant", "item 10: the owner without a grant is refused every operation on the machine", machine, () => true);
  record("grant", "and so is the owner's phone", denied(await asPhone(`/api/v2/machines/${mine.machine}`)) && denied(await asPhone(`/api/v2/machines/${mine.machine}/workspace`)));
  await check("grant", "but still manages it", manage.filter((r) => !ends(r)), () => false);
  grant("revoked_at = NULL, expires_at = now() - interval '1 second'");
  await check("grant", "a grant that has run out is none", machine, () => true);
  grant("expires_at = now() + interval '1 hour'");
  await check("grant", "one that has not is one", machine, () => false);
  grant("revoked_at = now(), expires_at = NULL");
  sql(`INSERT INTO infrastructure.machine_groups (id, organization_id, name, created_at) SELECT '0beefbee-0000-7000-8000-000000000001', organization_id, 'g', now() FROM identity.memberships;
    INSERT INTO infrastructure.machine_group_members (group_id, machine_id, organization_id) SELECT '0beefbee-0000-7000-8000-000000000001', optermix.wire_to_uuid('${mine.machine}', 'mc_'), organization_id FROM identity.memberships;
    INSERT INTO infrastructure.machine_grants (id, organization_id, machine_group_id, grantee_user_id, capabilities, issued_by, issued_at) SELECT uuidv7(), organization_id, '0beefbee-0000-7000-8000-000000000001', user_id, '{view,files}', user_id, now() FROM identity.memberships`);
  await check("grant", "a grant on a group of machines counts for its machine, with its own capabilities", machine, (r) => !r[3].every((c) => ["view", "files"].includes(c)));
  sql("UPDATE infrastructure.machine_groups SET deleted_at = now()");
  await check("grant", "until the group is deleted", machine, () => true);
  grant("revoked_at = NULL");

  // ======== step 3: the role
  role("operator");
  await check("role", "an operator manages nothing", manage, () => true);
  await check("role", "and works on the machine with the grant", machine, () => false);
  role("viewer");
  await check("role", "a viewer only looks, whatever the grant says", machine, (r) => r[3].join() !== "view");
  role("auditor");
  await check("role", "an auditor has no machine", [...machine, ...manage], () => true);

  // ======== step 2: the membership, and what a refusal tells
  const same = async (step, name) => {
    await stepUp(); const bad = [];
    for (const r of machine) {
      const other = none(), [a, b] = [await ask(r, ids), await ask(r, other)];
      const norm = (x, o) => x.t.replaceAll(o.mc, "<id>").replaceAll(o.core, "<id>");
      if (a.s !== 404 || norm(a, ids) !== norm(b, other)) bad.push(`${r[0]} ${r[1]}: ${a.t} <> ${b.t}`);
    }
    record(step, name, !bad.length, bad.join("\n    "));
  };
  role("operator"); grant("revoked_at = now()");
  await same("member", "an operator without a grant gets the answer of a machine that does not exist");
  role("owner", ", status = 'suspended'"); grant("revoked_at = NULL");
  await same("member", "so does a suspended member, with the grant still there");
  const b2 = []; for (const r of manage) { const a = await ask(r, ids); if (a.s < 400) b2.push(`${r[0]} ${r[1]}: ${a.t}`); }
  record("member", "who manages nothing either", !b2.length, b2.join("; "));
  role("owner", ", status = 'active'");

  // ======== a path without a route
  const astray = []; for (const [m, p] of [["GET", "/api/v1/machines"], ["GET", "/api/v1/terminals/t1"], ["POST", "/api/v1/machines"], ["GET", "/api/v2/nonsense"], ["GET", "/api/v3/hub"]]) { const a = await asOwner(m, p); if (a.s !== 404 || a.code !== "not_found") astray.push(`${m} ${p}: ${a.t}`); }
  const page = await asOwner("GET", "/machines/all");
  record("route", "a removed or unknown path of the API is 404 not_found, never the page of the web app; other paths are the page", !astray.length && page.s === 200 && page.t.includes("<title>app"), astray.join("; ") || page.t);

  // ======== the Hub itself, and step 1
  sql("UPDATE identity.users SET is_instance_admin = false");
  record("instance", "the Hub's switches need the Instance Administrator", denied(await asOwner("PUT", "/api/v2/settings/ecosystem", { hub_name: "x" })) && denied(await asOwner("GET", "/api/v1/admin/info")) && (await asOwner("GET", "/api/v2/settings/ecosystem")).s === 200);
  sql("UPDATE identity.users SET is_instance_admin = true");
  const open = [];
  for (const [m, p] of [...machine, ...manage]) { const id = ids[kind(p) ?? "mc"], b = body(m, p, id); const a = await answer(await fetch(base + p.replace("{id}", id).replace("{*address}", "t1").replace("{address}", "t1").replace("{grant_id}", GRANT) + query(p, id), { method: m, headers: { origin: base, ...(b ? { "content-type": "application/json" } : {}) }, body: b && JSON.stringify(b) })); if (![400, 401].includes(a.s) || (a.s === 400 && !p.includes("/attach/"))) open.push(`${m} ${p}: ${a.t}`); }
  record("identity", "nobody signed in: 401 everywhere", !open.length, open.join("\n    "));
  await check("end", "with everything back the owner is refused nowhere", [...machine, ...manage.filter((r) => !ends(r))], () => false);
} catch (e) {
  record("run", "the test ran to its end", false, e.stack);
} finally {
  await stop().catch(() => {});
}
finish("m14-rights");
