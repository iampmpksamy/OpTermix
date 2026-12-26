// M13-S2 (#107): POSTGRESQL-SCHEMA.md section 14 item 3, over the wire. A Hub on PostgreSQL has its owner, a desktop and a phone; three
// other organizations with people, devices, machines, sessions, pairing and settings of their own lie in the same database. Then every
// route of the two routers is called, as the owner and as the owner's phone:
//   1. no answer holds a name or an id of the others;
//   2. an id of the others gets the same answer as an id that does not exist;
//   3. nothing of the others was changed.
// At the end item 2 of the same section: the Hub does not start with a database role that could pass the row security.
// The route list is read from the source, so a new route is tested without a change here. Started by scripts/m13/isolation-test.sh.
import { randomBytes } from "node:crypto";
import { readFileSync } from "node:fs";
import { NEW_HUB, PG_APP_FILE, base, browser, connects, data, finish, nonce, pairDesktop, pairPhone, record, sha256, sql, start, stop, until } from "./m13-kit.mjs";

const PW = "a passphrase for one organization";
const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
/** Every (method, path) of a `Router` in the source. */
function routesOf(file, prefix) {
  const list = [];
  for (const chunk of read(file).split('.route("').slice(1)) {
    const path = chunk.slice(0, chunk.indexOf('"')), rest = chunk.slice(path.length, chunk.indexOf("\n"));
    if (!path.startsWith("/")) continue;
    for (const m of rest.matchAll(/(?:^|[\s.:,])(get|post|put|patch|delete)\(/g)) list.push([m[1].toUpperCase(), prefix + path]);
  }
  return list;
}
const routes = [...routesOf("../src/api.rs", "/api/v1"), ...routesOf("../src/api_v2.rs", "/api/v2")];
const wire = (prefix) => prefix + "0" + Array.from(randomBytes(25), (b) => "0123456789abcdefghjkmnpqrstvwxyz"[b & 31]).join("");

/** Bodies that a route accepts, so that the call gets as far as looking for the id. */
const now = () => Date.now(), ROOT = "0123456789abcdef", CLIENT = wire("cl_");
const body = (m, p, id) => {
  const op = { op_id: wire("op_"), issued_at: now(), root: ROOT, path: "x" };
  if (m === "GET" || m === "DELETE") return undefined;
  if (p.endsWith("/devices/{id}")) return { name: "taken over", base_rev: 1 };
  if (p.endsWith("/machines/{id}")) return { display_name: "taken over", base_rev: 1 };
  if (p.endsWith("/review")) return { accept: true };
  if (p.endsWith("/rebind")) return { core_id: "0".repeat(32) };
  if (p.endsWith("/merge")) return { into: id, base_rev: 1 };
  if (p.endsWith("/approve")) return { fingerprint_confirmed: true };
  if (p.endsWith("/files/change")) return { ...op, op: "mkdir" };
  if (p.endsWith("/workspace/ops")) return { op_id: op.op_id, issued_at: op.issued_at, base_version: null, edits: [{ op: "space.rename", space_id: "sp0123456789abcdef", name: "taken over" }] };
  if (p.endsWith("/{id}/terminals")) return { op_id: op.op_id, issued_at: op.issued_at, client_id: CLIENT, kind: "shell", cols: 80, rows: 24, place: { none: {} } };
  if (p.endsWith("/lease")) return { action: "take", client_id: CLIENT, op_id: op.op_id, issued_at: op.issued_at };
  if (p.endsWith("/seen")) return { turn: 1 };
  if (p.endsWith("/pin")) return { pinned: true };
  if (p.endsWith("/files/upload")) return { ...op, step: "begin" };
  if (p.includes("/git/")) return { op_id: op.op_id, issued_at: op.issued_at, root: ROOT, paths: ["x"], message: "x", name: "x" };
  return {};
};
const query = (p, id) => (p.endsWith("/machines/{id}") ? "?confirm=forget" : p.endsWith("merge-preview") ? `?into=${id}` : /files|git/.test(p) ? `?root=${ROOT}&path=x` : "");

try {
  await start(NEW_HUB, { OPTERMIX_HUB_DATABASE_URL_FILE: PG_APP_FILE });
  const A = browser();
  await A.call("POST", "/api/v1/setup", { token: readFileSync(`${data}/setup-token`, "utf8").trim(), username: "owner", password: PW });
  await A.login(PW);
  const stepUp = () => A.call("POST", "/api/v2/auth/reauth", { password: PW });
  await stepUp();
  await A.call("PUT", "/api/v2/settings/ecosystem", { connectors_enabled: true, mobile_enabled: true });
  const H = (await A.call("GET", "/api/v2/hub")).json;
  const mine = await pairDesktop(A, H, "My desktop"), phone = await pairPhone(A, H, "My phone");

  // ======== the others, in the same database
  sql(read("../../scripts/m13/sql/10-fixtures.sql"));
  const O = "'0b000000-0000-7000-8000-00000000000b'", U = "'00000000-0000-7000-8000-0000000b0001'", M = "'0b000000-0000-7000-8000-000000000001'";
  sql(`INSERT INTO identity.devices (id, user_id, kind, form, capability_class, name, os, os_version, arch, app_version, connector_version, key_alg, public_key, public_key_fpr, key_store, scopes, created_at, approved_at, approved_by_session_hash, expires_at) VALUES
      ('0beefbee-0000-7000-8000-00000000be01', ${U}, 'desktop', NULL, 'full', 'xenodesk', 'linux', NULL, 'x86_64', '1', '1', 'ed25519', decode('${randomBytes(32).toString("hex")}', 'hex'), 'xenofprdesk', 'file', '{connector}', now(), now(), 's', now() + interval '90 days'),
      ('0beefbee-0000-7000-8000-00000000be02', ${U}, 'mobile', 'phone', 'handheld', 'xenophone', 'android', '16', NULL, '1', NULL, 'p256', decode('04${randomBytes(64).toString("hex")}', 'hex'), 'xenofprphone', 'android-tee', '{mobile}', now(), now(), 's', now() + interval '90 days');
    UPDATE infrastructure.machines SET owner_device_id = '0beefbee-0000-7000-8000-00000000be01', core_name = 'xenocore', hostname = 'xenohost', reviewed = false WHERE id = ${M};
    INSERT INTO infrastructure.ssh_connections (id, organization_id, machine_id, mode, hub_alias, host, username, host_key_fpr) VALUES (uuidv7(), ${O}, '0b000000-0000-7000-8000-000000000002', 'A', 'xenoalias', 'xenohost2', 'xenouser', 'xenohostkey');
    INSERT INTO infrastructure.machine_sightings (id, organization_id, seen_by, alias, host, status, last_seen_at) VALUES ('0beefbee-0000-7000-8000-00000000be03', ${O}, ${M}, 'xenosighting', 'xenohost3', 'new', now());
    INSERT INTO infrastructure.space_layout_cache (machine_id, organization_id, core_id, version, value, sha256, fetched_at) VALUES (${M}, ${O}, 'xenocoreid', 1, '{"spaces":[{"name":"xenospace"}]}', 'x', now());
    INSERT INTO identity.authentication_sessions (token_hash, user_id, csrf, created_at, last_seen_at, expires_at, user_agent, address) VALUES ('${sha256("xenosession").toString("hex")}', ${U}, 'xenocsrf', now(), now(), now() + interval '1 day', 'xenobrowser', '203.0.113.77');
    INSERT INTO identity.user_preferences (user_id, key, value, rev, updated_at, updated_by) VALUES (${U}, 'appearance', '"xenolight"', 7, now(), 'xenosetter');
    INSERT INTO identity.pairing_windows (id, opened_by_user_id, opened_by_session_hash, code_hash, created_at, expires_at) VALUES ('0beefbee-0000-7000-8000-00000000be04', ${U}, 'xenosession', 'xenocode', now(), now() + interval '9 minutes');
    INSERT INTO identity.pairing_requests (id, window_id, public_key, public_key_fpr, nonce, name, kind, os, arch, app_version, connector_version, key_store, core_id, core_name, core_version, created_at, expires_at, state) VALUES
      ('0beefbee-0000-7000-8000-00000000be05', '0beefbee-0000-7000-8000-00000000be04', decode('${randomBytes(32).toString("hex")}', 'hex'), 'xenofprrequest', 'xenononce', 'xenorequest', 'desktop', 'linux', 'x86_64', '1', '1', 'file', '${"9".repeat(32)}', 'xenocore2', '0.1.22', now(), now() + interval '9 minutes', 'pending')`);
  // The rows of the others: with their organization, their person, or their window.
  sql(`CREATE FUNCTION proto_others() RETURNS text LANGUAGE plpgsql AS $$ DECLARE r record; one text; sum text := ''; BEGIN
      FOR r IN SELECT c.oid::regclass AS t, array_agg(a.attname::text) AS cols FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace JOIN pg_attribute a ON a.attrelid = c.oid
        WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform') AND c.relkind IN ('r','p') AND NOT c.relispartition AND a.attname IN ('organization_id','user_id','opened_by_user_id','window_id') GROUP BY c.oid ORDER BY 1 LOOP
        EXECUTE format('SELECT md5(coalesce(string_agg(x::text, '','' ORDER BY x::text), '''')) || '' '' || count(*) FROM %s x WHERE %s', r.t, CASE
          WHEN 'organization_id' = ANY (r.cols) THEN 'organization_id IN (''0a000000-0000-7000-8000-00000000000a'',''0b000000-0000-7000-8000-00000000000b'',''0c000000-0000-7000-8000-00000000000c'')'
          WHEN 'user_id' = ANY (r.cols) THEN 'user_id::text LIKE ''00000000-0000-7000-8000-0000000%'''
          WHEN 'opened_by_user_id' = ANY (r.cols) THEN 'opened_by_user_id::text LIKE ''00000000-0000-7000-8000-0000000%'''
          ELSE 'window_id = ''0beefbee-0000-7000-8000-00000000be04''' END) INTO one;
        sum := sum || r.t || ' ' || one || E'\\n'; END LOOP; RETURN sum; END $$`);
  const others = () => sql("SELECT proto_others()");
  const before = others();
  const W = (uuid, p) => sql(`SELECT optermix.uuid_to_wire('${uuid}', '${p}', NULL)`);
  const theirs = { mc_: W("0b000000-0000-7000-8000-000000000001", "mc_"), dv_: W("0beefbee-0000-7000-8000-00000000be01", "dv_"), pr_: W("0beefbee-0000-7000-8000-00000000be05", "pr_"), core: sql("SELECT core_id FROM infrastructure.machines WHERE id = '0b000000-0000-7000-8000-000000000001'") };
  const phoneOfOthers = W("0beefbee-0000-7000-8000-00000000be02", "dv_");
  const secret = [
    /xeno/i, /zebracorn/, /quokkasecret/, /203\.0\.113\.77/, /\bm-[abc][1-6]\b/, /\b[abc]-(owner|operator|viewer|ex-member|suspended)\b/, /instance-admin/, /Org [ABC]\b/, /Client group/, /0[abc]000000-0000-7000/, /0beefbee-/,
    ...Object.values(theirs).map((x) => new RegExp(x)), new RegExp(phoneOfOthers),
    ...sql("SELECT optermix.uuid_to_wire(id, 'mc_', NULL) FROM infrastructure.machines WHERE display_name ~ '^m-[abc]'").split("\n").map((x) => new RegExp(x)),
  ];
  const leaks = (text, sent = []) => secret.filter((r) => r.test(sent.reduce((t, s) => t.replaceAll(s, "<sent>"), text))).map(String);
  record("setup", "three other organizations with a machine, desktop, phone, session, settings and an open pairing each have rows in the database",
    before.includes("infrastructure.machines") && sql("SELECT count(*) FROM infrastructure.machines") === "13" && leaks(sql("SELECT string_agg(d::text, ' ') FROM identity.devices d")).length > 0, before);
  record("setup", `the route list was read: ${routes.length} routes`, routes.length > 90 && routes.filter(([, p]) => p.includes("{id}")).length > 35, String(routes.length));

  // ======== the callers
  const text = async (r) => `${r.status} ${await r.text()}${["location", "content-disposition"].map((k) => r.headers.get(k) ?? "").join("")}`;
  const asOwner = async (m, path, b) => {
    const h = { origin: base, cookie: A.cookie, "x-csrf-token": A.csrf };
    if (b !== undefined) h["content-type"] = "application/json";
    return text(await fetch(base + path, { method: m, headers: h, body: b === undefined ? undefined : JSON.stringify(b), redirect: "manual", signal: AbortSignal.timeout(20000) }));
  };
  const asPhone = async (m, path, b) => {
    const t = b === undefined ? "" : JSON.stringify(b), ts = now(), n = nonce();
    const sig = phone.sign(["rea-mobile-req.v1", H.hub_id, phone.id, m, path, sha256(t).toString("hex"), String(ts), n].join("\n"));
    const h = { authorization: `Rea-Mobile v=1,device=${phone.id},ts=${ts},nonce=${n},sig=${sig}` };
    if (b !== undefined) h["content-type"] = "application/json";
    return text(await fetch(base + path, { method: m, headers: h, body: b === undefined ? undefined : t, signal: AbortSignal.timeout(20000) }));
  };

  // ======== 1. every route that needs no id
  const plain = routes.filter(([m, p]) => m === "GET" && !p.includes("{"));
  const bad = []; let answered = 0;
  for (const [who, ask] of [["owner", asOwner], ["phone", asPhone]]) for (const [m, p] of plain) {
    if (who === "phone" && p.startsWith("/api/v1")) continue;   // never takes a phone's signature
    const a = await ask(m, p); if (a.startsWith("200")) answered++;
    const l = leaks(a); if (l.length) bad.push(`${who} ${p}: ${l}`);
  }
  record("1", `${plain.length} lists and pages, as the owner and as the phone: ${answered} answers, nothing of the others`, !bad.length && answered >= 23, bad.join("; ") || String(answered));
  const own = await asOwner("GET", "/api/v2/machines"), ownDevices = await asOwner("GET", "/api/v2/devices");
  record("1", "the owner's own machine, desktop and phone are there", own.includes(mine.machine) && ownDevices.includes(mine.id) && ownDevices.includes(phone.id), own);
  // The same through the parameters of a list.
  const asked = await asOwner("GET", `/api/v2/terminals?machine=${theirs.mc_}`);
  record("1", "asking a list for a machine of the others gives nothing", !leaks(asked, [theirs.mc_]).length && asked.trim().endsWith("[]"), asked);
  // The live connection: its snapshot of every topic.
  const events = await new Promise((done) => {
    const s = new WebSocket(base.replace("http", "ws") + "/api/v2/events", { protocols: ["rea-sync.v1"], headers: { origin: base, cookie: A.cookie } }); let got = "";
    s.onopen = () => s.send(JSON.stringify({ type: "subscribe", since: null, topics: ["machines", "devices", "workspaces", "terminals", "leases", "inbox", "prefs", "pairing", "sync"] }));
    s.onmessage = (e) => { got += e.data; if (JSON.parse(e.data).type === "snapshot") setTimeout(() => { s.close(); done(got); }, 500); };
    s.onerror = () => done(got); setTimeout(() => done(got), 10000).unref();
  });
  record("1", "the live connection's snapshot of all topics has the owner's machine and nothing of the others", events.includes(mine.machine) && !leaks(events).length, leaks(events).join() || events);

  // ======== 2. every route that takes an id
  const kinds = (p) => (p.includes("/devices/") ? "dv_" : p.includes("/pairing/") ? "pr_" : p.includes("/machines/{id}") ? "mc_" : p.includes("/terminals/{id}") || p.includes("/attach/{id}") ? "core" : null);
  const differ = [], leak2 = []; let tried = 0, looked = 0;
  for (const [m, p] of routes.filter(([, p]) => p.includes("{") && p.startsWith("/api/v2"))) {
    const kind = kinds(p);
    if (!kind) { if (!p.startsWith("/api/v2/inbox/{id}")) differ.push(`${m} ${p}: no id for it in this test`); continue; }
    for (const [who, ask] of [["owner", asOwner], ["phone", asPhone]]) {
      if (who === "owner") await stepUp();
      const say = async (id) => ask(m, p.replace("{id}", id).replace("{*address}", "t1").replace("{address}", "t1") + query(p, id), body(m, p, id));
      const a = theirs[kind], none = kind === "core" ? randomBytes(16).toString("hex") : wire(kind), [x, y] = [await say(a), await say(none)];
      tried++; if (/"code":"(not_found|unknown_[a-z]+|[a-z_]*not_found)"/.test(x) || x.startsWith("404")) looked++;
      const norm = (t, id) => t.replaceAll(id, "<id>");
      if (norm(x, a) !== norm(y, none)) differ.push(`${who} ${m} ${p}: ${norm(x, a).slice(0, 200)} <> ${norm(y, none).slice(0, 200)}`);
      const l = leaks(x, [a]); if (l.length) leak2.push(`${who} ${m} ${p}: ${l}`);
      if (process.env.VERBOSE) console.log(`      ${who} ${m} ${p}: ${x.slice(0, 160)}`);
      if (x.startsWith("2")) differ.push(`${who} ${m} ${p} accepted it: ${x.slice(0, 200)}`);
    }
  }
  record("2", `an id of the others gets the answer of an id that does not exist: ${tried} calls`, !differ.length && tried >= 70, differ.join("\n    "));
  record("2", `most of them got as far as looking for it (${looked})`, looked >= 30, String(looked));
  record("2", "no such answer holds anything of the others", !leak2.length, leak2.join("; "));
  // The terminal socket needs an upgrade: both cores are refused in the same way.
  const attach = (core) => new Promise((done) => {
    const s = new WebSocket(`${base.replace("http", "ws")}/api/v2/attach/${core}/t1?cols=80&rows=24&client_id=${CLIENT}`, { protocols: ["rea-terminal.v2"], headers: { origin: base, cookie: A.cookie } }); let got = "";
    s.onmessage = (e) => { got += typeof e.data === "string" ? e.data : "<bytes>"; }; s.onclose = (e) => done(`${got} ${e.code} ${e.reason}`); s.onerror = () => {}; setTimeout(() => done(got + " open"), 5000).unref();
  });
  const [ta, tn] = [await attach(theirs.core), await attach("f".repeat(32))];
  record("2", "a terminal of the others is refused like one that does not exist", ta === tn && !ta.endsWith("open"), `${ta} <> ${tn}`);
  // v1 names things by alias, session and address.
  const v1 = [["DELETE", `/api/v1/sessions/${sha256("xenosession").toString("hex")}`], ["DELETE", `/api/v1/sessions/${sha256("xenosession").toString("hex").slice(0, 16)}`], ["DELETE", "/api/v1/machines/xenoalias"], ["POST", "/api/v1/machines/xenoalias/connect"]];
  const v1bad = []; for (const [m, p] of v1) { const a = await asOwner(m, p, m === "POST" ? {} : undefined); if (leaks(a, ["xenoalias"]).length || a.includes("xenohost")) v1bad.push(`${m} ${p}: ${a}`); }
  record("2", "the older routes neither end the session of the others nor know their SSH machine", !v1bad.length, v1bad.join("; "));
  // Merging the owner's own machine into one of theirs, and the other way round.
  await stepUp();
  const merges = [await asOwner("POST", `/api/v2/machines/${mine.machine}/merge`, { into: theirs.mc_ }), await asOwner("POST", `/api/v2/machines/${theirs.mc_}/merge`, { into: mine.machine }), await asOwner("GET", `/api/v2/machines/${mine.machine}/merge-preview?into=${theirs.mc_}`)];
  record("2", "the owner's machine cannot be merged with one of the others", merges.every((a) => a.startsWith("4") && !leaks(a, [theirs.mc_]).length), merges.join("\n    "));

  // ======== 3. nothing of the others changed
  const after = others(), changed = after.split("\n").filter((l, i) => l !== before.split("\n")[i]);
  record("3", "after all of it every row of the others is as it was", after === before, changed.join("; "));
  record("3", "and the owner's desktop still connects", await connects(H, mine));
  record("3", "the audit chains are whole", sql("SET SESSION AUTHORIZATION optermix_worker; SELECT count(*) FROM optermix.verify_audit() WHERE problem IS NOT NULL AND chain_id::text !~ '^0[abc]000000'") === "0");

  // ======== section 14 item 2: a role that could pass the row security
  await stop();
  const refuses = async (name, spoil, mend) => {
    sql(spoil); let said = "it started";
    try { await start(NEW_HUB, { OPTERMIX_HUB_DATABASE_URL_FILE: PG_APP_FILE }); await stop(); } catch (e) { said = String(e.message); }
    sql(mend);
    record("role", `the Hub does not start when its role ${name}`, said.includes("the Hub did not start") && /optermix_app/.test(said), said);
  };
  await refuses("may bypass row security", "ALTER ROLE optermix_app BYPASSRLS", "ALTER ROLE optermix_app NOBYPASSRLS");
  await refuses("owns a table", "ALTER TABLE infrastructure.machine_groups OWNER TO optermix_app", "ALTER TABLE infrastructure.machine_groups OWNER TO optermix_owner");
  await refuses("is a member of the owner's role", "GRANT optermix_owner TO optermix_app", "REVOKE optermix_owner FROM optermix_app");
  await start(NEW_HUB, { OPTERMIX_HUB_DATABASE_URL_FILE: PG_APP_FILE });
  record("role", "and starts again as the same Hub once the role is as it was", (await A.call("GET", "/api/v2/hub")).json?.hub_id === H.hub_id);
} catch (e) {
  record("run", "the test ran to its end", false, e.stack);
} finally {
  await stop().catch(() => {});
}
finish("m13-isolation");
