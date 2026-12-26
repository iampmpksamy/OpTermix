// M14-S2 (#117): giving, changing and taking away the use of a machine, over the wire on a real Hub with PostgreSQL. A Hub has one person
// until M17, so the other people are rows here, and what they may do is read from the database; the owner's own access is also used.
// Started by scripts/m13/isolation-test.sh m14-grants.
import { readFileSync } from "node:fs";
import { now, wire } from "./m13-routes.mjs";
import { NEW_HUB, PG_APP_FILE, asks, base, browser, connects, data, finish, pairDesktop, pairPhone, record, sql, start, stop } from "./m13-kit.mjs";

const PW = "a passphrase for the grants";
const ALL = ["view", "layout_edit", "control", "start", "end", "files", "files_write", "git", "git_write", "agent_answer"];
try {
  await start(NEW_HUB, { OPTERMIX_HUB_DATABASE_URL_FILE: PG_APP_FILE });
  const A = browser();
  await A.call("POST", "/api/v1/setup", { token: readFileSync(`${data}/setup-token`, "utf8").trim(), username: "owner", password: PW });
  await A.login(PW);
  const stepUp = () => A.call("POST", "/api/v2/auth/reauth", { password: PW });
  await stepUp();
  await A.call("PUT", "/api/v2/settings/ecosystem", { connectors_enabled: true, mobile_enabled: true });
  const H = (await A.call("GET", "/api/v2/hub")).json;
  const desk = await pairDesktop(A, H, "Desk"), other = await pairDesktop(A, H, "Other desk");
  const [phone, phone2] = [await pairPhone(A, H, "My phone"), await pairPhone(A, H, "My tablet")];

  // ======== M14-S5 (Q11, Q14): what a screen shows is never the check. Two devices whose shown groups are the same, made so by hand.
  sql("UPDATE identity.devices SET public_key_fpr = 'AAAA-BBBB-CCCC-DDDD'");
  const keys = [await connects(H, desk), await connects(H, desk, other.key), await asks(H, phone), await asks(H, { ...phone, sign: phone2.sign })];
  record("whole key", "a device is taken only with its own key, also when both show the same fingerprint", keys[0] && !keys[1] && keys[2] === 200 && keys[3] === 401, JSON.stringify(keys));
  const MC = `optermix.wire_to_uuid('${desk.machine}', 'mc_')`, ORG = "(SELECT id FROM identity.organizations LIMIT 1)";
  // ravi and priya work for client 1, meena for client 2, vera only looks, asha audits, sam is suspended
  const people = { ravi: ["operator", 1], priya: ["admin", 1], meena: ["operator", 2], vera: ["viewer"], asha: ["auditor"], sam: ["operator"] };
  sql(`INSERT INTO infrastructure.clients (id, organization_id, name, created_at) SELECT ('0beefbee-0000-7000-8000-00000000c00' || n)::uuid, ${ORG}, 'Client ' || n, now() FROM generate_series(1, 2) n;`);
  Object.entries(people).forEach(([name, [role, client]], i) => sql(`INSERT INTO identity.users (id, username, status, created_at, updated_at) VALUES ('0beefbee-0000-7000-8000-00000000a00${i}', '${name}', 'active', now(), now());
    INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) VALUES ('0beefbee-0000-7000-8000-00000000b00${i}', ${ORG}, '0beefbee-0000-7000-8000-00000000a00${i}', '${role}', '${name === "sam" ? "suspended" : "active"}', now());
    ${client ? `INSERT INTO identity.membership_clients (membership_id, client_id, organization_id) VALUES ('0beefbee-0000-7000-8000-00000000b00${i}', '0beefbee-0000-7000-8000-00000000c00${client}', ${ORG});` : ""}`));

  const at = `/api/v2/machines/${desk.machine}/grants`;
  const list = async (path = at) => (await A.call("GET", path)).json;
  const first = await list(), who = Object.fromEntries(first.people.map((p) => [p.name, p]));
  record("list", "the people with role and clients, and the owner's own line with everything", first.managed === true && first.people.length === 7 && who.owner?.you && !who.ravi?.you && who.ravi?.clients.join() === "Client 1" && who.vera?.clients === null && who.sam?.active === false
    && first.grants.length === 1 && first.grants[0].member_id === who.owner.member_id && first.grants[0].capabilities.join() === ALL.join() && first.grants[0].expires_at === null, JSON.stringify(first));
  const give = (name, capabilities, more = {}, path = at) => A.call("POST", path, { member_id: who[name]?.member_id ?? name, capabilities, ...more });
  const said = (r, status, code) => r.status === status && (r.json?.error?.code ?? "") === (code ?? "");
  const live = () => sql(`SELECT coalesce(string_agg(u.username || ':' || array_to_string(g.capabilities, ',') || ':' || (g.expires_at IS NOT NULL), ' ' ORDER BY u.username, g.capabilities), '') FROM infrastructure.machine_grants g JOIN identity.users u ON u.id = g.grantee_user_id WHERE g.machine_id = ${MC} AND g.revoked_at IS NULL AND u.username <> 'owner'`);

  // ======== give
  const until = now() + 3600_000;
  const r1 = await give("ravi", ["git_write", "view", "git", "layout_edit"], { expires_at: until, reason: "  Helps with the build " });
  const g1 = (await list()).grants.find((g) => g.grant_id === r1.json?.grant_id);
  record("give", "a person gets exactly what was chosen, until the time, with who and why", said(r1, 201) && live() === "ravi:view,arrange,git,commit:true" && g1?.expires_at === until && g1.reason === "Helps with the build" && g1.granted_by === "owner" && g1.capabilities.join() === "view,layout_edit,git,git_write", JSON.stringify([r1, g1, live()]));
  const bad = [];
  for (const [name, r, status, code] of [
    ["not yet: vault_use", await give("ravi", ["view", "vault_use"]), 422, "invalid"], ["unknown", await give("ravi", ["root"]), 422, "invalid"], ["nothing", await give("ravi", []), 422, "invalid"],
    ["without view", await give("ravi", ["control"]), 422, "invalid"], ["in the past", await give("priya", ["view"], { expires_at: now() - 1000 }), 422, "invalid"], ["a long reason", await give("priya", ["view"], { reason: "x".repeat(201) }), 422, "invalid"],
    ["a viewer types", await give("vera", ["view", "control"]), 422, "role_too_small"], ["an auditor looks", await give("asha", ["view"]), 422, "role_too_small"], ["a suspended person", await give("sam", ["view"]), 404, "no_such_person"],
    ["nobody", await give(wire("mb_"), ["view"]), 404, "no_such_person"], ["not an id", await give("mb_x", ["view"]), 404, "no_such_person"], ["no machine", await give("priya", ["view"], {}, `/api/v2/machines/${wire("mc_")}/grants`), 404, "not_found"],
    ["NAS on a desktop", await give("priya", ["nas_admin"], { expires_at: until }), 422, "not_a_nas"], ["given twice", await give("ravi", ["view"]), 409, "grants_changed"], ["an old view", await give("ravi", ["view"], { replaces: [wire("gr_")] }), 409, "grants_changed"],
  ]) if (!said(r, status, code)) bad.push(`${name}: ${r.status} ${JSON.stringify(r.json)}`);
  record("give", "what makes no sense is refused with its reason, and changes nothing", !bad.length && live() === "ravi:view,arrange,git,commit:true", bad.join("; ") + live());

  // ======== change and take away
  const r2 = await give("ravi", ["view"], { replaces: [r1.json.grant_id] });
  record("change", "a change replaces what the person had", said(r2, 201) && live() === "ravi:view:false", JSON.stringify(r2.json) + live());
  const cross = await A.call("DELETE", `/api/v2/machines/${other.machine}/grants/${r2.json.grant_id}`);
  record("take away", "not through another machine", said(cross, 404, "not_found") && live() === "ravi:view:false");
  const [d1, d2] = [await A.call("DELETE", `${at}/${r2.json.grant_id}`), await A.call("DELETE", `${at}/${r2.json.grant_id}`)];
  record("take away", "ends it, once", d1.status === 200 && d1.json.revoked === true && said(d2, 404, "not_found") && live() === "" && (await list()).grants.length === 1, `${d1.status} ${d2.status} ${live()}`);
  const events = sql(`SELECT string_agg(event_type || ':' || coalesce(detail->>'replaced', '-') || ':' || (machine_id = ${MC})::int, ' ' ORDER BY chain_seq) FROM activity.security_audit_events WHERE event_type LIKE 'grant.%'`);
  const journal = sql("SELECT string_agg(kind, ' ' ORDER BY seq) FROM platform.security_journal WHERE kind LIKE 'grant_%' AND user_id = '0beefbee-0000-7000-8000-00000000a000'");
  record("record", "each step is in the audit and in the journal for a rollback", events === "grant.issued:-:1 grant.revoked:true:1 grant.issued:-:1 grant.revoked:false:1" && journal === "grant_issued grant_revoked grant_issued grant_revoked", `${events} | ${journal}`);

  // ======== the owner's own access, through the same page
  const mine = (await list()).grants[0], look = () => A.call("GET", `/api/v2/machines/${desk.machine}`), start1 = () => A.call("POST", `/api/v2/machines/${desk.machine}/terminals`, {});
  const less = await give("owner", ["view"], { replaces: [mine.grant_id] });
  const [see, begin] = [await look(), await start1()];
  record("own", "the owner with less may look and not start", said(less, 201) && see.status === 200 && said(begin, 403, "not_permitted"), `${less.status} ${see.status} ${begin.status}`);
  await A.call("DELETE", `${at}/${less.json.grant_id}`);
  const none = await look(), back = await give("owner", ALL);
  record("own", "without any, not even look; and can take it back", said(none, 403, "not_permitted") && said(back, 201) && (await look()).status === 200 && (await start1()).json?.error?.code !== "not_permitted", `${none.status} ${back.status}`);

  // ======== OC-16: a machine that the Hub reaches itself
  const both = [await give("ravi", ["view"]), await give("meena", ["view"])];
  record("one client", "people of two clients may use a desktop of their own account", both.every((r) => said(r, 201)), JSON.stringify(both.map((r) => r.json)));
  for (const r of both) await A.call("DELETE", `${at}/${r.json.grant_id}`);
  sql(`UPDATE infrastructure.machines SET route = 'hub-ssh', role = 'nas-host' WHERE id = ${MC}`);
  const [c1, same, c2] = [await give("ravi", ["view", "control"]), await give("priya", ["view"]), await give("meena", ["view"])];
  record("one client", "on a machine of the Hub the second client is refused, the same client is not", said(c1, 201) && said(same, 201) && said(c2, 409, "other_client") && live() === "priya:view:false ravi:view,control:false", JSON.stringify([c1.json, same.json, c2.json]) + live());

  // ======== Q13: managing a NAS
  const nas = [await give("priya", ["nas_admin"]), await give("priya", ["view", "nas_admin"], { expires_at: until }), await give("ravi", ["nas_admin"], { expires_at: until }), await give("priya", ["nas_admin"], { expires_at: until })];
  record("nas", "it needs an end and an administrator, and stands beside the other access", said(nas[0], 422, "invalid") && said(nas[1], 422, "invalid") && said(nas[2], 422, "role_too_small") && said(nas[3], 201) && live() === "priya:nas_admin:true priya:view:false ravi:view,control:false", JSON.stringify(nas.map((r) => r.json)) + live());
  const refused = (set) => { try { sql(`UPDATE infrastructure.machine_grants SET ${set} WHERE machine_id = ${MC} AND 'nas_admin' = ANY (capabilities)`); return false; } catch { return true; } };
  record("nas", "the database holds both rules too", refused("expires_at = NULL") && refused("capabilities = '{view,nas_admin}'"));

  // ======== who may do this
  const B = browser(); await B.login(PW);
  const cold = [await B.call("POST", at, { member_id: who.vera.member_id, capabilities: ["view"] }), await B.call("DELETE", `${at}/${c1.json.grant_id}`)];
  record("step-up", "giving and taking away need the password again", cold.every((r) => said(r, 403, "reauth_required")) && (await B.call("GET", at)).status === 200, JSON.stringify(cold.map((r) => r.json)));
  sql("UPDATE identity.memberships SET role_code = 'operator' WHERE user_id = (SELECT id FROM identity.users WHERE username = 'owner')");
  const op = [await A.call("GET", at), await give("vera", ["view"]), await A.call("DELETE", `${at}/${c1.json.grant_id}`)];
  record("role", "an operator neither sees nor changes the list, whatever their own access", op.every((r) => said(r, 403, "not_permitted")), JSON.stringify(op.map((r) => r.json)));
} catch (e) {
  record("run", "the test ran to its end", false, e.stack);
} finally {
  await stop().catch(() => {});
}
finish("m14-grants");
