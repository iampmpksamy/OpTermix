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
export async function streamGrants({ dataDir, record, base, origin, cookie, core, address, machine, folder }) {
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
  } finally {
    grant(ALL, false);
  }
}
