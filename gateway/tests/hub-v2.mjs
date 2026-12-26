// The Hub's own core over /api/v2, for the suites e2e.mjs, lifetime-e2e.mjs and agents-e2e.mjs: start, list, end and attach terminals.
// `api(method, path, body, options)` is the suite's own request function and must take a path that starts with /api/.
import { randomBytes } from "node:crypto";

export const crock = (n) => "0" + Array.from(randomBytes(n - 1), (b) => "0123456789abcdefghjkmnpqrstvwxyz"[b & 31]).join("");
export const opId = () => "op_" + crock(26);
export const clientId = () => "cl_" + crock(26);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

export function hubCore({ base, origin, api, cookie }) {
  let at = null;
  /** The machine and core id of the Hub's own core, once it is online. */
  const where = async () => {
    for (let i = 0; i < 100 && !at; i++) {
      const m = (await api("GET", "/api/v2/machines")).json?.find?.((x) => x.route === "hub-core" && x.state === "online" && x.core_id);
      if (m) at = { machine: m.machine_id, core: m.core_id }; else await sleep(200);
    }
    if (!at) throw new Error("the Hub's own core is not online");
    return at;
  };
  const start = async (what, options) => {
    const { machine } = await where();
    const r = await api("POST", `/api/v2/machines/${machine}/terminals`, { op_id: opId(), issued_at: Date.now(), client_id: clientId(), kind: "shell", cols: 120, rows: 30, place: { none: {} }, ...what }, options);
    return { ...r, address: r.json?.ref?.split("/")[1] };
  };
  const list = async () => { const r = await api("GET", "/api/v2/terminals"); return { status: r.status, terminals: Array.isArray(r.json) ? r.json.filter((t) => t.core_id === at?.core) : [] }; };
  const end = async (address, confirm = "&confirm=end") => api("DELETE", `/api/v2/terminals/${(await where()).core}/${address}?op_id=${opId()}&issued_at=${Date.now()}${confirm}`);
  /** One viewer: a client id of its own, so that two viewers never resume each other's control. Needs `where` to have been called. */
  const attach = (address, { mode = "auto", cols = 120, rows = 30, client = clientId(), cookieValue = cookie(), originHeader = origin } = {}) => {
    const q = new URLSearchParams({ cols, rows, mode, fit: "reflow", client_id: client });
    const headers = { origin: originHeader }; if (cookieValue) headers.cookie = cookieValue;
    const sock = new WebSocket(`${base.replace(/^http/, "ws")}/api/v2/attach/${at.core}/${address}?${q}`, { protocols: ["rea-terminal.v2"], headers });
    sock.binaryType = "arraybuffer";
    const t = { sock, client, text: "", control: [], closed: null, bytes: 0 }, dec = new TextDecoder();
    sock.onmessage = (e) => { if (typeof e.data === "string") t.control.push(JSON.parse(e.data)); else { t.bytes += e.data.byteLength; t.text += dec.decode(e.data, { stream: true }); } };
    sock.onclose = (e) => (t.closed = e.code);
    sock.onerror = () => {};
    t.open = new Promise((res) => { sock.onopen = () => res(true); setTimeout(() => res(false), 8000); });
    t.until = async (pred, ms = 15000) => { const stop = Date.now() + ms; while (Date.now() < stop) { if (pred(t)) return true; await sleep(50); } return false; };
    t.hello = () => t.control.find((c) => c.type === "hello");
    t.type = (s) => sock.send(new TextEncoder().encode(s));
    return t;
  };
  return { where, start, list, end, attach };
}
