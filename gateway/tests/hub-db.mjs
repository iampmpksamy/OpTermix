// How the suites look into the database of a sandbox Hub: its gateway.db, or (M13-S4c) PostgreSQL. There the suites run on a
// throwaway server whose schema `legacy` shows the tables in the shape of SQLite (scripts/m13/sql/legacy-views.sql), so a
// query is written once. M08_PG_SQL is the program of scripts/m13/pg-suites.sh that reaches that server.
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync, rmSync } from "node:fs";

const urlFile = (dataDir) => `${dataDir}/../database-url`;
export const onPostgres = (dataDir) => existsSync(urlFile(dataDir));
const psql = (dataDir, what, input = "") =>
  execFileSync(process.env.M08_PG_SQL, [urlFile(dataDir), what], { input, encoding: "utf8", maxBuffer: 256 << 20 });
const python = (code, ...args) => execFileSync("python3", ["-I", "-c", code, ...args], { encoding: "utf8", maxBuffer: 256 << 20 });

/** A SELECT's rows as arrays, or an UPDATE's row count. The argument "PAST" is now - 1 ms: the Hub reads expiry times on every request. */
export function query(dataDir, sql, ...args) {
  const select = sql.trimStart().toUpperCase().startsWith("SELECT");
  if (onPostgres(dataDir)) {
    let i = 0;
    const text = sql.replaceAll("?", () => { const a = args[i++]; return `'${String(a === "PAST" ? Date.now() - 1 : a).replaceAll("'", "''")}'`; });
    const got = JSON.parse(psql(dataDir, "query", select ? `SELECT coalesce(json_agg(q), '[]') FROM (${text}) q;` : `WITH u AS (${text} RETURNING 1) SELECT count(*) FROM u;`));
    return select ? got.map((r) => Object.values(r)) : got;
  }
  return JSON.parse(python(`import sqlite3,sys,time,json
c=sqlite3.connect(sys.argv[1], timeout=10)
past=int(time.time()*1000)-1
cur=c.execute(sys.argv[2], tuple(past if a == "PAST" else a for a in sys.argv[3:]))
out=[list(r) for r in cur.fetchall()] if sys.argv[2].lstrip().upper().startswith("SELECT") else cur.rowcount
c.commit(); c.close()
print(json.dumps(out))`, `${dataDir}/gateway.db`, sql, ...args));
}

/** A SELECT's first value or an UPDATE's row count, as text. */
export function value(dataDir, sql, ...args) {
  const r = query(dataDir, sql, ...args);
  return String(Array.isArray(r) ? r[0][0] : r);
}

/** The whole database as text, for the leak scans. */
export function dump(dataDir) {
  if (onPostgres(dataDir)) return psql(dataDir, "dump");
  return python(`import sqlite3,sys
c=sqlite3.connect("file:"+sys.argv[1]+"?mode=ro", uri=True)
sys.stdout.write("\\n".join(c.iterdump()))`, `${dataDir}/gateway.db`);
}

/** What the database holds as bytes: the files of SQLite, the dump of PostgreSQL. */
export function bytes(dataDir) {
  if (onPostgres(dataDir)) return Buffer.from(dump(dataDir));
  return Buffer.concat(["gateway.db", "gateway.db-wal"].map((f) => `${dataDir}/${f}`).filter(existsSync).map((f) => readFileSync(f)));
}

/** Deletes the database of a stopped Hub; true when it is gone. */
export function wipe(dataDir) {
  if (onPostgres(dataDir)) return psql(dataDir, "drop").trim() === "0";
  for (const f of ["gateway.db", "gateway.db-wal", "gateway.db-shm"]) rmSync(`${dataDir}/${f}`, { force: true });
  return !existsSync(`${dataDir}/gateway.db`);
}
