// M14, end to end over the wire on a real Hub with PostgreSQL:
//   E2E-03 (#212) a machine edited on the web reaches every authorized client with its new `rev`, and nobody else;
//   E2E-19 (#228) a revoked device loses every open connection within 5 s, and the others lose none.
// The clients are two browser sessions, a desktop with its connector's protocol and a phone with signed requests. A Hub has one person until
// M17: "nobody else" is that person while their role and grants do not let them see the machine. Started by scripts/m13/isolation-test.sh m14-e2e.
import { readFileSync } from "node:fs";
import { wire } from "./m13-routes.mjs";
import { NEW_HUB, PG_APP_FILE, asks, base, browser, connects, data, finish, helloOf, link, nonce, pairDesktop, pairPhone, record, sha256, sleep, sql, start, stop, until } from "./m13-kit.mjs";

const PW = "a passphrase for the end to end";
/** A live connection with everything it was told. */
const live = (headers) => {
  const s = new WebSocket(base.replace("http", "ws") + "/api/v2/events", { protocols: ["rea-sync.v1"], headers }), c = { s, msgs: [], closed: null, at: 0, opened: false, failed: false };
  s.onopen = () => { c.opened = true; s.send(JSON.stringify({ type: "subscribe", since: null, topics: ["machines"] })); };
  s.onmessage = (e) => c.msgs.push(JSON.parse(e.data)); s.onclose = (e) => { c.closed = e.code; c.at = Date.now(); }; s.onerror = () => { c.failed = true; };
  c.ready = () => until(() => c.msgs.some((m) => m.type === "snapshot") || c.closed !== null, 8000);
  c.events = () => c.msgs.filter((m) => m.type === "event" && m.topic === "machines");
  c.rev = (id) => c.events().filter((m) => m.key === id).at(-1)?.rev ?? null;
  return c;
};
const signed = (H, p) => { const ts = Date.now(), n = nonce(); return { authorization: `Rea-Mobile v=1,device=${p.id},ts=${ts},nonce=${n},sig=${p.sign(["rea-mobile-req.v1", H.hub_id, p.id, "GET", "/api/v2/events", sha256("").toString("hex"), String(ts), n].join("\n"))}` }; };
try {
  await start(NEW_HUB, { OPTERMIX_HUB_DATABASE_URL_FILE: PG_APP_FILE });
  const A = browser();
  await A.call("POST", "/api/v1/setup", { token: readFileSync(`${data}/setup-token`, "utf8").trim(), username: "owner", password: PW });
  await A.login(PW); await A.call("POST", "/api/v2/auth/reauth", { password: PW });
  await A.call("PUT", "/api/v2/settings/ecosystem", { connectors_enabled: true, mobile_enabled: true });
  const H = (await A.call("GET", "/api/v2/hub")).json, web = (b) => ({ origin: base, cookie: b.cookie });
  const [desk, server] = [await pairDesktop(A, H, "Desk"), await pairDesktop(A, H, "Server")], phone = await pairPhone(A, H, "Phone"), tablet = await pairPhone(A, H, "Tablet");
  await A.call("POST", `/api/v2/machines/${desk.machine}/review`, { accept: true });
  const B = browser(); await B.login(PW);

  // ======== E2E-03
  let D = await link(H, desk); const heard = []; D.sock.addEventListener("message", (e) => heard.push(JSON.parse(e.data))); D.send(helloOf(desk));
  const all = { "the same browser": live(web(A)), "another browser": live(web(B)), "a phone": live(signed(H, phone)) };
  for (const c of Object.values(all)) await c.ready();
  const get = async () => (await A.call("GET", "/api/v2/machines")).json.find((m) => m.machine_id === server.machine);
  const first = await get(), G = "/api/v2/machine-groups";
  // The desktop gets its list when it links and once more for the pairings before; only when that is over can a new list come from an edit.
  const lists = () => heard.filter((m) => m.t === "registry").length;
  for (let n = -1; n !== lists();) { n = lists(); await new Promise((r) => setTimeout(r, 2500)); }
  let group = null, late = 0;
  const edits = [
    ["name", () => A.call("PATCH", `/api/v2/machines/${server.machine}`, { display_name: "Server room", base_rev: first.rev })],
    ["tags", () => A.call("PUT", `/api/v2/machines/${server.machine}/tags`, { tags: ["prod"], was: [] })],
    ["a new group", async () => { const r = await A.call("POST", G, { name: "Racks", machines: [server.machine] }); group = r.json.group_id; return r; }],
    ["the group's name", () => A.call("PATCH", `${G}/${group}`, { name: "Rack 1", base_rev: 1 })],
    ["out of the group", () => A.call("PATCH", `${G}/${group}`, { machines: [], base_rev: 2 })],
  ];
  let rev = first.rev; const bad = [];
  for (const [what, edit] of edits) {
    const r = await edit(), t0 = Date.now(), now = (await get()).rev;
    if (r.status >= 300 || now <= rev) bad.push(`${what}: ${r.status}, rev ${rev} -> ${now}`);
    for (const [who, c] of Object.entries(all)) if (!(await until(() => c.rev(server.machine) === now, 2000))) bad.push(`${what}: ${who} has ${c.rev(server.machine)}, not ${now}`);
    late = Math.max(late, Date.now() - t0); rev = now;
  }
  record("E2E-03", `name, tags and group: every edit has a new rev, and each client has it (the slowest after ${late} ms)`, !bad.length, bad.join("; "));
  record("E2E-03", "the desktop has the new name in its list", await until(() => heard.some((m) => JSON.stringify(m).includes("Server room")), 3000), JSON.stringify(heard.map((m) => m.t)));
  const two = await Promise.all(["Quarry left", "Quarry right"].map((n, i) => [A, B][i].call("PATCH", `/api/v2/machines/${server.machine}`, { display_name: n, base_rev: rev })));
  const won = two.findIndex((r) => r.status === 200), lost = two[1 - won], end = await get();
  record("E2E-03", "two edits from the same rev: one is taken, the other gets 409 with the record as it is", two.filter((r) => r.status === 200).length === 1 && lost.status === 409 && lost.json.error.code === "rev_mismatch" && lost.json.current?.rev === end.rev && end.display_name === ["Quarry left", "Quarry right"][won], JSON.stringify(two.map((r) => [r.status, r.json])));
  const stale = await B.call("PATCH", `/api/v2/machines/${server.machine}`, { display_name: "from before", base_rev: rev });
  record("E2E-03", "and so does an edit that was made before a tag was set", stale.status === 409);
  // The person may now see the desktop only. Nobody can edit then, so the server itself makes the news: it comes online.
  sql(`UPDATE infrastructure.machine_grants SET revoked_at = now() WHERE machine_id = optermix.wire_to_uuid('${server.machine}', 'mc_'); UPDATE identity.memberships SET role_code = 'operator'`);
  const N = live(web(B)); await N.ready();
  const S = await link(H, server); S.send(helloOf(server));
  await until(() => sql(`SELECT state FROM infrastructure.machines WHERE id = optermix.wire_to_uuid('${server.machine}', 'mc_')`) !== "offline", 4000);
  const news = sql(`SELECT state FROM infrastructure.machines WHERE id = optermix.wire_to_uuid('${server.machine}', 'mc_')`);
  await sleep(500); await D.close();
  await until(() => N.events().some((m) => m.key === desk.machine), 5000);
  const seqs = N.events().map((m) => m.seq), from = N.msgs.find((m) => m.type === "snapshot").seq, text = JSON.stringify(N.msgs), told = [server.machine, server.core, "Quarry", "Rack 1"].filter((x) => text.includes(x)); // its device is their own, and in their list of devices
  record("E2E-03", "who may not see the machine hears nothing of it: no event, no name, and no gap in the numbers", news !== "offline" && seqs.length >= 1 && seqs.every((q, i) => q === from + i + 1) && !told.length, `told: ${told}; ${news} ${from} ${seqs} ${text.slice(0, 300)}`);
  sql(`UPDATE identity.memberships SET role_code = 'owner'`); await S.close(); D = await link(H, desk);
  for (const c of [...Object.values(all), N]) c.s.close(); await sleep(200);

  // ======== E2E-19: 50 connections; the phone's go, the tablet's and the browsers' stay
  const gone = Array.from({ length: 8 }, () => live(signed(H, phone))), stay = Array.from({ length: 8 }, () => live(signed(H, tablet))), browsers = [A, B];
  while (browsers.length < 5) { const x = browser(); await x.login(PW); browsers.push(x); }
  for (const [i, b] of browsers.entries()) for (let k = 0; k < (i < 4 ? 7 : 6); k++) stay.push(live(web(b)));
  for (const c of [...gone, ...stay]) await c.ready();
  const open = [...gone, ...stay].filter((c) => c.closed === null).length, t0 = Date.now();
  const cut = await A.call("POST", `/api/v2/devices/${phone.id}/revoke`, {}), cutDesk = await A.call("POST", `/api/v2/devices/${desk.id}/revoke`, {});
  await until(() => gone.every((c) => c.closed !== null) && D.closed !== null, 30000); const took = gone.map((c) => (c.closed === null ? Infinity : c.at - t0)).sort((a, b) => a - b);
  record("E2E-19", `${open} connections: all 8 of the revoked phone closed within 5 s (after ${took[0]} to ${took.at(-1)} ms), and the revoked desktop's link`, open === 50 && cut.status === 200 && cutDesk.status === 200 && took.at(-1) <= 5000 && D.closed !== null, `${open} ${cut.status} ${cutDesk.status} ${took} ${gone.map((c) => c.closed)} ${D.closed}`);
  await sleep(6000);
  record("E2E-19", "the other 42 are still open 6 s later", stay.length === 42 && stay.every((c) => c.closed === null), stay.map((c) => c.closed).join());
  // A refused handshake is an error everywhere; whether a close event follows depends on the version of Node.
  const back = live(signed(H, phone)); await until(() => back.opened || back.failed || back.closed !== null, 5000);
  record("E2E-19", "neither of them comes back: no request, no connection, no link; the tablet does", (await asks(H, phone)) === 403 && (back.failed || back.closed !== null) && !back.opened && !back.msgs.length && !(await connects(H, desk)) && (await asks(H, tablet)) === 200, `${await asks(H, phone)} opened ${back.opened} failed ${back.failed} closed ${back.closed}`);
  record("E2E-19", "both revocations are in the audit", sql("SELECT count(*) FROM activity.security_audit_events WHERE event_type = 'device.revoked'") === "2");
} catch (e) {
  record("run", "the test ran to its end", false, e.stack);
} finally {
  await stop().catch(() => {});
}
finish("m14-e2e");
