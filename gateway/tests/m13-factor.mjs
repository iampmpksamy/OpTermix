// M13-S8 (#113): the second factor of a real Hub over the wire: turning it on, signing in, step-up in a browser and on a phone, changing
// the password, recovery codes, the recovery file, and what the database holds. Codes are made here from RFC 6238, not by the Hub's
// code. Started by scripts/m13/factor-test.sh.
import { execFileSync } from "node:child_process";
import { createHmac } from "node:crypto";
import { existsSync, readFileSync, statSync } from "node:fs";
import { NEW_HUB, PG_APP_FILE, PG_CONTAINER, WORK, base, browser, data, finish, nonce, pairPhone, record, sha256, sleep, sql, start, stop, tool } from "./m13-kit.mjs";

const PW = "a passphrase and a phone", PW2 = "another passphrase and a phone";
const unbase32 = (s) => { let bits = ""; for (const c of s) bits += "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".indexOf(c).toString(2).padStart(5, "0"); return Buffer.from(bits.match(/.{8}/g).map((b) => parseInt(b, 2))); };
const totp = (secret, step) => { const n = Buffer.alloc(8); n.writeBigUInt64BE(BigInt(step)); const m = createHmac("sha1", unbase32(secret)).update(n).digest(), o = m[19] & 15; return String((m.readUInt32BE(o) & 0x7fffffff) % 1e6).padStart(6, "0"); };
let used = 0;
/** A code nobody has used: waits for the next step when it must. */
async function fresh(secret) {
  while (Math.floor(Date.now() / 30000) + 1 <= used) await sleep(500);
  used = Math.max(used + 1, Math.floor(Date.now() / 30000));
  return totp(secret, used);
}
const signIn = async (c, password, code) => {
  const r = await c.call("POST", "/api/v1/auth/login", { username: "owner", password, ...(code === undefined ? {} : { code }) });
  if (r.status === 200) { c.cookie = (r.headers.get("set-cookie") || "").split(";")[0]; c.csrf = r.json.csrf; }
  return `${r.status} ${r.json?.error?.code ?? ""}`.trim();
};
const step = async (c, password, code) => { const r = await c.call("POST", "/api/v2/auth/reauth", { password, ...(code === undefined ? {} : { code }) }); return `${r.status} ${r.json?.error?.code ?? ""}`.trim(); };
const phoneStep = async (H, p, body) => {
  const target = "/api/v2/mobile/reauth", text = JSON.stringify(body), ts = Date.now(), n = nonce();
  const sig = p.sign(["rea-mobile-req.v1", H.hub_id, p.id, "POST", target, sha256(text).toString("hex"), String(ts), n].join("\n"));
  const r = await fetch(base + target, { method: "POST", body: text, headers: { "content-type": "application/json", authorization: `Rea-Mobile v=1,device=${p.id},ts=${ts},nonce=${n},sig=${sig}` } });
  return `${r.status} ${(await r.json().catch(() => null))?.error?.code ?? ""}`.trim();
};
const restart = async (extra) => { await stop(); await start(NEW_HUB, extra); };   // also ends the ten-minute limit on wrong attempts

try {
  // On SQLite there is none, and it says so
  await start(NEW_HUB);
  const S = browser();
  await S.call("POST", "/api/v1/setup", { token: readFileSync(`${data}/setup-token`, "utf8").trim(), username: "owner", password: PW });
  await signIn(S, PW); await step(S, PW);
  const none = await S.call("POST", "/api/v2/auth/mfa/totp");
  record("SQLite", "a Hub on SQLite has no second factor and says why", none.status === 409 && none.json.error.code === "needs_postgres" && (await S.call("GET", "/api/v2/auth/mfa")).json.available === false, JSON.stringify(none.json));
  await stop();
  const copy = `${WORK}/copy.db`, key = `${copy}.hub.key`;
  for (const a of [["backup", copy], ["to-postgres", copy, key], ["close-sqlite"]]) { const r = tool(...a); if (!r.ok) throw new Error(r.text); }
  const onPg = { OPTERMIX_HUB_DATABASE_URL_FILE: PG_APP_FILE };
  await start(NEW_HUB, onPg);

  // ---- turning it on
  const A = browser(), B = browser();
  await signIn(A, PW); await signIn(B, PW);
  const early = await A.call("POST", "/api/v2/auth/mfa/totp");
  await step(A, PW);
  await A.call("PUT", "/api/v2/settings/ecosystem", { connectors_enabled: true, mobile_enabled: true });
  const H = (await A.call("GET", "/api/v2/hub")).json, P = await pairPhone(A, H, "Phone");
  const offer = (await A.call("POST", "/api/v2/auth/mfa/totp")).json, secret = offer.secret;
  record("enrol", "it needs a step-up, then shows a 160-bit secret and its address for a QR code", early.status === 403 && early.json.error.code === "reauth_required" && /^[A-Z2-7]{32}$/.test(secret) && offer.otpauth_uri.includes(`secret=${secret}`) && offer.otpauth_uri.startsWith("otpauth://totp/OpTermix"), JSON.stringify(early.json));
  record("enrol", "before the first code nothing changed: the password alone still signs in", (await signIn(browser(), PW)) === "200" && (await A.call("GET", "/api/v2/auth/mfa")).json.totp === false);
  const wrong = await A.call("POST", "/api/v2/auth/mfa/totp/confirm", { enrolment_id: offer.enrolment_id, code: "000000" === totp(secret, Math.floor(Date.now() / 30000)) ? "000001" : "000000" });
  const on = await A.call("POST", "/api/v2/auth/mfa/totp/confirm", { enrolment_id: offer.enrolment_id, code: await fresh(secret) });
  const codes = on.json?.codes ?? [];
  record("enrol", "a wrong first code does not turn it on, the right one does and shows ten different recovery codes", wrong.status === 422 && on.status === 200 && new Set(codes).size === 10 && codes.every((c) => /^[0-9A-HJKMNP-TV-Z]{4}(-[0-9A-HJKMNP-TV-Z]{4}){3}$/.test(c)), JSON.stringify([wrong.json, on.status]));
  record("enrol", "every other browser is signed out, this one is not", !(await B.in()) && (await A.in()));

  // ---- signing in
  const noCode = await signIn(browser(), PW), wrongPw = await signIn(browser(), "not the password"), wrongBoth = await signIn(browser(), "not the password", await fresh(secret));
  record("sign-in", "the password alone is not enough, and a wrong password never learns that a code is wanted", noCode === "401 second_factor_required" && wrongPw === "401 bad_credentials" && wrongBoth === "401 bad_credentials", [noCode, wrongPw, wrongBoth].join(", "));
  const c1 = totp(secret, used), good = await signIn(B, PW, `${c1.slice(0, 3)} ${c1.slice(3)}`), again = await signIn(browser(), PW, c1), old = await signIn(browser(), PW, totp(secret, used - 3));
  record("sign-in", "password and code sign in; the same code a second time and an old code do not", good === "200" && again === "401 bad_credentials" && old === "401 bad_credentials", [good, again, old].join(", "));
  await restart(onPg);
  const r1 = await signIn(browser(), PW, codes[0].toLowerCase()), r2 = await signIn(browser(), PW, codes[0]);
  record("sign-in", "a recovery code signs in once; the count goes down", r1 === "200" && r2 === "401 bad_credentials" && (await A.call("GET", "/api/v2/auth/mfa")).json.recovery_codes_left === 9, [r1, r2].join(", "));

  // ---- step-up, on both kinds of client, and the password
  const s1 = await step(B, PW), s2 = await step(B, PW, await fresh(secret));
  record("step-up", "a browser needs the code too", s1 === "401 second_factor_required" && s2 === "200", [s1, s2].join(", "));
  const p1 = await phoneStep(H, P, { password: PW }), p2 = await phoneStep(H, P, { password: PW, code: await fresh(secret) });
  record("step-up", "so does a phone", p1 === "401 second_factor_required" && p2 === "200", [p1, p2].join(", "));
  const w1 = await A.call("POST", "/api/v1/auth/password", { current: PW, new: PW2 }), w2 = await A.call("POST", "/api/v1/auth/password", { current: PW, new: PW2, code: codes[1] });
  record("password", "changing the password needs it as well", w1.status === 403 && w1.json.error.code === "second_factor_required" && w2.status === 200, `${w1.status} ${w2.status}`);
  await restart(onPg);
  await step(A, PW2, await fresh(secret));
  const renewed = (await A.call("POST", "/api/v2/auth/recovery-codes")).json?.codes ?? [];
  record("recovery", "new recovery codes end the earlier ones", renewed.length === 10 && (await signIn(browser(), PW2, codes[2])) === "401 bad_credentials" && (await signIn(browser(), PW2, renewed[0])) === "200");
  let limited = ""; for (let i = 0; i < 6; i++) limited = await signIn(browser(), PW2, "123456");
  record("limits", "wrong codes count like wrong passwords", limited === "429 rate_limited", limited);
  await restart(onPg);

  // ---- what is stored
  const dump = execFileSync("docker", ["exec", PG_CONTAINER, "pg_dump", "-U", "postgres", "-d", "optermix", "--data-only"], { encoding: "utf8", maxBuffer: 256 << 20 }), log = readFileSync(`${WORK}/hub.log`, "utf8");
  const forms = [secret, unbase32(secret).toString("hex"), unbase32(secret).toString("base64url"), ...codes, ...codes.map((c) => c.replaceAll("-", "")), ...renewed];
  record("TM-26", "neither the secret nor a recovery code is in the database or the log; the sealed secret is", forms.every((f) => !dump.includes(f) && !log.includes(f)) && sql("SELECT octet_length(secret) FROM identity.second_factors") === "48");
  const back = tool("to-sqlite", copy, key, `${WORK}/back.db`);
  await stop();
  const back2 = tool("to-sqlite", copy, key, `${WORK}/back.db`);
  record("way back", "while it is on there is no way back to SQLite, where the password alone would do", !back.ok && !back2.ok && back2.text.includes("E_ROLLBACK_BLOCKED: a second factor is on") && !existsSync(`${WORK}/back.db`), back2.text);
  await start(NEW_HUB, onPg);

  // ---- phone and codes lost
  const made = tool("recovery-file"), file = `${data}/recovery-token`, mode = statSync(file).mode & 0o777, content = readFileSync(file, "utf8").trim();
  const f0 = await signIn(browser(), "not the password", content), still = existsSync(file), f1 = await signIn(B, PW2, content), f2 = await signIn(browser(), PW2);
  record("recovery", "the file from the data folder (0600, not printed) needs the password, works once and turns the second factor off", made.ok && !made.text.includes(content) && mode === 0o600 && !existsSync(file) && f0 === "401 bad_credentials" && still && f1 === "200" && f2 === "200", [f0, still, f1, f2].join(", "));
  await step(B, PW2);
  const o2 = (await B.call("POST", "/api/v2/auth/mfa/totp")).json; used = 0;
  const on2 = await B.call("POST", "/api/v2/auth/mfa/totp/confirm", { enrolment_id: o2.enrolment_id, code: await fresh(o2.secret) });
  const r = await B.call("DELETE", "/api/v2/auth/mfa/totp");
  record("remove", "it can be turned on with another secret and removed", o2.secret !== secret && on2.status === 200 && r.status === 200 && (await signIn(browser(), PW2)) === "200", `${on2.status} ${r.status}`);
  const events = sql("SELECT string_agg(event_type, ' ' ORDER BY chain_seq) FROM activity.security_audit_events WHERE event_type ~ '^auth[.](factor|recovery)'"), journal = sql("SELECT string_agg(kind, ' ' ORDER BY seq) FROM platform.security_journal WHERE kind LIKE 'second%'");
  record("audit", "every step is in the audit, and the changes in the security journal", events === "auth.factor.added auth.recovery_code.used auth.recovery_code.used auth.recovery_code.renewed auth.recovery_code.used auth.factor.reset auth.factor.added auth.factor.removed" && journal === "second_factor_added second_factor_removed second_factor_added second_factor_removed", `${events} | ${journal}`);
  await stop();
  record("way back", "once it is off there is a way back again", tool("to-sqlite", copy, key, `${WORK}/back.db`).ok);
} catch (e) {
  record("run", "the test ran to its end", false, e.stack);
} finally {
  await stop().catch(() => {});
}
finish("m13-factor");
