// M14, gate RG-1, RG-5, RG-6 for the migrations after 0.16.0 (ROLLBACK-SECURITY.md section 9). A Hub 0.16.0 on PostgreSQL has devices, one of them
// revoked, and grants, one of them taken away. The new Hub's migrations run; nobody has more or less than before, what was ended stays ended,
// and the old Hub does not start on the new schema. The way back to a file for the old Hub is rollback-test.sh.
// Started by scripts/m14-upgrade-test.sh.
import { readFileSync } from "node:fs";
import { NEW_HUB, OLD_HUB, PG_APP_FILE, asks, base, browser, connects, data, finish, pairDesktop, pairPhone, record, sql, start, stop, tool } from "./m13-kit.mjs";

const PW = "a passphrase for the upgrade", env = { OPTERMIX_HUB_DATABASE_URL_FILE: PG_APP_FILE };
const versions = () => sql("SELECT string_agg(version, ' ' ORDER BY version) FROM platform.schema_migrations WHERE kind = 'ddl'");
const facts = () => sql(`SELECT json_build_object('grants', (SELECT json_agg(g ORDER BY id) FROM infrastructure.machine_grants g), 'devices', (SELECT json_agg(json_build_array(id, public_key, scopes, revoked_at) ORDER BY id) FROM identity.devices),
  'members', (SELECT json_agg(m ORDER BY id) FROM identity.memberships m), 'users', (SELECT json_agg(json_build_array(id, password_hash, status, is_instance_admin) ORDER BY id) FROM identity.users), 'machines', (SELECT json_agg(json_build_array(id, core_id, rev, deleted_at) ORDER BY id) FROM infrastructure.machines),
  'journal', (SELECT max(seq) FROM platform.security_journal), 'audit', (SELECT count(*) FROM activity.security_audit_events))`);
try {
  await start(OLD_HUB, env);
  const A = browser();
  await A.call("POST", "/api/v1/setup", { token: readFileSync(`${data}/setup-token`, "utf8").trim(), username: "owner", password: PW }); await A.login(PW);
  const up = () => A.call("POST", "/api/v2/auth/reauth", { password: PW }); await up();
  await A.call("PUT", "/api/v2/settings/ecosystem", { connectors_enabled: true, mobile_enabled: true });
  const H = (await A.call("GET", "/api/v2/hub")).json;
  const [kept, gone, shut] = [await pairDesktop(A, H, "Kept"), await pairDesktop(A, H, "Gone"), await pairDesktop(A, H, "Shut")], phone = await pairPhone(A, H, "Phone"), lost = await pairPhone(A, H, "Lost phone");
  await A.call("POST", `/api/v2/devices/${gone.id}/revoke`, {}); await A.call("POST", `/api/v2/devices/${lost.id}/revoke`, {});
  sql(`UPDATE infrastructure.machine_grants SET revoked_at = now() WHERE machine_id = optermix.wire_to_uuid('${shut.machine}', 'mc_')`);
  record("before", "a Hub 0.16.0 with devices and grants", H.version === "0.16.0" && (await connects(H, kept)) && !(await connects(H, gone)) && (await asks(H, phone)) === 200 && (await asks(H, lost)) === 403, H.version);
  await stop();
  const old = versions(), before = facts();
  let refused = ""; try { await start(NEW_HUB, env); await stop(); } catch (e) { refused = e.message; }
  record("order", "the new Hub does not start before its migrations", refused.includes("older than this Hub"), refused);
  const m = tool("migrate-postgres"), after = facts();
  record("upgrade", `the migrations after ${old.split(" ").at(-1)} run: ${versions().slice(old.length).trim()}`, m.ok && old.endsWith("0017_client_limits") && versions().length > old.length, m.text);
  record("RG-5", "nobody has more or less: every grant, device, member, password and machine as before, and no line in the journal", after === before);

  await start(NEW_HUB, env);
  const see = async (m) => (await A.call("GET", `/api/v2/machines/${m.machine}`)).status;
  record("RG-1", "what was ended before stays ended, what was open is open: devices, phones, the browser and the owner's access",
    (await connects(H, kept)) && !(await connects(H, gone)) && (await asks(H, phone)) === 200 && (await asks(H, lost)) === 403 && (await see(kept)) === 200 && (await see(shut)) === 403, `${await see(kept)} ${await see(shut)}`);
  await up();
  const at = `/api/v2/machines/${kept.machine}/grants`, g = (await A.call("GET", at)).json.grants[0], seq = () => Number(sql("SELECT max(seq) FROM platform.security_journal"));
  const s0 = seq(), cut = await A.call("DELETE", `${at}/${g.grant_id}`), cutPhone = await A.call("POST", `/api/v2/devices/${phone.id}/revoke`, {});
  const kinds = sql(`SELECT string_agg(kind, ' ' ORDER BY seq) FROM platform.security_journal WHERE seq > ${s0} AND kind IN ('grant_revoked', 'device_revoked')`);
  record("RG-6", "what is ended on the new Hub is in the journal, which a way back replays or stops at", cut.status === 200 && cutPhone.status === 200 && kinds === "grant_revoked device_revoked", kinds);
  await stop();
  let no = ""; try { await start(OLD_HUB, env); await stop(); } catch (e) { no = e.message; }
  record("RG-1", "the old Hub does not start on the new schema, so it cannot open anything again", no.includes("from a newer Hub"), no);
  await start(NEW_HUB, env);
  record("RG-1", "and after that the new Hub still refuses what was ended", (await see(kept)) === 403 && (await asks(H, phone)) === 403 && (await connects(H, kept)));
  record("RG-7", "the audit chain is whole", sql("SET SESSION AUTHORIZATION optermix_worker; SELECT count(*) FROM optermix.verify_audit()") === "0");
  // Tenant isolation: a new column or table without row security would be a hole.
  const open = sql("SELECT string_agg(c.oid::regclass::text, ' ') FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relkind IN ('r','p') AND n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform') AND NOT (c.relrowsecurity AND c.relforcerowsecurity)");
  const wrong = sql("SET SESSION AUTHORIZATION optermix_app; SELECT string_agg(p, '; ') FROM optermix.startup_problems() p");
  record("RG-5", "every table still has forced row security, and the start-up check finds nothing", open === "" && wrong === "", `${open} | ${wrong}`);
} catch (e) {
  record("run", "the test ran to its end", false, e.stack);
} finally {
  await stop().catch(() => {});
}
finish("m14-upgrade");
