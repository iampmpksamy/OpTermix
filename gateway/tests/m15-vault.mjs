// M15-S1 (#124): the recovery kit over the wire: a real Hub with PostgreSQL, and the real vault process as a user of its own in a container
// without a network. Turning it on, a wrong passphrase, a new kit, a lost key file, no kit at all, and what the database and the logs hold.
// Started by scripts/m13/isolation-test.sh m15-vault. Every key is made here and thrown away.
import { execFileSync, spawnSync } from "node:child_process";
import { createHmac } from "node:crypto";
import { chmodSync, mkdirSync, readFileSync } from "node:fs";
import { NEW_HUB, PG_APP_FILE, PG_CONTAINER, WORK, browser, data, finish, record, sleep, sql, start, stop, until } from "./m13-kit.mjs";

const PW = "a passphrase for the vault test", KIT = "copper lantern orbit velvet", KIT2 = "marble thunder willow canoe";
const IMAGE = "ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09", name = `optermix-m15-vault-${process.pid}`, dir = `${WORK}/vault`;
const docker = (...a) => execFileSync("docker", a, { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
const inside = (script) => docker("run", "--rm", "--network", "none", "-v", `${dir}:/v`, IMAGE, "bash", "-c", script).trim();
const vaultUp = async () => {
  docker("run", "-d", "--name", name, "--network", "none", "--cap-drop", "ALL", "--security-opt", "no-new-privileges", "--read-only", "-u", "12001:12001", "-v", `${NEW_HUB}:/hub:ro`, "-v", `${dir}/keys:/keys`, "-v", `${dir}/run:/run/vault`, IMAGE,
    "/hub", "vault", "/keys", "/run/vault/s", String(process.getuid()));
  if (!(await until(() => spawnSync(NEW_HUB, ["vault-check", `${dir}/run/s`]).status === 0, 10000))) throw new Error("no vault: " + docker("logs", name));
};
let logs = "";
const vaultDown = () => { const r = spawnSync("docker", ["logs", name], { encoding: "utf8" }); logs += (r.stdout ?? "") + (r.stderr ?? ""); spawnSync("docker", ["rm", "-f", name]); };
const unbase32 = (s) => { let bits = ""; for (const c of s) bits += "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".indexOf(c).toString(2).padStart(5, "0"); return Buffer.from(bits.match(/.{8}/g).map((b) => parseInt(b, 2))); };
const totp = (secret, step) => { const n = Buffer.alloc(8); n.writeBigUInt64BE(BigInt(step)); const m = createHmac("sha1", unbase32(secret)).update(n).digest(), o = m[19] & 15; return String((m.readUInt32BE(o) & 0x7fffffff) % 1e6).padStart(6, "0"); };
const said = (r, status, code) => r.status === status && (r.json?.error?.code ?? "") === (code ?? "");
const show = (...r) => JSON.stringify(r.map((x) => [x.status, x.json && { ...x.json, kit: typeof x.json.kit === "string" ? "(a kit)" : x.json.kit }]));

mkdirSync(`${dir}/keys`, { recursive: true }); mkdirSync(`${dir}/run`); chmodSync(dir, 0o755);
try {
  inside("chmod 700 /v/keys && chmod 755 /v/run && chown 12001:12001 /v/keys /v/run");
  await vaultUp();
  const settings = { OPTERMIX_HUB_DATABASE_URL_FILE: PG_APP_FILE, OPTERMIX_HUB_VAULT_SOCKET: `${dir}/run/s` };
  await start(NEW_HUB, settings);
  const A = browser(), V = "/api/v2/vault", state = async (c = A) => (await c.call("GET", V)).json;
  await A.call("POST", "/api/v1/setup", { token: readFileSync(`${data}/setup-token`, "utf8").trim(), username: "owner", password: PW });
  await A.login(PW);

  // ======== who may
  const cold = await A.call("POST", `${V}/kit`, { passphrase: KIT });
  await A.call("POST", "/api/v2/auth/reauth", { password: PW });
  const noCode = await A.call("POST", `${V}/kit`, { passphrase: KIT });
  record("who", "not without the password, and not without a second factor", said(cold, 403, "reauth_required") && said(noCode, 409, "needs_second_factor"), show(cold, noCode));
  const offer = (await A.call("POST", "/api/v2/auth/mfa/totp")).json;
  let step = Math.floor(Date.now() / 30000);
  const on = await A.call("POST", "/api/v2/auth/mfa/totp/confirm", { enrolment_id: offer.enrolment_id, code: totp(offer.secret, step) });
  if (on.status !== 200) throw new Error("second factor: " + show(on));
  const s0 = await state(), admin = (v) => sql(`UPDATE identity.users SET is_instance_admin = ${v} WHERE username = 'owner'`);
  admin(false);
  const other = [await state(), await A.call("POST", `${V}/kit`, { passphrase: KIT }), await A.call("POST", `${V}/empty`)];
  admin(true);
  record("who", "somebody who does not run the Hub sees only that it is not ready", s0.state === "off" && s0.second_factor && JSON.stringify(other[0]) === '{"state":"not_ready","may_manage":false}' && other[1].status === 403 && other[2].status === 403, JSON.stringify([s0, other[0], other[1].json, other[2].json]));

  // ======== turning it on
  const short = await A.call("POST", `${V}/kit`, { passphrase: "too short" }), typo = await A.call("POST", `${V}/kit`, { passphrase: { secret: KIT } });
  record("first kit", "a short passphrase is refused, and a refusal never repeats what was typed", said(short, 422, "vault_refused") && typo.status === 400 && !JSON.stringify(typo.json).includes("copper"), show(short, typo));
  const lost = await A.call("POST", `${V}/kit`, { passphrase: KIT }), made = await A.call("POST", `${V}/kit`, { passphrase: KIT }), s1 = await state();
  record("first kit", "made, shown once, and in use for nothing yet; a second one replaces it", lost.status === 200 && made.status === 200 && /^optermix-recovery-kit-[0-9A-F]{4}\.txt$/.test(made.json.file) && s1.state === "unchecked" && s1.kit === null && s1.waiting.kit_id === made.json.kit_id && !JSON.stringify(s1).includes("optermix-kit-v1") && sql("SELECT count(*) FROM platform.vault_root_keys") === "1" && inside("ls /v/keys/*.key | wc -l") === "1", show(made) + JSON.stringify(s1));
  const [wrong, stale, junk] = [await A.call("POST", `${V}/kit/check`, { kit: made.json.kit, passphrase: KIT2 }), await A.call("POST", `${V}/kit/check`, { kit: lost.json.kit, passphrase: KIT }), await A.call("POST", `${V}/kit/check`, { kit: "a shopping list", passphrase: KIT })];
  record("first kit", "a wrong passphrase, an earlier kit and another file turn nothing on", [wrong, stale, junk].every((r) => said(r, 422, "vault_refused")) && (await state()).state === "unchecked", show(wrong, stale, junk));
  const ok = await A.call("POST", `${V}/kit/check`, { kit: made.json.kit.replaceAll("\n", "\r\n"), passphrase: KIT }), s2 = await state();
  record("first kit", "opened once, the vault is on and the organization has a key", ok.status === 200 && s2.state === "on" && s2.kit.kit_id === made.json.kit_id && s2.waiting === null && sql("SELECT count(*) FROM identity.organization_keys k JOIN platform.vault_root_keys r ON r.id = k.root_key_id AND r.in_use_from IS NOT NULL") === "1", show(ok) + JSON.stringify(s2));
  const again = await A.call("POST", `${V}/kit/check`, { kit: made.json.kit, passphrase: KIT });
  record("first kit", "it can be tested again later", again.status === 200, show(again));

  // ======== a new kit
  const next = await A.call("POST", `${V}/kit`, { passphrase: KIT2 }), s3 = await state(), before = sql("SELECT encode(wrapped, 'hex') FROM identity.organization_keys");
  const swap = await A.call("POST", `${V}/kit/check`, { kit: next.json.kit, passphrase: KIT2 }), s4 = await state();
  const oldKit = await A.call("POST", `${V}/kit/check`, { kit: made.json.kit, passphrase: KIT });
  record("new kit", "the vault goes on with the old key until the new kit was opened, then the old one is gone", s3.state === "on" && s3.kit.kit_id === made.json.kit_id && s3.waiting.kit_id === next.json.kit_id && swap.status === 200 && s4.kit.kit_id === next.json.kit_id && before !== sql("SELECT encode(wrapped, 'hex') FROM identity.organization_keys") && said(oldKit, 422, "vault_refused") && inside("ls /v/keys/*.key | wc -l") === "1", show(next, swap, oldKit) + JSON.stringify([s3, s4]));

  // ======== the vault is away, comes back, comes back empty
  vaultDown();
  const away = [await state(), await A.call("POST", `${V}/kit`, { passphrase: KIT })];
  await vaultUp();
  record("away", "without the vault process the Hub says so and works; started again, the vault is on", away[0].state === "unreachable" && said(away[1], 503, "vault_unreachable") && (await A.call("GET", "/api/v2/machines")).status === 200 && (await state()).state === "on", JSON.stringify(away[0]) + show(away[1]));
  vaultDown(); inside("rm /v/keys/*"); await vaultUp();
  const s5 = await state(), blocked = await A.call("POST", `${V}/kit`, { passphrase: KIT }), not = await A.call("POST", `${V}/open`, { kit: made.json.kit, passphrase: KIT });
  const back = await A.call("POST", `${V}/open`, { kit: next.json.kit, passphrase: KIT2 }), s6 = await state(), twice = await A.call("POST", `${V}/open`, { kit: next.json.kit, passphrase: KIT2 }), full = await A.call("POST", `${V}/empty`);
  record("key file lost", "an empty vault folder with the same database: only the right kit opens it", s5.state === "key_missing" && s5.kit.key_file.startsWith("vault-") && said(blocked, 409, "key_missing") && said(not, 422, "vault_refused") && back.status === 200 && s6.state === "on" && said(twice, 409, "not_missing") && said(full, 409, "not_missing"), show(blocked, not, back, twice, full) + JSON.stringify([s5, s6]));
  const third = await A.call("POST", `${V}/kit`, { passphrase: KIT }), moved = await A.call("POST", `${V}/kit/check`, { kit: third.json.kit, passphrase: KIT });
  record("key file lost", "the restored key still opens what the database holds", moved.status === 200 && (await state()).kit.kit_id === third.json.kit_id, show(moved));

  // ======== neither key nor kit
  vaultDown(); inside("rm /v/keys/*"); await vaultUp();
  const gone = await A.call("POST", `${V}/empty`), s7 = await state();
  record("start empty", "without key and kit it can only start empty: nothing wrapped stays", gone.status === 200 && s7.state === "off" && s7.kit === null && sql("SELECT count(*) FROM identity.organization_keys") === "0", show(gone) + JSON.stringify(s7));
  const fresh = await A.call("POST", `${V}/kit`, { passphrase: KIT }), freshOk = await A.call("POST", `${V}/kit/check`, { kit: fresh.json.kit, passphrase: KIT });
  record("start empty", "and be turned on again", freshOk.status === 200 && (await state()).state === "on", show(freshOk));

  // ======== what stays behind (TM-26)
  const keyHex = inside("od -An -v -tx1 /v/keys/*.key | tr -d ' \\n'"), key = Buffer.from(keyHex, "hex");
  const dump = docker("exec", PG_CONTAINER, "pg_dump", "-U", "postgres", "-d", "optermix", "--data-only"), events = sql("SELECT string_agg(event_type, ' ' ORDER BY chain_seq) FROM activity.security_audit_events WHERE event_type LIKE 'vault.%'");
  vaultDown(); await sleep(200);
  const all = dump + logs + readFileSync(`${WORK}/hub.log`, "utf8");
  const found = [keyHex, key.toString("base64"), key.toString("base64url"), KIT, KIT2, "optermix-kit-v1", ...[made, next, third, fresh].map((m) => m.json.kit.split("optermix-kit-v1.")[1].trim().slice(0, 60))].filter((x) => all.includes(x));
  record("secrets", "no root key, kit or passphrase in the database, the Hub's log or the vault's", key.length === 32 && dump.includes("vault_root_keys") && !found.length, `${found.length} found`);
  record("secrets", "every step is in the audit", events === "vault.kit.made vault.kit.made vault.key.changed vault.kit.checked vault.kit.made vault.key.changed vault.opened vault.kit.made vault.key.changed vault.emptied vault.kit.made vault.key.changed", events);
  const journal = sql("SELECT string_agg(replace(kind, 'credential_vault_key_', ''), ' ' ORDER BY seq) FROM platform.security_journal WHERE subject_table = 'platform.vault_root_keys'");
  record("secrets", "every change of the root key is in the security journal", (journal.match(/in_use/g) ?? []).length === 4 && (journal.match(/retired/g) ?? []).length === 3, journal);
  await stop();
} finally {
  vaultDown();
  try { inside("rm -rf /v/keys /v/run"); } catch {}
  await stop().catch(() => {});
}
finish("m15-vault");
