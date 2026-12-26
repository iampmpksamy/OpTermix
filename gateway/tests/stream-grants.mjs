// M14-S8 (#123): an open terminal follows the grant. Run by m08-sync.mjs (a terminal of the Hub's own core) and m08-security.mjs (one of a
// desktop, through its connector) when their Hub is on PostgreSQL (scripts/m13/pg-suites.sh); on SQLite there are no grants.
import { existsSync } from "node:fs";
import { randomBytes } from "node:crypto";
import * as hubDb from "./hub-db.mjs";

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const until = async (pred, ms) => { const end = Date.now() + ms; while (Date.now() < end) { if (await pred()) return true; await sleep(50); } return !!(await pred()); };
const clientId = () => "cl_0" + Array.from(randomBytes(25), (b) => "0123456789abcdefghjkmnpqrstvwxyz"[b & 31]).join("");
const ALL = "{view,arrange,control,start,end,files,files_write,git,commit,agent_answer}";
const LIMIT = 5000; // OD-10

/** `folder`: the shell's folder on this computer, to see what was really typed. */
export async function streamGrants({ dataDir, record, base, origin, cookie, core, address, machine, folder, suspend = true }) {
  if (!hubDb.onPostgres(dataDir)) return;
  const grant = (caps, revoked) => hubDb.query(dataDir, `UPDATE infrastructure.machine_grants SET capabilities = '${caps}', revoked_at = ${revoked ? "now()" : "NULL"} WHERE machine_id = optermix.wire_to_uuid('${machine}', 'mc_')`);
  const open = async (mode) => {
    const sock = new WebSocket(`${base.replace(/^http/, "ws")}/api/v2/attach/${core}/${address}?${new URLSearchParams({ cols: 90, rows: 28, mode, fit: "keep", client_id: clientId() })}`, { protocols: ["rea-terminal.v2"], headers: { origin, cookie } });
    const t = { sock, msgs: [], closed: null };
    sock.onmessage = (e) => { if (typeof e.data === "string") t.msgs.push(JSON.parse(e.data)); };
    sock.onclose = (e) => (t.closed = e.code); sock.onerror = () => {};
    t.mode = () => t.msgs.filter((m) => m.type === "hello" || m.type === "control").at(-1)?.mode;
    t.refused = () => t.msgs.filter((m) => m.type === "error" && m.code === "not_permitted").length;
    t.type = (s) => sock.send(new TextEncoder().encode(s));
    t.ready = await until(() => t.msgs.some((m) => m.type === "hello") || t.closed !== null, 8000);
    return t;
  };
  const mark = `${folder}/grant-${randomBytes(4).toString("hex")}`, ran = (n) => existsSync(`${mark}-${n}`), touch = (t, n) => t.type(`touch ${mark}-${n}\r`);
  try {
    const A = await open("take");
    await until(() => A.mode() === "control", 5000);
    touch(A, 1);
    record("grant: with `control` the terminal is controlled and typed into", A.mode() === "control" && (await until(() => ran(1), 5000)), JSON.stringify(A.msgs).slice(0, 300));

    let t0 = Date.now();
    grant(ALL.replace("control,", ""), false);
    const demoted = await until(() => A.mode() === "observe", LIMIT + 1000), took = Date.now() - t0;
    touch(A, 2); A.sock.send(JSON.stringify({ type: "take" }));
    const told = await until(() => A.refused() > 0, 3000);
    await sleep(1000);
    record("grant: without `control` the open terminal is only watched within 5 s; nothing more is typed and a take is refused",
      demoted && took <= LIMIT && told && A.mode() === "observe" && A.closed === null && !ran(2), `${took} ms, mode ${A.mode()}, refused ${A.refused()}, closed ${A.closed}, typed ${ran(2)}`);
    const B = await open("take");
    touch(B, 3); await sleep(1000);
    record("grant: a new terminal that asks for control is told no and watches", B.mode() === "observe" && B.refused() === 1 && !ran(3), JSON.stringify(B.msgs).slice(0, 300));

    grant(ALL, false);
    const again = await until(() => { if (A.mode() !== "control") A.sock.send(JSON.stringify({ type: "take" })); return A.mode() === "control"; }, LIMIT + 2000);
    touch(A, 4);
    record("grant: given back, the same terminal can be controlled again", again && (await until(() => ran(4), 5000)), A.mode());

    t0 = Date.now();
    grant(ALL, true);
    const closed = await until(() => A.closed !== null && B.closed !== null, LIMIT + 1000), end = Date.now() - t0;
    const C = await open("observe");
    record("grant: revoked, every open terminal of the machine closes with 4403 within 5 s, and none opens", closed && end <= LIMIT && A.closed === 4403 && B.closed === 4403 && !C.msgs.length, `${end} ms, ${A.closed} ${B.closed}, new: ${JSON.stringify(C.msgs)} ${C.closed}`);
    await audience({ dataDir, record, base, origin, cookie, core, address, machine, grant, open, suspend });
  } finally {
    hubDb.query(dataDir, "UPDATE identity.memberships SET role_code = 'owner', status = 'active' WHERE user_id = (SELECT id FROM identity.users WHERE is_instance_admin)");
    grant(ALL, false);
  }
}

/** M14-S3 (#118): the lists and the live connection hold what the person may see, and follow a change within 5 s. */
async function audience({ dataDir, record, base, origin, cookie, core, address, machine, grant, open, suspend }) {
  const member = (set) => hubDb.query(dataDir, `UPDATE identity.memberships SET ${set} WHERE user_id = (SELECT id FROM identity.users WHERE is_instance_admin)`);
  const get = async (path) => { const r = await fetch(base + path, { headers: { origin, cookie } }); return { status: r.status, text: await r.text() }; };
  const live = async () => {
    const sock = new WebSocket(base.replace(/^http/, "ws") + "/api/v2/events", { protocols: ["rea-sync.v1"], headers: { origin, cookie } });
    const t = { sock, msgs: [], raw: [], closed: null };
    sock.onmessage = (e) => { t.raw.push(e.data); t.msgs.push(JSON.parse(e.data)); }; sock.onclose = (e) => (t.closed = e.code); sock.onerror = () => {};
    sock.onopen = () => sock.send(JSON.stringify({ type: "subscribe", since: null, topics: [] }));
    t.snaps = () => t.msgs.filter((m) => m.type === "snapshot");
    await until(() => t.snaps().length || t.closed !== null, 8000);
    return t;
  };
  const ref = `${core}/${address}`, names = (x) => x.includes(core) || x.includes(machine);
  const lists = async () => Object.fromEntries(await Promise.all(["machines", "devices", "terminals", "inbox", "sync/status", "runtime"].map(async (p) => [p, names((await get(`/api/v2/${p}`)).text)])));
  const numbered = (t) => { let at = null; return t.msgs.every((m) => { if (m.type === "snapshot") at = m; else if (m.type === "event") { const ok = at && m.epoch === at.epoch && m.seq === at.seq + 1; at = m; return ok; } return true; }); };

  grant(ALL, false);
  const E = await live(), first = E.snaps()[0], hubEpoch = first?.epoch;
  record("audience: the owner with a grant sees the machine and its terminal", first?.machines.some((m) => m.machine_id === machine) && first.terminals.some((t) => t.ref === ref) && (await lists()).terminals, `${E.closed}`);

  // The grant ends: an owner still manages the machine, and sees nothing on it.
  let t0 = Date.now(); grant(ALL, true);
  const cut = await until(() => E.snaps().length > 1, LIMIT + 1000), took = Date.now() - t0, second = E.snaps()[1];
  const l1 = await lists();
  record("audience: without it a new snapshot comes within 5 s: the machine's row, but no terminal, layout, lease or question of it",
    cut && took <= LIMIT && E.closed === null && second.machines.some((m) => m.machine_id === machine) && !JSON.stringify([second.terminals, second.leases, second.inbox, second.workspaces]).match(new RegExp(`${core}|${machine}`)) && l1.machines && !l1.terminals && !l1.inbox, `${took} ms ${JSON.stringify(l1)}`);
  record("audience: the numbers are the socket's own from here on", !!second && second.epoch !== hubEpoch, `${hubEpoch} ${second?.epoch}`);

  // An operator without a grant does not learn that the machine exists.
  t0 = Date.now(); member("role_code = 'operator'");
  const third = (await until(() => E.snaps().length > 2, LIMIT + 1000)) ? E.snaps()[2] : null, took2 = Date.now() - t0, from = E.raw.length;
  const l2 = await lists(), agents = await get(`/api/v2/agents?machine=${machine}`);
  // Something happens on the hidden terminal, and something of the person's own.
  await fetch(`${base}/api/v2/hub`); await sleep(1500);
  const later = E.raw.slice(from).filter((x) => !x.includes('"heartbeat"'));
  record("audience: an operator without a grant sees nothing of the machine, in no list, snapshot or later event", !!third && took2 <= LIMIT && !names(JSON.stringify(third)) && Object.values(l2).every((x) => !x) && agents.status === 404 && !later.some(names), `${took2} ms ${JSON.stringify(l2)} ${agents.status} ${later.length}`);

  // The grant comes: the terminal is there again, and its events arrive without a hole in the numbers.
  grant("{view}", false);
  const fourth = (await until(() => E.snaps().length > 3, LIMIT + 1000)) ? E.snaps()[3] : null, n = E.msgs.length;
  const W = await open("observe");
  hubDb.query(dataDir, `UPDATE infrastructure.machine_grants SET capabilities = '${ALL}' WHERE machine_id = optermix.wire_to_uuid('${machine}', 'mc_')`);
  const T = await until(async () => { const x = await open("take"); const ok = x.mode() === "control"; if (!ok) x.sock.close(); return ok ? (E.taker = x) : false; }, 8000);
  const heard = await until(() => E.msgs.slice(n).some((m) => m.type === "event" && m.key === ref), 5000);
  record("audience: with a grant the operator sees that terminal, and its events come numbered without a hole", !!fourth && fourth.terminals.some((t) => t.ref === ref) && W.mode() === "observe" && T && heard && numbered(E), `${!!fourth} ${T} ${heard} ${numbered(E)}`);
  // A cursor of such a socket is nothing on the next one.
  const R = new WebSocket(base.replace(/^http/, "ws") + "/api/v2/events", { protocols: ["rea-sync.v1"], headers: { origin, cookie } }), rm = [];
  R.onmessage = (e) => rm.push(JSON.parse(e.data));
  R.onopen = () => R.send(JSON.stringify({ type: "subscribe", since: { epoch: fourth?.epoch, seq: fourth?.seq }, topics: [] }));
  await until(() => rm.some((m) => m.type === "snapshot"), 5000); R.close();
  record("audience: a reconnect with its numbers gets a snapshot", rm[0]?.type === "resync" && rm[0]?.reason === "epoch" && rm[1]?.type === "snapshot", JSON.stringify(rm.map((m) => m.type)));

  if (!suspend) { for (const x of [E, W, E.taker]) x.sock.close(); return; }
  // No longer a member: everything closes.
  t0 = Date.now(); member("status = 'suspended'");
  const out = await until(() => E.closed !== null && W.closed !== null && E.taker.closed !== null, LIMIT + 1000), took3 = Date.now() - t0;
  const N = await live();
  record("audience: a suspended member's live connection and terminals close with 4403 within 5 s, and no new one opens", out && took3 <= LIMIT && E.closed === 4403 && W.closed === 4403 && E.taker.closed === 4403 && !N.snaps().length && N.closed === 4403, `${took3} ms ${E.closed} ${W.closed} ${E.taker?.closed} new ${N.closed}`);
}
