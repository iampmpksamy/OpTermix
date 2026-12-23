// Shared by the M13 tests that drive a real Hub over the wire: starting it, a browser, desktops (Ed25519) and phones (P-256) with
// real signatures. Settings come from the environment (scripts/m13/rollback-test.sh).
import { execFileSync, spawn, spawnSync } from "node:child_process";
import { createHash, createPrivateKey, createPublicKey, generateKeyPairSync, randomBytes, sign as edSign, sign as ecSign } from "node:crypto";
import { closeSync, openSync, readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
export const { NEW_HUB, OLD_HUB, WORK, PORT, PG_APP_FILE, PG_MIGRATOR, PG_CONTAINER } = process.env;
export const base = `http://127.0.0.1:${PORT}`, data = `${WORK}/data`;
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
export const until = async (pred, ms = 5000) => { const end = Date.now() + ms; while (Date.now() < end) { if (await pred()) return true; await sleep(40); } return false; };
export const sha256 = (d) => createHash("sha256").update(d).digest();
export const nonce = () => randomBytes(32).toString("base64url");
const normalize = (code) => code.toUpperCase().replace(/[- ]/g, "").replace(/[IL]/g, "1").replace(/O/g, "0");
export const sql = (text) => execFileSync("docker", ["exec", "-i", PG_CONTAINER, "psql", "-U", "postgres", "-d", "optermix", "-XAtq", "-v", "ON_ERROR_STOP=1"], { input: text, encoding: "utf8" }).trim();

// ---- the Hub, old or new
const settings = { REA_GW_BIND: `127.0.0.1:${PORT}`, REA_GW_DATA: data, REA_GW_HC: "/bin/false", REA_GW_ROOTS: `${WORK}/ws`, REA_GW_COOKIE_SECURE: "0", REA_GW_ORIGINS: base, REA_HUB_CONNECTORS: "1", REA_HUB_MOBILE: "1", HISTFILE: "", PATH: process.env.PATH, HOME: WORK };
let hub = null;
export async function start(program, extra = {}) {
  const log = openSync(`${WORK}/hub.log`, "a");
  hub = spawn(program, [], { env: { ...settings, ...extra }, stdio: ["ignore", log, log] });
  closeSync(log);
  hub.on("exit", () => { hub = null; });
  let ok = 0;
  if (!(await until(async () => { try { ok = (await fetch(`${base}/api/v1/health`)).ok ? ok + 1 : 0; } catch { ok = 0; } return ok >= 3 || !hub; }, 15000)) || !hub) throw new Error("the Hub did not start: " + readFileSync(`${WORK}/hub.log`, "utf8").slice(-600));
}
export const stop = async () => { if (!hub) return; hub.kill("SIGTERM"); if (!(await until(() => !hub, 10000))) throw new Error("the Hub did not stop"); };
export const tool = (...args) => { const r = spawnSync(NEW_HUB, args, { env: { ...settings, OPTERMIX_HUB_MIGRATE_URL: PG_MIGRATOR }, encoding: "utf8" }); return { ok: r.status === 0, text: r.stdout + r.stderr }; };

// ---- a browser
export const browser = () => {
  const c = { cookie: "", csrf: "" };
  c.call = async (method, path, body) => {
    const h = { origin: base };
    if (body !== undefined) h["content-type"] = "application/json";
    if (c.cookie) h.cookie = c.cookie;
    if (c.csrf) h["x-csrf-token"] = c.csrf;
    const r = await fetch(base + path, { method, headers: h, body: body === undefined ? undefined : JSON.stringify(body) });
    let json = null; try { json = await r.json(); } catch {}
    return { status: r.status, json, headers: r.headers };
  };
  c.login = async (password) => { const r = await c.call("POST", "/api/v1/auth/login", { username: "owner", password }); if (r.status === 200) { c.cookie = (r.headers.get("set-cookie") || "").split(";")[0]; c.csrf = r.json.csrf; } return r.status; };
  c.in = async () => (await c.call("GET", "/api/v1/sessions")).status === 200;
  return c;
};
export const post = async (path, body) => { const r = await fetch(base + path, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(body) }); return { status: r.status, json: await r.json().catch(() => null) }; };

// ---- a desktop: Ed25519 and the connector's sign-in
export const edKey = () => { const k = createPrivateKey({ key: Buffer.concat([Buffer.from("302e020100300506032b657004220420", "hex"), randomBytes(32)]), format: "der", type: "pkcs8" }); return { k, pub: createPublicKey(k).export({ format: "jwk" }).x, sign: (m) => edSign(null, Buffer.from(m), k).toString("base64url") }; };
export async function pairDesktop(A, H, name) {
  const w = (await A.call("POST", "/api/v2/pairing/windows")).json, key = edKey(), n = nonce(), ts = Date.now(), core = randomBytes(16).toString("hex");
  const sig = key.sign(["rea-pair.v1", H.hub_id, sha256(normalize(w.code)).toString("hex"), n, String(ts), key.pub].join("\n"));
  const q = await post("/api/v2/pairing/requests", { code: w.code, pubkey: key.pub, nonce: n, ts, name, kind: "desktop", os: "linux", arch: "x86_64", app_version: "0.15.0", connector_version: "0.15.0", key_store: "file", core: { id: core, name: "c", version: "0.1.22" }, sig });
  const a = await A.call("POST", `/api/v2/pairing/requests/${q.json?.request_id}/approve`, { fingerprint_confirmed: true });
  if (a.status !== 200) throw new Error(`pairing ${name}: ${q.status} ${JSON.stringify(q.json)} ${a.status} ${JSON.stringify(a.json)}`);
  return { name, key, core, id: a.json.device_id, machine: a.json.machine_id };
}
export async function link(H, d, key = d.key) {
  const sock = new WebSocket(base.replace("http", "ws") + "/api/v2/connector", { protocols: ["rea-connector.v1"] }), msgs = [], s = { sock, closed: null };
  sock.onmessage = (e) => msgs.push(JSON.parse(e.data)); sock.onclose = (e) => { s.closed = e.code; }; sock.onerror = () => {};
  s.msg = async (t) => { await until(() => msgs.some((m) => m.t === t) || s.closed !== null); return msgs.find((m) => m.t === t) ?? null; };
  s.send = (m) => sock.send(JSON.stringify(m)); s.close = async () => { sock.close(); await until(() => s.closed !== null); };
  const ch = await s.msg("auth.challenge"), dn = nonce(), ts = Date.now();
  s.send({ t: "auth.proof", device_id: d.id, device_nonce: dn, ts, sig: key.sign(["rea-connector.v1/proof", H.hub_id, ch.hub_nonce, d.id, dn, String(ts)].join("\n")) });
  s.ok = !!(await s.msg("welcome"));
  return s;
}
export const connects = async (H, d, key) => { const s = await link(H, d, key); const ok = s.ok; await s.close(); return ok; };
export const helloOf = (d) => { const h = JSON.parse(readFileSync(`${ROOT}/protocol/optermix-protocol/fixtures/connector/c2h-hello.json`)); h.core.id = d.core; return h; };

// ---- a phone: P-256 and signed requests
export async function pairPhone(A, H, name) {
  const { privateKey, publicKey } = generateKeyPairSync("ec", { namedCurve: "prime256v1" }), j = publicKey.export({ format: "jwk" });
  const pub = Buffer.concat([Buffer.from([4]), Buffer.from(j.x, "base64url"), Buffer.from(j.y, "base64url")]).toString("base64url");
  const sign = (m) => ecSign("sha256", Buffer.from(m), { key: privateKey, dsaEncoding: "ieee-p1363" }).toString("base64url");
  const w = (await A.call("POST", "/api/v2/pairing/windows")).json, n = nonce(), ts = Date.now();
  const q = await post("/api/v2/mobile/pairing/requests", { code: w.code, pubkey: pub, nonce: n, ts, name, form: "phone", os: "android", os_version: "16", model: "M", app_version: "0.15.0", key_store: "android-tee", sig: sign(["rea-mobile-pair.v1", H.hub_id, sha256(normalize(w.code)).toString("hex"), n, String(ts), pub].join("\n")) });
  const a = await A.call("POST", `/api/v2/pairing/requests/${q.json?.request_id}/approve`, { fingerprint_confirmed: true });
  if (a.status !== 200) throw new Error(`pairing ${name}: ${q.status} ${JSON.stringify(q.json)} ${a.status}`);
  return { name, pub, sign, id: a.json.device_id };
}
export const asks = async (H, p) => {
  const target = "/api/v2/machines", ts = Date.now(), n = nonce();
  const sig = p.sign(["rea-mobile-req.v1", H.hub_id, p.id, "GET", target, sha256("").toString("hex"), String(ts), n].join("\n"));
  return (await fetch(base + target, { headers: { authorization: `Rea-Mobile v=1,device=${p.id},ts=${ts},nonce=${n},sig=${sig}` } })).status;
};

let pass = 0, fail = 0;
export const record = (gate, name, ok, detail = "") => { ok ? pass++ : fail++; console.log(`${ok ? "PASS" : "FAIL"}  ${gate}: ${name}${ok || !detail ? "" : ` :: ${String(detail).slice(0, 400)}`}`); };
/** Prints the sum and ends the program. */
export const finish = (name) => { console.log(`${name}: ${pass} pass, ${fail} fail`); process.exit(fail ? 1 : 0); };
