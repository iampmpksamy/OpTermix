// M13-S5 (#110), gate RG-6: every way to change a credential through the Hub writes its entry into the security journal, in the
// transaction of the change. A new Hub on an empty PostgreSQL database. Started by scripts/m13/journal-test.sh.
import { readFileSync } from "node:fs";
import { NEW_HUB, PG_APP_FILE, asks, base, browser, data, edKey, finish, helloOf, link, nonce, pairDesktop, pairPhone, post, record, sha256, sleep, sql, start, stop } from "./m13-kit.mjs";

const PW = "a passphrase for the journal", PW2 = "another passphrase for it";
let seq = 0;
/** Runs `change` and compares what the journal says since the last call. Every entry of one kind list must share a transaction. */
async function writes(route, kinds, change) {
  const got = await change();
  await sleep(150);
  const rows = JSON.parse(sql(`SELECT coalesce(json_agg(json_build_object('seq', seq, 'kind', kind, 'tx', txid::text) ORDER BY seq), '[]') FROM platform.security_journal WHERE seq > ${seq}`));
  if (rows.length) seq = rows.at(-1).seq;
  const have = rows.map((r) => r.kind).sort();
  const oneTx = new Set(rows.map((r) => r.tx)).size <= 1;
  record("RG-6", `${route} writes ${kinds.join(", ") || "nothing"}`, JSON.stringify(have) === JSON.stringify([...kinds].sort()) && oneTx, `${have} in ${new Set(rows.map((r) => r.tx)).size} transaction(s)`);
  return got;
}
const signedPost = (H, p, target, body) => {
  const text = JSON.stringify(body), ts = Date.now(), n = nonce();
  const sig = p.sign(["rea-mobile-req.v1", H.hub_id, p.id, "POST", target, sha256(text).toString("hex"), String(ts), n].join("\n"));
  return fetch(base + target, { method: "POST", body: text, headers: { "content-type": "application/json", authorization: `Rea-Mobile v=1,device=${p.id},ts=${ts},nonce=${n},sig=${sig}` } });
};

try {
  await start(NEW_HUB, { OPTERMIX_HUB_DATABASE_URL_FILE: PG_APP_FILE });
  seq = Number(sql("SELECT coalesce(max(seq), 0) FROM platform.security_journal"));
  const A = browser(), B = browser();
  await writes("POST /auth/setup", ["password_changed"], () => A.call("POST", "/api/v1/setup", { token: readFileSync(`${data}/setup-token`, "utf8").trim(), username: "owner", password: PW }));
  await writes("POST /auth/login", ["session_added"], () => A.login(PW));
  await writes("POST /auth/login with a wrong password", [], () => B.login("wrong"));
  await writes("POST /auth/reauth", ["session_changed"], () => A.call("POST", "/api/v2/auth/reauth", { password: PW }));
  await writes("a second sign-in", ["session_added"], () => B.login(PW));
  await writes("POST /auth/logout", ["session_revoked"], () => B.call("POST", "/api/v1/auth/logout"));
  await B.login(PW); seq = Number(sql("SELECT max(seq) FROM platform.security_journal"));
  const b = (await B.call("GET", "/api/v1/sessions")).json.sessions.find((s) => s.current).id;
  await writes("DELETE /sessions/{id}", ["session_revoked"], () => A.call("DELETE", `/api/v1/sessions/${b}`));
  await writes("PUT /settings/ecosystem", [], () => A.call("PUT", "/api/v2/settings/ecosystem", { connectors_enabled: true, mobile_enabled: true }));
  const H = (await A.call("GET", "/api/v2/hub")).json;
  const d = await writes("approving a desktop", ["device_added", "grant_issued"], () => pairDesktop(A, H, "One"));
  const e = await writes("approving another", ["device_added", "grant_issued"], () => pairDesktop(A, H, "Two"));
  const p = await writes("approving a phone", ["device_added"], () => pairPhone(A, H, "Phone"));
  const q = await writes("approving another phone", ["device_added"], () => pairPhone(A, H, "Phone two"));
  await writes("a signed request of a phone", [], () => asks(H, p));
  await writes("POST /mobile/reauth", ["device_changed"], () => signedPost(H, p, "/api/v2/mobile/reauth", { password: PW }));
  const list = async () => { const r = (await A.call("GET", "/api/v2/devices")).json; return Array.isArray(r) ? r : r.devices; };
  const rev = async (id) => (await list()).find((x) => x.device_id === id).rev;
  let r0 = await rev(d.id);
  await writes("PATCH /devices/{id}, a desktop", ["device_changed"], () => A.call("PATCH", `/api/v2/devices/${d.id}`, { name: "One, renamed", base_rev: r0 }));
  r0 = await rev(p.id);
  await writes("PATCH /devices/{id}, a phone", ["device_changed"], () => A.call("PATCH", `/api/v2/devices/${p.id}`, { name: "Phone, renamed", base_rev: r0 }));
  let L = await link(H, d); L.send(helloOf(d)); await L.msg("hello.ack"); await sleep(300);
  seq = Number(sql("SELECT max(seq) FROM platform.security_journal"));   // what a connection itself reports about the device
  const next = edKey(), ts = Date.now(), m = ["rea-rotate.v1", H.hub_id, d.id, next.pub, String(ts)].join("\n");
  await writes("device.rotate on a link", ["device_key_rotated"], async () => { L.send({ t: "device.rotate", new_pubkey: next.pub, ts, sig_old: d.key.sign(m), sig_new: next.sign(m) }); return L.msg("rotate.ack"); });
  await L.close(); L = await link(H, d, next); L.send(helloOf(d)); await L.msg("hello.ack"); await sleep(300);
  seq = Number(sql("SELECT max(seq) FROM platform.security_journal"));
  await writes("rotate.done on a link", ["device_key_rotated"], async () => { L.send({ t: "rotate.done" }); await sleep(300); });
  await L.close();
  await writes("DELETE /machines/{id}", ["grant_revoked"], () => A.call("DELETE", `/api/v2/machines/${e.machine}?confirm=forget`));
  await writes("POST /devices/{id}/revoke, a desktop", ["device_revoked"], () => A.call("POST", `/api/v2/devices/${d.id}/revoke`, {}));
  await writes("POST /devices/{id}/revoke, a phone", ["device_revoked"], () => A.call("POST", `/api/v2/devices/${p.id}/revoke`, {}));
  const t1 = Date.now();
  await writes("POST /device/self/revoke", ["device_revoked"], () => post("/api/v2/device/self/revoke", { device_id: e.id, ts: t1, sig: e.key.sign(["rea-self-revoke.v1", H.hub_id, e.id, String(t1)].join("\n")) }));
  await writes("POST /mobile/self/revoke", ["device_revoked"], () => post("/api/v2/mobile/self/revoke", { device_id: q.id, ts: t1, sig: q.sign(["rea-mobile-self-revoke.v1", H.hub_id, q.id, String(t1)].join("\n")) }));
  await B.login(PW); seq = Number(sql("SELECT max(seq) FROM platform.security_journal"));
  await writes("POST /auth/password, with another browser signed in", ["password_changed", "session_revoked"], () => A.call("POST", "/api/v1/auth/password", { current: PW, new: PW2 }));
} catch (e) {
  record("run", "the test ran to its end", false, e.stack);
} finally {
  await stop().catch(() => {});
}
finish("m13-journal");
