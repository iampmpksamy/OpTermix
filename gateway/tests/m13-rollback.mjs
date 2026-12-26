// M13-S5 (#110): the way back from PostgreSQL, over the wire. A Hub of the previous release gets real desktops, phones and browser
// sessions; it moves to PostgreSQL; there devices are revoked, a key is rotated, the password changes and new devices pair; then
// `optermix-hub to-sqlite` makes a file for the previous release, which must refuse everything PostgreSQL refused.
// Gate RG-1 to RG-5, RG-7 and RG-8 of design/database/ROLLBACK-SECURITY.md. Started by scripts/m13/rollback-test.sh.
import { execFileSync } from "node:child_process";
import { randomBytes } from "node:crypto";
import { copyFileSync, existsSync, readFileSync, readdirSync, renameSync } from "node:fs";
import { NEW_HUB, OLD_HUB, PG_APP_FILE, WORK, asks, browser, connects, data, edKey, finish, helloOf, link, pairDesktop, pairPhone, record, sha256, sleep, sql, start, stop, tool } from "./m13-kit.mjs";

const PW1 = "the password before the move", PW2 = "the password after the move";
try {
  // ======== the previous release, on SQLite
  await start(OLD_HUB);
  const A = browser();
  await A.call("POST", "/api/v1/setup", { token: readFileSync(`${data}/setup-token`, "utf8").trim(), username: "owner", password: PW1 });
  await A.login(PW1);
  const B = browser(); await B.login(PW1);
  await A.call("POST", "/api/v2/auth/reauth", { password: PW1 });
  await A.call("PUT", "/api/v2/settings/ecosystem", { connectors_enabled: true, mobile_enabled: true });
  const H = (await A.call("GET", "/api/v2/hub")).json;
  const gone = await pairDesktop(A, H, "Revoked later"), turned = await pairDesktop(A, H, "Rotated later"), kept = await pairDesktop(A, H, "Kept");
  const phoneGone = await pairPhone(A, H, "Phone revoked later"), phoneKept = await pairPhone(A, H, "Phone kept");
  record("setup", "the previous release accepts three desktops, two phones and two browsers",
    (await connects(H, gone)) && (await connects(H, turned)) && (await connects(H, kept)) && (await asks(H, phoneGone)) === 200 && (await asks(H, phoneKept)) === 200 && (await A.in()) && (await B.in()));
  await stop();

  // ======== the move
  const copy = `${WORK}/copy.db`, key = `${copy}.hub.key`;
  let r = tool("backup", copy); if (!r.ok) throw new Error(r.text);
  r = tool("to-postgres", copy, key); if (!r.ok) throw new Error(r.text);
  r = tool("to-sqlite", copy, key, `${WORK}/early.db`);
  record("order", "before the cutover there is no way back to make: E_NO_CUTOVER", !r.ok && r.text.includes("E_NO_CUTOVER"), r.text);
  r = tool("close-sqlite"); if (!r.ok) throw new Error(r.text);
  const copySum = sha256(readFileSync(copy)).toString("hex");
  const onPg = { OPTERMIX_HUB_DATABASE_URL_FILE: PG_APP_FILE };
  await start(NEW_HUB, onPg);

  // ======== changes on PostgreSQL, each one shown to work there
  await A.call("POST", "/api/v2/auth/reauth", { password: PW1 });
  const w1 = await A.call("POST", `/api/v2/devices/${gone.id}/revoke`, {}), w2 = await A.call("POST", `/api/v2/devices/${phoneGone.id}/revoke`, {});
  const L = await link(H, turned); L.send(helloOf(turned)); await L.msg("hello.ack");
  const next = edKey(), ts = Date.now(), msg = ["rea-rotate.v1", H.hub_id, turned.id, next.pub, String(ts)].join("\n");
  L.send({ t: "device.rotate", new_pubkey: next.pub, ts, sig_old: turned.key.sign(msg), sig_new: next.sign(msg) });
  const acked = !!(await L.msg("rotate.ack")); await L.close();
  const L2 = await link(H, turned, next); L2.send(helloOf(turned)); await L2.msg("hello.ack"); L2.send({ t: "rotate.done" }); await sleep(400); await L2.close();
  const bId = (await B.call("GET", "/api/v1/sessions")).json.sessions.find((s) => s.current).id;
  await A.call("DELETE", `/api/v1/sessions/${bId}`);
  const pw = await A.call("POST", "/api/v1/auth/password", { current: PW1, new: PW2 });
  const C = browser(); await C.login(PW2);
  await A.call("POST", "/api/v2/auth/reauth", { password: PW2 });
  const added = await pairDesktop(A, H, "Paired after the move"), phoneAdded = await pairPhone(A, H, "Phone paired after the move");
  const dev = (await A.call("GET", "/api/v2/devices")).json; const list = Array.isArray(dev) ? dev : dev.devices;
  const n1 = await A.call("PATCH", `/api/v2/devices/${kept.id}`, { name: "Kept, renamed", base_rev: list.find((d) => d.device_id === kept.id)?.rev });
  const m0 = (await A.call("GET", `/api/v2/machines/${kept.machine}`)).json;
  const n2 = await A.call("PATCH", `/api/v2/machines/${kept.machine}`, { display_name: "Machine, renamed", base_rev: m0.rev });
  const n3 = await A.call("DELETE", `/api/v2/machines/${gone.machine}?confirm=forget`);
  const n4 = await A.call("PUT", "/api/v2/settings/ecosystem", { hub_name: "Renamed Hub" });
  const p0 = (await A.call("GET", "/api/v2/prefs")).json;
  const n5 = await A.call("PATCH", "/api/v2/prefs", { op_id: "op_" + Array.from(randomBytes(26), (b) => "0123456789abcdefghjkmnpqrstvwxyz"[b & 31]).join(""), changes: [{ key: "appearance", value: "light", base_rev: p0.revs?.appearance ?? 0 }] });
  // Another person with a device of their own: nothing in the Hub makes one yet, so the test does.
  const guest = { name: "Someone else's", key: edKey(), core: randomBytes(16).toString("hex") };
  sql(`INSERT INTO identity.users (id, username, password_hash, status, created_at, updated_at) VALUES ('00000000-0000-7000-8000-00000000beef', 'guest', 'x', 'active', now(), now());
    INSERT INTO identity.memberships (id, organization_id, user_id, role_code, status, created_at) SELECT uuidv7(), id, '00000000-0000-7000-8000-00000000beef', 'viewer', 'active', now() FROM identity.organizations;
    INSERT INTO identity.devices (id, user_id, kind, capability_class, name, os, arch, app_version, connector_version, key_alg, public_key, public_key_fpr, key_store, scopes, created_at, approved_at, approved_by_session_hash, expires_at)
    VALUES ('0beefbee-0000-7000-8000-00000000beef', '00000000-0000-7000-8000-00000000beef', 'desktop', 'full', 'guest', 'linux', 'x86_64', '1', '1', 'ed25519', decode('${Buffer.from(guest.key.pub, "base64url").toString("hex")}', 'hex'), 'f', 'file', '{connector}', now(), now(), 's', now() + interval '90 days');`);
  guest.id = sql("SELECT optermix.uuid_to_wire('0beefbee-0000-7000-8000-00000000beef', 'dv_', NULL)");
  record("setup", "on PostgreSQL: two devices revoked, a key rotated, a session ended, the password changed, two devices added, five things renamed or changed",
    w1.status === 200 && w2.status === 200 && acked && pw.status < 300 && [n1, n2, n3, n4, n5].every((x) => x.status < 300) && !(await connects(H, gone)) && !(await connects(H, turned)) && (await connects(H, turned, next)) && (await connects(H, added)) &&
    (await asks(H, phoneGone)) === 403 && (await asks(H, phoneAdded)) === 200 && !(await B.in()) && (await A.in()) && (await C.in()),
    JSON.stringify([w1.status, w2.status, acked, pw.status, [n1, n2, n3, n4, n5].map((x) => [x.status, x.json?.error])]));

  // ======== the tool refuses what is not safe
  const to = `${WORK}/back.db`;
  const refused = (gate, name, code, text = "") => { const x = tool("to-sqlite", copy, key, to); record(gate, `${name}: ${code}, no file`, !x.ok && x.text.includes(code) && x.text.includes(text) && !readdirSync(WORK).some((f) => f.startsWith("back.db")), x.text); };
  refused("order", "while the Hub runs", "E_IN_USE");
  await stop();
  const other = tool("to-sqlite", `${WORK}/other.db`, `${WORK}/other.db.hub.key`, to);
  record("order", "from another Hub's copy: E_WRONG_COPY", !other.ok && other.text.includes("E_WRONG_COPY"), other.text);
  const t0 = sql("SELECT row_counts->>'journal_seq' FROM platform.schema_migrations WHERE version = 'cutover-T0'");
  sql("UPDATE platform.schema_migrations SET row_counts = jsonb_build_object('journal_seq', 1000000) WHERE version = 'cutover-T0'");
  const naive = tool("to-sqlite", copy, key, to);
  record("RG-2", "the plain copy, nothing replayed, would bring back the revoked devices, the rotated key, the ended session and the old password; refused, no file",
    !naive.ok && naive.text.includes("E_ROLLBACK_UNSAFE") && [`device ${gone.id}`, `device ${phoneGone.id}`, `ended key of device ${turned.id}`, "browser session", "old password"].every((x) => naive.text.includes(x)) && !existsSync(to), naive.text);
  sql(`UPDATE platform.schema_migrations SET row_counts = jsonb_build_object('journal_seq', ${t0}) WHERE version = 'cutover-T0'`);
  sql(`CREATE TABLE public.lost AS SELECT * FROM platform.security_journal WHERE kind = 'device_revoked' AND subject_wire_id = '${gone.id}'; DELETE FROM platform.security_journal WHERE seq IN (SELECT seq FROM public.lost)`);
  refused("RG-3", "one revocation is missing from the journal", "E_ROLLBACK_UNSAFE", `device ${gone.id}`);
  sql("INSERT INTO platform.security_journal OVERRIDING SYSTEM VALUE SELECT * FROM public.lost; DROP TABLE public.lost");
  const grant = `machine_id = optermix.wire_to_uuid('${kept.machine}', 'mc_')`;
  sql(`UPDATE infrastructure.machine_grants SET capabilities = '{view}' WHERE ${grant}`);
  refused("RG-4", "the owner may only look at one machine", "E_ROLLBACK_BLOCKED");
  sql(`UPDATE infrastructure.machine_grants SET revoked_at = now() WHERE ${grant}`);
  refused("RG-4", "the owner's access to one machine was taken away (M14-S2)", "E_ROLLBACK_BLOCKED");
  // Managing a NAS is nothing that SQLite would give back: this one must not stop the way back below.
  sql(`UPDATE infrastructure.machine_grants SET revoked_at = NULL WHERE ${grant};
    INSERT INTO infrastructure.machine_grants (id, organization_id, machine_id, grantee_user_id, capabilities, issued_by, issued_at, expires_at) SELECT '0beefbee-0000-7000-8000-00000000d001', organization_id, machine_id, grantee_user_id, '{nas_admin}', issued_by, now(), now() + interval '1 day' FROM infrastructure.machine_grants WHERE ${grant};
    UPDATE infrastructure.machine_grants SET revoked_at = now() WHERE id = '0beefbee-0000-7000-8000-00000000d001'`);
  sql(`UPDATE infrastructure.machine_grants SET capabilities = ARRAY['view','arrange','control','start','end','files','files_write','git','commit','agent_answer'] WHERE ${grant} AND revoked_at IS NULL; UPDATE identity.memberships SET role_code = 'viewer' WHERE role_code = 'owner'`);
  refused("RG-4", "the owner is no longer owner", "E_ROLLBACK_BLOCKED");
  sql("UPDATE identity.memberships SET role_code = 'owner' WHERE user_id <> '00000000-0000-7000-8000-00000000beef'");

  // ======== the way back
  const back = tool("to-sqlite", copy, key, to);
  record("RG-1", "once everything is as it was, the file is written; the copy is byte-identical", back.ok && existsSync(to) && sha256(readFileSync(copy)).toString("hex") === copySum, back.text);
  record("RG-8", "the report names what has no place on SQLite: another person and their device", back.text.includes('"people": 1') && back.text.includes('"devices of other people": 1'), back.text);
  record("RG-7", "the audit chain in PostgreSQL is still whole", sql("SET SESSION AUTHORIZATION optermix_worker; SELECT count(*) FROM optermix.verify_audit()") === "0");
  renameSync(`${data}/gateway.db`, `${WORK}/closed.db`); copyFileSync(to, `${data}/gateway.db`);
  await start(OLD_HUB);
  record("RG-1", "the previous release starts on it as the same Hub", (await A.call("GET", "/api/v2/hub")).json?.hub_id === H.hub_id && (await A.call("GET", "/api/v2/hub")).json?.hub_pubkey === H.hub_pubkey);
  record("RG-1", "it refuses the desktop and the phone that were revoked", !(await connects(H, gone)) && (await asks(H, phoneGone)) === 403);
  record("RG-1", "it refuses the key that was rotated away and takes the new one", !(await connects(H, turned)) && (await connects(H, turned, next)));
  record("RG-1", "it refuses the browser that was signed out, and one that signed in after the move; the one from before is still in", !(await B.in()) && !(await C.in()) && (await A.in()));
  record("RG-1", "it refuses the old password and takes the new one", (await browser().login(PW1)) === 401 && (await C.login(PW2)) === 200);
  record("RG-5", "it refuses the device of another person", !(await connects(H, guest)));
  record("RG-8", "devices that nobody touched, and those paired after the move, connect", (await connects(H, kept)) && (await connects(H, added)) && (await asks(H, phoneKept)) === 200 && (await asks(H, phoneAdded)) === 200);
  const d2 = (await C.call("GET", "/api/v2/devices")).json, l2 = Array.isArray(d2) ? d2 : d2.devices, m2 = (await C.call("GET", "/api/v2/machines")).json, p2 = (await C.call("GET", "/api/v2/prefs")).json;
  record("RG-8", "names, the forgotten machine, the Hub's name and the preferences are those of PostgreSQL",
    l2.find((d) => d.device_id === kept.id)?.name === "Kept, renamed" && m2.find((m) => m.machine_id === kept.machine)?.display_name === "Machine, renamed" && !m2.some((m) => m.machine_id === gone.machine) && m2.some((m) => m.machine_id === added.machine) &&
    (await C.call("GET", "/api/v2/hub")).json.name === "Renamed Hub" && p2.values?.appearance === "light", JSON.stringify([m2.map((m) => m.display_name), p2.values?.appearance]).slice(0, 300));
  await stop();
  const events = JSON.parse(execFileSync("python3", ["-I", "-c", "import sqlite3,sys,json; print(json.dumps([r[0] for r in sqlite3.connect('file:'+sys.argv[1]+'?mode=ro', uri=True).execute('SELECT event FROM audit')]))", to], { encoding: "utf8" }));
  record("RG-7", "its audit holds the replayed entries, the reconciliation and the events since the move", ["rollback_replayed", "rollback_reconciled", "device_revoked", "device_rotated", "password_changed", "machine_forgotten"].every((e) => events.includes(e)), [...new Set(events)].join(","));
} catch (e) {
  record("run", "the test ran to its end", false, e.stack);
} finally {
  await stop().catch(() => {});
}
finish("m13-rollback");
