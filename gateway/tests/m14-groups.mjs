// M14-S5 (#120): groups and tags of machines, and favourites, over the wire on a real Hub with PostgreSQL. What a group opens is the point:
// a machine that enters one is open to the people of the group. Started by scripts/m13/isolation-test.sh m14-groups.
import { readFileSync } from "node:fs";
import { wire } from "./m13-routes.mjs";
import { NEW_HUB, PG_APP_FILE, base, browser, data, finish, helloOf, link, pairDesktop, record, sql, start, stop } from "./m13-kit.mjs";

const PW = "a passphrase for the groups";
try {
  await start(NEW_HUB, { OPTERMIX_HUB_DATABASE_URL_FILE: PG_APP_FILE });
  const A = browser();
  await A.call("POST", "/api/v1/setup", { token: readFileSync(`${data}/setup-token`, "utf8").trim(), username: "owner", password: PW });
  await A.login(PW);
  await A.call("POST", "/api/v2/auth/reauth", { password: PW });
  await A.call("PUT", "/api/v2/settings/ecosystem", { connectors_enabled: true });
  const H = (await A.call("GET", "/api/v2/hub")).json;
  const [m1, m2, m3] = [await pairDesktop(A, H, "One"), await pairDesktop(A, H, "Two"), await pairDesktop(A, H, "Three")];
  const B = browser(); await B.login(PW); // signed in, and not stepped up
  const G = "/api/v2/machine-groups", said = (r, status, code) => r.status === status && (r.json?.error?.code ?? "") === (code ?? "");
  const list = async () => (await B.call("GET", G)).json, ORG = "(SELECT id FROM identity.organizations LIMIT 1)";
  const role = (r) => sql(`UPDATE identity.memberships SET role_code = '${r}' WHERE user_id = (SELECT id FROM identity.users WHERE username = 'owner')`);
  const uuid = (id, p) => `optermix.wire_to_uuid('${id}', '${p}')`;

  // ======== groups
  const c1 = await B.call("POST", G, { name: " build ", machines: [m1.machine, m1.machine] }), c2 = await B.call("POST", G, { name: "Büro" });
  let l = await list();
  record("groups", "made with and without machines, without the password", said(c1, 201) && said(c2, 201) && l.managed && l.groups.map((g) => `${g.name}:${g.machines.length}:${g.people}:${g.rev}`).join() === "build:1:0:1,Büro:0:0:1" && l.groups[0].machines[0] === m1.machine, JSON.stringify([c1, c2, l]));
  const g1 = c1.json.group_id, bad = [];
  for (const [what, r, status, code] of [
    ["the same name", await B.call("POST", G, { name: "BUILD" }), 409, "name_taken"], ["no name", await B.call("POST", G, { name: " " }), 422, "invalid"], ["a line break", await B.call("POST", G, { name: "a\nb" }), 422, "invalid"],
    ["no such machine", await B.call("POST", G, { name: "x", machines: [wire("mc_")] }), 404, "no_such_machine"], ["not an id", await B.call("POST", G, { name: "x", machines: ["x"] }), 404, "no_such_machine"],
    ["an old rev", await B.call("PATCH", `${G}/${g1}`, { name: "y", base_rev: 7 }), 409, "rev_mismatch"], ["no such group", await B.call("PATCH", `${G}/${wire("mg_")}`, { name: "y", base_rev: 1 }), 404, "not_found"],
    ["renamed to another's name", await B.call("PATCH", `${G}/${g1}`, { name: "büro", base_rev: 1 }), 409, "name_taken"], ["deleted without the password", await B.call("DELETE", `${G}/${g1}`), 403, "reauth_required"],
  ]) if (!said(r, status, code)) bad.push(`${what}: ${r.status} ${JSON.stringify(r.json)}`);
  record("groups", "what makes no sense is refused and changes nothing", !bad.length && JSON.stringify(await list()) === JSON.stringify(l), bad.join("; "));
  const e1 = await B.call("PATCH", `${G}/${g1}`, { name: "Build", machines: [m2.machine, m1.machine], base_rev: 1 });
  l = await list();
  record("groups", "renamed and given another machine, still without the password: nobody has access through it", said(e1, 200) && l.groups[0].name === "Build" && l.groups[0].machines.length === 2 && l.groups[0].rev === 2, JSON.stringify([e1, l]));

  // ======== access given to the group itself
  const people = (await B.call("GET", `/api/v2/machines/${m1.machine}/grants`)).json, me = people.people[0].member_id, at = (m) => `/api/v2/machines/${m.machine}/grants`;
  await A.call("DELETE", `${at(m1)}/${people.grants[0].grant_id}`);
  const shut = (await B.call("GET", `/api/v2/machines/${m1.machine}`)).status;
  const [outside, unknown, nas, coldG] = [await A.call("POST", at(m3), { group_id: g1, member_id: me, capabilities: ["view"] }), await A.call("POST", at(m1), { group_id: wire("mg_"), member_id: me, capabilities: ["view"] }),
    await A.call("POST", at(m1), { group_id: g1, member_id: me, capabilities: ["nas_admin"], expires_at: Date.now() + 3600_000 }), await B.call("POST", at(m1), { group_id: g1, member_id: me, capabilities: ["view"] })];
  const gg = await A.call("POST", at(m1), { group_id: g1, member_id: me, capabilities: ["view"], reason: "all of it" }), twice = await A.call("POST", at(m2), { group_id: g1, member_id: me, capabilities: ["view"] });
  const rows = (await B.call("GET", at(m2))).json.grants;
  record("group access", "given once, it opens every machine of the group and is shown on each", shut === 403 && said(gg, 201) && (await B.call("GET", `/api/v2/machines/${m1.machine}`)).status === 200 && rows.length === 2 && rows.some((g) => g.group_id === g1 && g.group === "Build" && g.grant_id === gg.json.grant_id), JSON.stringify([shut, gg.json, rows]));
  record("group access", "not through a machine outside it, not for a NAS, not twice, not without the password", said(outside, 404, "no_such_group") && said(unknown, 404, "no_such_group") && said(nas, 422, "not_a_nas") && said(twice, 409, "grants_changed") && said(coldG, 403, "reauth_required"), JSON.stringify([outside, unknown, nas, twice, coldG].map((r) => r.json)));
  const other = await A.call("DELETE", `${at(m3)}/${gg.json.grant_id}`), ended = await A.call("DELETE", `${at(m2)}/${gg.json.grant_id}`);
  record("group access", "taken away through any machine of the group and no other", said(other, 404, "not_found") && ended.status === 200 && (await B.call("GET", `/api/v2/machines/${m1.machine}`)).status === 403, `${other.status} ${ended.status}`);
  const noted = sql("SELECT string_agg(event_type || ':' || coalesce(detail->>'machine_group_id', '-') || ':' || coalesce(detail->>'machine_id', '-'), ' ' ORDER BY chain_seq DESC) FROM (SELECT * FROM activity.security_audit_events WHERE event_type LIKE 'grant.%' ORDER BY chain_seq DESC LIMIT 2) e");
  record("group access", "the audit names the group", noted === `grant.revoked:${g1}:- grant.issued:${g1}:-`, noted);

  // ======== a group that opens machines
  sql(`INSERT INTO infrastructure.machine_grants (id, organization_id, machine_group_id, grantee_user_id, capabilities, issued_by, issued_at) SELECT uuidv7(), ${ORG}, ${uuid(g1, "mg_")}, u.id, '{view}', u.id, now() FROM identity.users u WHERE username = 'owner';
    UPDATE infrastructure.machine_grants SET revoked_at = now() WHERE machine_id IS NOT NULL`);
  const sees = async (m) => (await B.call("GET", `/api/v2/machines/${m.machine}`)).status;
  record("access", "a group opens its machines and no other", (await list()).groups[0].people === 1 && (await sees(m1)) === 200 && (await sees(m2)) === 200 && (await sees(m3)) === 403);
  const all = [m1.machine, m2.machine, m3.machine];
  const [cold, still] = [await B.call("PATCH", `${G}/${g1}`, { machines: all, base_rev: 2 }), await sees(m3)];
  const less = await B.call("PATCH", `${G}/${g1}`, { machines: [m1.machine], base_rev: 2 });
  record("access", "putting a machine in needs the password now, taking one out does not", said(cold, 403, "reauth_required") && still === 403 && said(less, 200) && (await sees(m2)) === 403, `${JSON.stringify(cold.json)} ${still} ${less.status}`);
  const warm = await A.call("PATCH", `${G}/${g1}`, { machines: all, base_rev: 3 });
  record("access", "with it, the machine is open to the group's people", said(warm, 200) && (await sees(m3)) === 200, JSON.stringify(warm.json));

  // OC-16: ravi (client 1) and meena (client 2) have the group; a machine of the Hub may not enter
  sql(`INSERT INTO infrastructure.clients (id, organization_id, name, created_at) SELECT ('0beefbee-0000-7000-8000-00000000c00' || n)::uuid, ${ORG}, 'Client ' || n, now() FROM generate_series(1, 2) n;`);
  ["ravi", "meena"].forEach((n, i) => sql(`INSERT INTO identity.users (id, username, status, created_at, updated_at) VALUES ('0beefbee-0000-7000-8000-00000000a00${i}', '${n}', 'active', now(), now());
    INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) VALUES ('0beefbee-0000-7000-8000-00000000b00${i}', ${ORG}, '0beefbee-0000-7000-8000-00000000a00${i}', 'operator', 'active', now());
    INSERT INTO identity.membership_clients (membership_id, client_id, organization_id) VALUES ('0beefbee-0000-7000-8000-00000000b00${i}', '0beefbee-0000-7000-8000-00000000c00${i + 1}', ${ORG});
    INSERT INTO infrastructure.machine_grants (id, organization_id, machine_group_id, grantee_user_id, capabilities, issued_by, issued_at) SELECT uuidv7(), ${ORG}, ${uuid(g1, "mg_")}, '0beefbee-0000-7000-8000-00000000a00${i}', '{view}', u.id, now() FROM identity.users u WHERE username = 'owner'`));
  await A.call("PATCH", `${G}/${g1}`, { machines: [m1.machine], base_rev: 4 });
  sql(`UPDATE infrastructure.machines SET route = 'hub-ssh' WHERE id = ${uuid(m2.machine, "mc_")}`);
  const two = await A.call("PATCH", `${G}/${g1}`, { machines: [m1.machine, m2.machine], base_rev: 5 });
  record("access", "a machine that the Hub reaches itself does not enter a group with people of two clients", said(two, 409, "other_client") && (await list()).groups[0].machines.length === 1, JSON.stringify(two.json));

  // ======== who sees and changes them
  await B.call("PATCH", `${G}/${c2.json.group_id}`, { machines: [m3.machine], base_rev: 1 });
  const T = (m) => `/api/v2/machines/${m.machine}/tags`;
  const [t1, t3] = [await B.call("PUT", T(m1), { tags: ["#Prod", "backup", "prod"], was: [] }), await B.call("PUT", T(m3), { tags: ["lab"], was: [] })];
  const old = await B.call("PUT", T(m1), { tags: [], was: [] }), odd = await B.call("PUT", T(m1), { tags: ["two words"], was: ["backup", "prod"] });
  l = await list();
  record("tags", "written once each, in one order; an old view and a bad tag are refused", said(t1, 200) && said(t3, 200) && said(old, 409, "rev_mismatch") && said(odd, 422, "invalid") && JSON.stringify(l.tags[m1.machine]) === '["backup","prod"]', JSON.stringify([t1.json, old.json, odd.json, l.tags]));
  role("operator");
  const o = await list(), ops = [await B.call("POST", G, { name: "z" }), await B.call("PATCH", `${G}/${g1}`, { name: "z", base_rev: 5 }), await A.call("DELETE", `${G}/${g1}`), await B.call("PUT", T(m1), { tags: [], was: ["backup", "prod"] })];
  record("role", "an operator sees the groups and tags of the machines they see, not how many people a group has, and changes none",
    o.groups.length === 1 && o.groups[0].name === "Build" && o.groups[0].people === null && o.groups[0].machines.join() === m1.machine && Object.keys(o.tags).join() === m1.machine && ops.every((r) => said(r, 403, "not_permitted")), JSON.stringify([o, ops.map((r) => r.json)]));
  role("owner");

  // ======== the end of a machine and of a group
  sql(`UPDATE infrastructure.machine_grants SET capabilities = '{view,control}' WHERE machine_group_id = ${uuid(g1, "mg_")}`);
  const gone = await A.call("DELETE", `/api/v2/machines/${m1.machine}?confirm=forget`);
  record("end", "a forgotten machine leaves its groups, so that it does not come back open to their people", gone.status === 200 && (await list()).groups.find((g) => g.group_id === g1).machines.length === 0 && sql("SELECT count(*) FROM infrastructure.machine_group_members") === "1", JSON.stringify(gone.json));
  const d = await A.call("DELETE", `${G}/${g1}`), d2 = await A.call("DELETE", `${G}/${g1}`);
  record("end", "deleting a group ends the access given through it", said(d, 200) && said(d2, 404, "not_found") && sql(`SELECT count(*) FROM infrastructure.machine_grants WHERE machine_group_id = ${uuid(g1, "mg_")} AND revoked_at IS NULL`) === "0" && said(await B.call("POST", G, { name: "build" }), 201), JSON.stringify(d2.json));
  const seen = sql("SELECT string_agg(event_type || '=' || n, ' ' ORDER BY event_type) FROM (SELECT event_type, count(*) n FROM activity.security_audit_events WHERE event_type LIKE 'machine.group.%' OR event_type = 'machine.tagged' GROUP BY 1) x");
  record("record", "every change is in the audit", seen === "machine.group.changed=5 machine.group.created=3 machine.group.deleted=1 machine.tagged=2", seen);

  // ======== favourites
  const f = await B.call("PATCH", "/api/v2/prefs", { op_id: wire("op_"), changes: [{ key: "favorite_machines", value: [m3.machine], base_rev: 0 }] });
  const kept = (await A.call("GET", "/api/v2/prefs")).json;
  const s = await link(H, m3); s.send(helloOf(m3)); const pushed = await s.msg("prefs"); await s.close();
  record("favourites", "kept for the person; a desktop is not told, because one up to 0.16 would report the unknown name", f.status === 200 && f.json.results[0].ok && kept.values.favorite_machines[0] === m3.machine && (!pushed || !("favorite_machines" in pushed.values)), JSON.stringify([f.json, kept, pushed]));
} catch (e) {
  record("run", "the test ran to its end", false, e.stack);
} finally {
  await stop().catch(() => {});
}
finish("m14-groups");
