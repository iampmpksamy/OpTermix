// The Hub's routes, read from its source, with bodies and queries that the handlers accept. For m13-isolation.mjs and m14-rights.mjs.
import { randomBytes } from "node:crypto";
import { readFileSync } from "node:fs";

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
export const allRoutes = () => [...routesOf("../src/api.rs", "/api/v1"), ...routesOf("../src/api_v2.rs", "/api/v2")];
export const wire = (prefix) => prefix + "0" + Array.from(randomBytes(25), (b) => "0123456789abcdefghjkmnpqrstvwxyz"[b & 31]).join("");

/** Bodies that a route accepts, so that the call gets as far as looking for the id. */
export const now = () => Date.now();
const ROOT = "0123456789abcdef";
export const CLIENT = wire("cl_");
export const GRANT = wire("gr_");
export const body = (m, p, id) => {
  const op = { op_id: wire("op_"), issued_at: now(), root: ROOT, path: "x" };
  if (m === "GET" || m === "DELETE") return undefined;
  if (p.endsWith("/devices/{id}")) return { name: "taken over", base_rev: 1 };
  if (p.endsWith("/machines/{id}")) return { display_name: "taken over", base_rev: 1 };
  if (p.endsWith("/review")) return { accept: true };
  if (p.endsWith("/machine-groups")) return { name: "taken over" };
  if (p.endsWith("/machine-groups/{id}")) return { name: "taken over", base_rev: 1 };
  if (p.endsWith("/tags")) return { tags: ["taken"], was: [] };
  if (p.endsWith("/grants")) return { member_id: wire("mb_"), capabilities: ["view"] };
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
export const query = (p, id) => (p.endsWith("/machines/{id}") ? "?confirm=forget" : p.endsWith("merge-preview") ? `?into=${id}` : p.endsWith("/terminals/{id}/{address}") ? `?confirm=end&op_id=${wire("op_")}&issued_at=${now()}` : /files|git/.test(p) ? `?root=${ROOT}&path=x` : "");

/** What authz.rs says a route needs: [method, path, "Machine" | "Manage" | …, [capabilities]]. */
export const needs = () => [...read("../src/authz.rs").matchAll(/^    \("(\w+)", "([^"]+)", (\w+)(?:\(&\[([^\]]*)\]\))?\),/gm)].map(([, m, p, kind, caps]) => [m, p, kind, (caps ?? "").split(", ").filter(Boolean).map((c) => c.replace(/(?<=.)[A-Z]/g, (x) => "_" + x).toLowerCase())]);
