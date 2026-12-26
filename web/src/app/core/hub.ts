import { Injectable, inject } from '@angular/core';
import { Api, ApiError, V2Raw } from './api';
import { clientId, newOpId } from './ids';
import { agentName } from './terms';
import { Access } from './access';
import { Labels } from './labels';
import { ImportItemBody } from './machine-import';
import { Device, ForgetResult, HostKeyPreview, ImportOutcome, ImportPreview, InboxItem, Machine, MachineSync, MergePreview, PrefsState, ReviewPreview } from './wire';

/**
 * Hub routes that other M08 slices deliver (agents and inbox S11, prefs S12, machine import and
 * review S13, files and git v2 S14, sync health and export S19, connector machines S7/S8).
 * Each call lives behind exactly one method here; a route this Hub does not have yet throws
 * ApiError with `unavailable` true, and the page shows an honest disabled or empty state.
 */
export interface AgentsAnswer {
  installed: Record<string, boolean | null>;
  names: Record<string, string>;
  /** Whether the machine was actually asked (false: unknown). */
  checked: boolean;
}

/**
 * What became of an answer (S11, TM-24): `sent` only for `200 {sent:true}`; `unknown` for
 * `202 {status:'unknown'}` (it went out and no reply came back: it may have been delivered), for
 * a request that failed on the network (it may have reached the Hub) and for any error that is
 * not a definite refusal ([`answerRefused`]: a proxy's error page, `internal`). An answer is never
 * sent again by itself: the person looks at the terminal first.
 */
export type AnswerOutcome = 'sent' | 'unknown';

export interface AuditRow {
  ts: number;
  event: string;
  detail: string;
  actor?: string;
  machine_id?: string | null;
  ip?: string;
}

const enc = encodeURIComponent;

/**
 * The Hub error codes of `POST /inbox/{id}/answer` that mean the answer was not sent: the Hub
 * refused it before it went out, or the connector refused it before the key (gateway agents.rs
 * inbox_answer, link.rs LinkError::rest). The Hub's own refusals: the change guard (api.rs
 * `change_guard`: `device_credential_refused`, `bad_origin`, `unauthenticated`, `bad_csrf`), the
 * body (`bad_request`, `invalid`, `too_large`), freshness (`expired`), the item (`stale_prompt`),
 * the machine's route (endpoint.rs `RouteError`: `not_found`, `gone`, `machine_offline`,
 * `identity_conflict`, `pending_review`), its policy and adapters (`capability_disabled`), the
 * tab's stream (`not_holder`) and the link (`busy`, `rate_limited`). Not here, so "unknown":
 * `internal` (the connector may have answered ok in a reply the Hub could not read), `duplicate`
 * (the connector saw that op_id before), `unknown`, and anything without a Hub error code.
 * (S11-S14 integration review: the set named `csrf`, which the Hub never sends, and missed
 * `bad_csrf`, `bad_origin`, `device_credential_refused`, `pending_review` and `gone`.)
 */
export const ANSWER_REFUSALS: ReadonlySet<string> = new Set([
  'stale_prompt',
  'not_holder',
  'expired',
  'capability_disabled',
  'machine_offline',
  'busy',
  'rate_limited',
  'invalid',
  'bad_request',
  'not_found',
  'too_large',
  'unauthenticated',
  'bad_csrf',
  'bad_origin',
  'device_credential_refused',
  'identity_conflict',
  'pending_review',
  'gone',
]);

/** A definite "not sent": a refusal code in the Hub's JSON error body, a password step-up that
 *  was asked for or cancelled (`reauth_*`), or a route this Hub does not have (`not_available`,
 *  the web app's own code for a non-JSON 404/405). A proxy's error page (no Hub error code), a
 *  network failure (status 0) and `internal` are not. */
export function answerRefused(e: ApiError): boolean {
  if (e.code.startsWith('reauth_') || e.code === 'not_available') return true;
  return typeof e.body?.error?.code === 'string' && ANSWER_REFUSALS.has(e.body.error.code);
}

@Injectable({ providedIn: 'root' })
export class HubApi {
  private api = inject(Api);

  // ---- agents and inbox (S11) ------------------------------------------------------------------

  /** Agents installed on a machine. */
  async agents(machineId: string): Promise<AgentsAnswer> {
    const r = await this.api.v2<any>('GET', `/agents?machine=${enc(machineId)}`);
    const installed: Record<string, boolean | null> = {};
    for (const [id, v] of Object.entries(r?.installed ?? {})) installed[id] = v === true ? true : v === false ? false : null;
    const names: Record<string, string> = {};
    for (const id of Object.keys(installed)) names[id] = agentName(id) || id;
    return { installed, names, checked: true };
  }

  async inbox(): Promise<InboxItem[]> {
    return (await this.api.v2<InboxItem[]>('GET', '/inbox')) ?? [];
  }

  async markSeen(id: string): Promise<void> {
    await this.api.v2('POST', `/inbox/${enc(id)}/seen`, {});
  }

  /** Answers a prompt once (never queued, never retried). Needs the holder's lease epoch.
   *  'sent' only for `200 {sent:true}`. A definite refusal by the Hub (a code in
   *  ANSWER_REFUSALS: stale_prompt, not_holder, machine_offline, ...) throws ApiError: nothing was
   *  sent. Anything else is 'unknown' (look at the terminal first): a 202, a request that failed on
   *  the way, an error page of a proxy in front of the Hub (no Hub error code, such as a 502 while
   *  the Hub restarts), `internal`, `duplicate`. Review S11 round 2. */
  async answer(item: InboxItem, action: 'approve' | 'deny', epoch: number, statusMs: number): Promise<AnswerOutcome> {
    let r: V2Raw<any>;
    try {
      r = await this.api.v2raw<any>('POST', `/inbox/${enc(item.id)}/answer`, {
        op_id: newOpId(),
        issued_at: this.api.issuedAt(),
        client_id: clientId(),
        action,
        epoch,
        turn: item.turn,
        status_ms: statusMs,
      });
    } catch (e) {
      if (e instanceof ApiError && !answerRefused(e)) return 'unknown';
      throw e;
    }
    return r.status === 200 && r.body?.sent === true ? 'sent' : 'unknown';
  }

  // ---- terminals (S10/S11) ----------------------------------------------------------------------

  /** Ends one terminal, on any machine. 'unknown': it may have ended; look before trying again. */
  async endTerminal(coreId: string, address: string): Promise<'ended' | 'unknown'> {
    const send = () =>
      this.api.v2raw<any>('DELETE', `/terminals/${enc(coreId)}/${enc(address)}?confirm=end&op_id=${newOpId()}&issued_at=${this.api.issuedAt()}`, undefined, {
        reason: 'Ending a terminal from this device needs your password',
      });
    let r: V2Raw<any>;
    try {
      r = await send();
    } catch (e) {
      // The time in the address grew old while the password was typed: nothing ran.
      if (!(e instanceof ApiError) || e.code !== 'expired') throw e;
      r = await send();
    }
    return r.status === 200 ? 'ended' : 'unknown';
  }

  // ---- prefs (S12) ------------------------------------------------------------------------------

  async prefs(): Promise<PrefsState> {
    return (await this.api.v2<PrefsState>('GET', '/prefs')) ?? { values: {}, revs: {} };
  }

  async patchPrefs(changes: { key: string; value: unknown; base_rev: number }[]): Promise<{ results: { key: string; ok: boolean; rev: number; current?: unknown }[] }> {
    return this.api.v2('PATCH', '/prefs', { op_id: newOpId(), changes });
  }

  // ---- machines (S13) ---------------------------------------------------------------------------

  renameMachine(id: string, display_name: string, base_rev: number) {
    return this.api.v2('PATCH', `/machines/${enc(id)}`, { display_name, base_rev });
  }

  forgetMachine(id: string) {
    return this.api.v2<ForgetResult>('DELETE', `/machines/${enc(id)}?confirm=forget`, undefined, { reason: 'Forgetting a machine needs your password' });
  }

  reviewPreview(id: string) {
    return this.api.v2<ReviewPreview>('GET', `/machines/${enc(id)}/review-preview`);
  }

  acceptReview(id: string) {
    return this.api.v2('POST', `/machines/${enc(id)}/review`, { accept: true });
  }

  /** Asks every online desktop for the machines its core knows, then classifies them (S13). */
  importPreview() {
    return this.api.v2<ImportPreview>('GET', '/machines/import/preview');
  }

  /** `add_to_hub` names the `SHA256:` fingerprint shown by hostKey (a boolean is no confirmation)
   *  and the target and core id it was checked for (S13 review round 2: `machine-import.ts`). */
  importCommit(items: ImportItemBody[]) {
    return this.api.v2<{ results: ImportOutcome[] }>('POST', '/machines/import/commit', { items }, { reason: 'Importing machines needs your password' });
  }

  mergePreview(id: string, into: string) {
    return this.api.v2<MergePreview>('GET', `/machines/${enc(id)}/merge-preview?into=${enc(into)}`);
  }

  merge(id: string, into: string, base_rev: number) {
    return this.api.v2<Machine>('POST', `/machines/${enc(id)}/merge`, { into, base_rev }, { reason: 'Merging machines needs your password' });
  }

  rebind(id: string, core_id: string) {
    return this.api.v2('POST', `/machines/${enc(id)}/rebind`, { core_id }, { reason: 'Rebinding a machine needs your password' });
  }

  /** The core id a held machine waits for (`pending_core_id` of `GET /api/v2/sync/status`), or
   *  null when it waits for none (the Rebind dialog starts with it). */
  async pendingCoreId(id: string): Promise<string | null> {
    const r = await this.api.v2<any>('GET', '/sync/status');
    const rows: any[] = Array.isArray(r) ? r : Array.isArray(r?.machines) ? r.machines : r && typeof r === 'object' ? Object.values(r) : [];
    const c = rows.find((x) => x && x.machine_id === id)?.pending_core_id;
    return typeof c === 'string' && /^[0-9a-f]{32}$/.test(c) ? c : null;
  }

  /** The host key an SSH target shows now, as the Hub's own ssh would see it (S13, open item 12).
   *  It changes nothing; adding then names the fingerprint shown here. */
  hostKey(target: string) {
    return this.api.v2<HostKeyPreview>('POST', '/machines/host-key', { target });
  }

  /** Adds an SSH machine on the Hub core with the `SHA256:` fingerprint the owner confirmed (step-up).
   *  Only through `/api/v2` (S13 review): the M07 route checks no host key and asks no password,
   *  and this web is served only by a Hub that has the v2 route. */
  addSshMachine(name: string, target: string, fingerprint: string, op_id: string): Promise<Machine> {
    return this.api.v2<Machine>('POST', '/machines', { op_id, name: name || undefined, target, host_key_fpr_confirmed: fingerprint }, { reason: 'Adding a machine needs your password' });
  }

  /** Reconnects a Hub-SSH machine. */
  async connectMachine(id: string): Promise<void> {
    await this.api.v2('POST', `/machines/${enc(id)}/connect`, {});
  }

  // ---- groups and tags (M14-S5) -----------------------------------------------------------------

  labels(): Promise<Labels> {
    return this.api.v2<Labels>('GET', '/machine-groups');
  }

  async createGroup(name: string, machines: string[]): Promise<void> {
    await this.api.v2('POST', '/machine-groups', { name, machines });
  }

  /** The Hub asks for the password when a machine enters a group that people have access through. */
  async changeGroup(id: string, name: string, machines: string[], base_rev: number): Promise<void> {
    await this.api.v2('PATCH', `/machine-groups/${enc(id)}`, { name, machines, base_rev }, { reason: 'People have access through this group: opening another machine to them needs your password' });
  }

  async deleteGroup(id: string): Promise<void> {
    await this.api.v2('DELETE', `/machine-groups/${enc(id)}`, undefined, { reason: 'Deleting a group needs your password' });
  }

  async setTags(id: string, tags: string[], was: string[]): Promise<void> {
    await this.api.v2('PUT', `/machines/${enc(id)}/tags`, { tags, was });
  }

  // ---- who may use a machine (M14-S2) ---------------------------------------------------------

  access(id: string): Promise<Access> {
    return this.api.v2<Access>('GET', `/machines/${enc(id)}/grants`);
  }

  /** The person may do exactly this from now on; `replaces` is what they had, as shown (409 `grants_changed` when it is not). */
  async giveAccess(id: string, g: { member_id: string; capabilities: string[]; expires_at: number | null; reason: string; replaces: string[]; group_id: string | null }): Promise<void> {
    await this.api.v2('POST', `/machines/${enc(id)}/grants`, g, { reason: 'Changing who may use a machine needs your password' });
  }

  async removeAccess(id: string, grant: string): Promise<void> {
    await this.api.v2('DELETE', `/machines/${enc(id)}/grants/${enc(grant)}`, undefined, { reason: 'Changing who may use a machine needs your password' });
  }

  // ---- account (M07 /api/v1, unchanged) -------------------------------------------------------

  async sessions(): Promise<{ id: string; created: number; last_seen: number; expires: number; user_agent: string; address: string; current?: boolean }[]> {
    return (await this.api.get<any>('/sessions'))?.sessions ?? [];
  }

  endSession(id: string) {
    return this.api.del(`/sessions/${enc(id)}`);
  }

  changePassword(current: string, next: string, code?: string) {
    return this.api.post('/auth/password', code ? { current, new: next, code } : { current, new: next });
  }

  // ---- Hub settings and pairing (S4) ---------------------------------------------------------

  ecosystem() {
    return this.api.v2<any>('GET', '/settings/ecosystem');
  }

  /** M12-S7 (#102): Runtime & Dependencies of the Hub and every machine (the Hub's own records). */
  runtime() {
    return this.api.v2<any>('GET', '/runtime');
  }

  putEcosystem(body: { connectors_enabled?: boolean; mobile_enabled?: boolean; hub_name?: string }) {
    const reason = body.mobile_enabled === undefined ? 'Changing how desktops connect needs your password' : 'Changing whether phones and tablets may connect needs your password';
    return this.api.v2<any>('PUT', '/settings/ecosystem', body, { reason });
  }

  openPairingWindow() {
    return this.api.v2<{ window_id: string; code: string; expires_at: number; hub_fpr: string; hub_fpr_long?: string }>('POST', '/pairing/windows', {}, { reason: 'Opening a pairing window needs your password' });
  }

  closePairingWindow() {
    return this.api.v2('DELETE', '/pairing/windows/current');
  }

  pairingRequests() {
    return this.api.v2<any>('GET', '/pairing/requests');
  }

  approvePairing(id: string, name: string) {
    return this.api.v2<{ request_id: string; state: string; device_id: string; machine_id: string }>(
      'POST',
      `/pairing/requests/${enc(id)}/approve`,
      { fingerprint_confirmed: true, name: name.trim() || undefined },
      { reason: 'Approving a device needs your password' },
    );
  }

  denyPairing(id: string) {
    return this.api.v2('POST', `/pairing/requests/${enc(id)}/deny`, {});
  }

  // ---- devices (S4, here for one place) --------------------------------------------------------

  devices(): Promise<Device[]> {
    return this.api.v2<Device[]>('GET', '/devices');
  }

  renameDevice(id: string, name: string, base_rev: number) {
    return this.api.v2('PATCH', `/devices/${enc(id)}`, { name, base_rev }, { reason: 'Renaming a device needs your password' });
  }

  revokeDevice(id: string) {
    return this.api.v2('POST', `/devices/${enc(id)}/revoke`, {}, { reason: 'Revoking a device needs your password' });
  }

  // ---- sync health, repair, export, audit, diagnostics (S19) ---------------------------------

  /** Per machine (the Hub answers a list with `machine_id`; an object keyed by id is read too). */
  async syncStatus(): Promise<Record<string, MachineSync & { machine_id?: string; display_name?: string }>> {
    const r = await this.api.v2<any>('GET', '/sync/status');
    if (Array.isArray(r)) return Object.fromEntries(r.filter((x) => x && typeof x.machine_id === 'string').map((x) => [x.machine_id, x]));
    return r && typeof r === 'object' ? r : {};
  }

  syncNow() {
    return this.api.v2('POST', '/sync/now', {});
  }

  repair(dryRun: boolean) {
    return this.api.v2<any>('POST', '/sync/repair', { dry_run: dryRun });
  }

  exportHub() {
    return this.api.v2<any>('GET', '/export', undefined, { reason: 'Exporting needs your password' });
  }

  /** The audit log; this Hub's M07 summary when the v2 route is not there yet. */
  async audit(): Promise<{ rows: AuditRow[]; legacy: boolean }> {
    try {
      const r = await this.api.v2<any>('GET', '/audit?limit=200');
      return { rows: Array.isArray(r) ? r : (r?.rows ?? r?.events ?? []), legacy: false };
    } catch (e) {
      if (!(e instanceof ApiError) || !e.unavailable) throw e;
      const info = await this.api.get<any>('/admin/info');
      return { rows: info?.audit ?? [], legacy: true };
    }
  }

  /** Diagnostics; this Hub's M07 admin summary when the v2 route is not there yet. */
  async diagnostics(): Promise<{ data: any; legacy: boolean }> {
    try {
      return { data: await this.api.v2<any>('GET', '/diagnostics'), legacy: false };
    } catch (e) {
      if (!(e instanceof ApiError) || !e.unavailable) throw e;
      return { data: await this.api.get<any>('/admin/info'), legacy: true };
    }
  }
}
