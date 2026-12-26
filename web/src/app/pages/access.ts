import { ChangeDetectionStrategy, Component, computed, effect, inject, signal, untracked } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { ActivatedRoute, RouterLink } from '@angular/router';
import { Access, GROUPS, Grant, PRESETS, Person, candidates, chips, evening, isNas, localInput, samePermissions, sentence, toggled } from '../core/access';
import { ApiError } from '../core/api';
import { DisplayTextPipe, displayText } from '../core/display';
import { HubApi } from '../core/hub';
import { Notices, errorText } from '../core/notices';
import { MachineGroup } from '../core/labels';
import { SyncService } from '../core/sync';
import { machineDot, roleLabel, routeName } from '../core/terms';
import { Icon } from '../ui/icon';

type Until = 'none' | 'evening' | 'day';
type GiveDialog = { kind: 'give'; who: string; where: string | null; old: Grant | null; caps: string[]; until: Until; day: string; reason: string; error: string; busy: boolean };
type ADialog = GiveDialog | { kind: 'remove'; g: Grant; error: string; busy: boolean } | { kind: 'client'; who: string };

const ROLES: Record<string, string> = { owner: 'Owner', admin: 'Administrator', operator: 'Operator', viewer: 'Viewer', auditor: 'Auditor' };
const COLORS = ['#157a74', '#7c4dbd', '#b3541e', '#2d6cb5', '#8a6a12', '#a83a6a'];

/** Who may use a machine (M14-S2, #117). The design is the UI/UX v2 canvas: V2-Web-Machine-Access, V2-Web-Grant-Access, V2-Web-Access-Cases. */
@Component({
  selector: 'rea-access',
  imports: [RouterLink, DisplayTextPipe, Icon],
  changeDetection: ChangeDetectionStrategy.OnPush,
  styles: [
    `
      .page-inner { max-width: 1160px; gap: 16px; }
      .crumb { display: flex; align-items: center; gap: 8px; color: var(--muted); font-size: 13px; }
      @media (max-width: 760px), (pointer: coarse) { .crumb a { min-height: 44px; display: inline-flex; align-items: center; } }
      h1 { overflow-wrap: anywhere; }
      .head { display: flex; align-items: center; gap: 12px; padding: 14px 16px; flex-wrap: wrap; }
      .head h2 { font-size: 15px; }
      .line { display: grid; grid-template-columns: 200px minmax(0, 1fr) 160px 110px 170px; gap: 14px; align-items: center; padding: 11px 16px; border-top: 1px solid var(--line); font-size: 13px; }
      .line.th { color: var(--muted); font-size: 12px; padding-block: 9px; }
      .who { display: flex; gap: 10px; align-items: center; min-width: 0; }
      .who .tile { width: 30px; height: 30px; border-radius: 8px; font-size: 12px; }
      .who b { display: block; font-weight: 600; overflow-wrap: anywhere; }
      .chips, .acts { display: flex; flex-wrap: wrap; gap: 6px; }
      .acts { justify-content: flex-end; }
      .notes { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(260px, 100%), 1fr)); gap: 14px; }
      .note { padding: 14px 16px; display: flex; gap: 10px; font-size: 13px; color: var(--muted); line-height: 1.5; }
      .note b { display: block; color: var(--text); font-weight: 600; margin-bottom: 2px; }
      .note rea-icon { color: var(--accent); margin-top: 1px; }
      .note.attn rea-icon { color: var(--attn); }
      .nobody { padding: 30px 20px; display: flex; flex-direction: column; align-items: center; text-align: center; gap: 10px; border-top: 1px solid var(--line); }
      .nobody .sq { width: 46px; height: 46px; border-radius: 12px; background: var(--accent-bg); color: var(--accent); display: flex; align-items: center; justify-content: center; }
      .dialog.wide { width: min(760px, 100%); }
      .dialog-backdrop.tall { padding-top: 5vh; }
      .wide.dialog { max-height: 90vh; }
      .cols { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(280px, 100%), 1fr)); gap: 10px; align-items: start; }
      .cols > div { display: flex; flex-direction: column; gap: 10px; }
      fieldset { margin: 0; min-width: 0; border: 1px solid var(--line-card); border-radius: 10px; background: var(--bg); padding: 10px 13px 8px; }
      legend { float: left; width: 100%; padding: 0 0 4px; display: flex; gap: 8px; align-items: center; font-weight: 600; font-size: 13px; }
      legend rea-icon { color: var(--accent); }
      .cap { clear: both; display: flex; gap: 10px; align-items: flex-start; padding: 5px 0; font-size: 13.5px; line-height: 1.35; }
      .cap .hint { display: block; }
      .cap.no { opacity: .5; }
      .pick { display: flex; flex-wrap: wrap; gap: 6px; }
      .pick .btn.on { border-color: var(--accent); background: var(--accent-bg); color: var(--accent-text); }
      .two { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(300px, 100%), 1fr)); gap: 14px; }
      .wide .actions { position: sticky; bottom: -20px; margin: 0 -20px -20px; padding: 12px 20px 20px; background: var(--card); }
      .small { display: none; }
      .lab { font-size: 13px; color: var(--text2); font-weight: 500; margin-bottom: 6px; }
      .sum { display: flex; gap: 10px; align-items: flex-start; border-top: 1px solid var(--line); padding-top: 14px; font-size: 13px; color: var(--text2); line-height: 1.5; }
      .sum rea-icon { color: var(--attn); margin-top: 1px; }
      @media (max-width: 900px) {
        .line { grid-template-columns: minmax(0, 1fr) auto; gap: 8px 12px; }
        .line.th { display: none; }
        .line .chips, .line .acts { grid-column: 1 / -1; justify-content: flex-start; }
        .line .by { text-align: right; }
        .small { display: inline; }
      }
    `,
  ],
  template: `
    <div class="page">
      <div class="page-inner">
        <nav class="crumb" aria-label="Where you are"><a routerLink="/machines">Machines</a><span aria-hidden="true">›</span><a [routerLink]="['/machines', id()]">{{ name() | displayText: 40 }}</a><span aria-hidden="true">›</span><span>Access</span></nav>
        <div class="page-title">
          <div class="grow"><h1>{{ name() | displayText: 40 }}</h1>
            @if (machine(); as m) { <p class="muted" style="margin-top:6px">{{ roleLabel(m) }} · {{ routeName(m) }} · <span class="dot" [class]="'dot ' + dot(m)"></span> {{ m.state === 'online' ? 'Online' : 'Not online' }}</p> }</div>
        </div>

        @if (error()) {
          <div class="notice-box attn" role="alert">{{ error() }}</div>
          <div><button type="button" class="btn" (click)="load()">Try again</button></div>
        } @else if (!access()) {
          <div class="card empty" role="status">Reading who may use it…</div>
        } @else if (!access()!.managed) {
          <div class="card empty">This Hub has one owner, who may do everything on every machine. Giving other people access needs a Hub that keeps its data in PostgreSQL.</div>
        } @else {
          <section class="card" aria-label="Who may use this machine">
            <div class="head">
              <div class="grow"><h2>Who may use {{ name() | displayText: 40 }}</h2><span class="hint">Nobody gets in without a line here, the Owner included.</span></div>
              @if (canGive()) { <button type="button" class="btn primary" (click)="openGive()"><rea-icon name="plus" [size]="14" />Give access</button> }
            </div>
            @if (access()!.grants.length) {
              <div class="line th" aria-hidden="true"><span>Who</span><span>May do here</span><span>Until</span><span>Given by</span><span></span></div>
            }
            @for (g of access()!.grants; track g.grant_id) {
              <div class="line" role="group" [attr.aria-label]="'Access of ' + personName(g)">
                <div class="who"><span class="tile" [style.background]="color(g)" aria-hidden="true">{{ personName(g).charAt(0).toUpperCase() }}</span>
                  <span><b>{{ personName(g) | displayText: 40 }}@if (person(g)?.you) { (you) }</b><span class="hint">{{ roleOf(g) }}@if (g.group) { · through the group {{ g.group | displayText: 40 }} }@if (person(g)?.active === false) { · suspended }</span></span></div>
                <div class="chips">@for (c of chips(g.capabilities); track c) { <span class="chip" [class.accent]="c === 'Everything'">{{ c | displayText: 40 }}</span> }</div>
                <div>@if (g.expires_at) { <span class="chip attn">{{ when(g.expires_at) }}</span> } @else { no end }</div>
                <div class="muted by" [title]="g.reason ?? ''"><span class="small">given by </span>{{ g.granted_by ?? '—' | displayText: 40 }}</div>
                <div class="acts">
                    @if (!isNas(g) && person(g)?.active) { <button type="button" class="btn sm" (click)="openChange(g)">Change</button> }
                    <button type="button" class="btn sm danger" (click)="dialog.set({ kind: 'remove', g, error: '', busy: false })">Remove</button>
                </div>
              </div>
            }
            @if (onlyYou()) {
              <div class="nobody"><span class="sq"><rea-icon name="people" [size]="24" /></span><h2>Only you can use {{ name() | displayText: 40 }}</h2>
                <p class="muted">{{ canGive() ? 'Give somebody access and choose what they may do. You can take it back at any time.' : 'There is nobody else on this Hub yet.' }}</p></div>
            }
          </section>
          <div class="notes">
            <div class="card note"><rea-icon name="shield" [size]="17" /><span><b>The machine has the last word</b>What is switched off on {{ name() | displayText: 40 }} itself stays off, whatever is given here.</span></div>
            @if (shared()) { <div class="card note attn"><rea-icon name="people" [size]="17" /><span><b>One client on this machine</b>Programs here share one account. So only people of the same client can be given access.</span></div> }
            <div class="card note"><rea-icon name="check" [size]="17" /><span><b>Taking access away works at once</b>Open terminals and pages close within 5 seconds. Programs keep running.</span></div>
          </div>
        }
      </div>
    </div>

    @if (dialog(); as d) {
      <div class="dialog-backdrop" [class.tall]="d.kind === 'give'" (click)="dialog.set(null)">
        <div class="dialog" [class.wide]="d.kind === 'give'" role="dialog" [attr.aria-label]="title(d)" (click)="$event.stopPropagation()" (keydown.escape)="dialog.set(null)">
          <h3>{{ title(d) }}</h3>
          @switch (d.kind) {
            @case ('give') {
              @if (!d.old) {
                <div class="two"><label class="field"><span>Who</span>
                  <select [value]="d.who" (change)="pickPerson($any($event.target).value)" aria-label="Who">
                    @for (p of freeFor(d.where); track p.member_id) { <option [value]="p.member_id" [selected]="p.member_id === d.who">{{ p.name | displayText: 40 }}{{ p.you ? ' (you)' : '' }} · {{ role(p) }}@if (p.clients?.length) { · {{ p.clients!.join(', ') | displayText: 60 }} }</option> }
                  </select></label>
                @if (groups().length) {
                  <label class="field"><span>Where</span>
                    <select [value]="d.where ?? ''" (change)="pickWhere($any($event.target).value)" aria-label="Where"><option value="" [selected]="!d.where" [disabled]="!freeFor(null).length">Only this machine</option>
                      @for (g of groups(); track g.group_id) { <option [value]="g.group_id" [selected]="g.group_id === d.where" [disabled]="!freeFor(g.group_id).length">The group {{ g.name | displayText: 40 }}</option> }</select></label>
                }</div>
              }
              @if (d.where) { <div class="notice-box attn">{{ groupText(d.where) }}</div> }
              <div><div class="lab">Start from</div>
                <div class="pick">@for (p of presets; track p.label) { <button type="button" class="btn sm" [class.on]="same(d.caps, p.caps)" [attr.aria-pressed]="same(d.caps, p.caps)" [disabled]="onlyLooks(d) && p.caps.length > 1" (click)="edit({ caps: p.caps, error: '' })">{{ p.label }}</button> }</div></div>
              <div class="cols">
                @for (col of columns; track $index) {
                  <div>@for (g of col; track g.title) {
                    <fieldset><legend><rea-icon [name]="g.icon" [size]="15" />{{ g.title }}</legend>
                      @for (c of g.caps; track c.id) {
                        <label class="cap" [class.no]="onlyLooks(d) && c.id !== 'view'"><input type="checkbox" [checked]="d.caps.includes(c.id)" [disabled]="onlyLooks(d) && c.id !== 'view'" (change)="tick(c.id, $any($event.target).checked)" />
                          <span>{{ c.label }}@if (c.hint) { <span class="hint">{{ c.hint }}</span> }</span></label>
                      }</fieldset>
                  }</div>
                }
              </div>
              @if (onlyLooks(d)) { <p class="hint">A Viewer can only look.</p> }
              <div class="two"><div><div class="lab">Until</div>
                <div class="pick">
                  <button type="button" class="btn sm" [class.on]="d.until === 'none'" [attr.aria-pressed]="d.until === 'none'" (click)="edit({ until: 'none' })">No end</button>
                  <button type="button" class="btn sm" [class.on]="d.until === 'evening'" [attr.aria-pressed]="d.until === 'evening'" (click)="edit({ until: 'evening' })">{{ evening().label }}</button>
                  <button type="button" class="btn sm" [class.on]="d.until === 'day'" [attr.aria-pressed]="d.until === 'day'" (click)="edit({ until: 'day' })">Pick a day</button>
                  @if (d.until === 'day') { <input type="datetime-local" [value]="d.day" (input)="edit({ day: $any($event.target).value })" aria-label="Until when" /> }
                </div></div>
              <label class="field"><span>Why (kept in the audit log)</span><input [value]="d.reason" (input)="edit({ reason: $any($event.target).value })" maxlength="200" autocomplete="off" aria-label="Why" /></label></div>
              @if (d.error) { <div class="notice-box attn" role="alert">{{ d.error }}</div> }
              <div class="sum"><rea-icon name="shield" [size]="17" /><span>{{ nameOf(d.who) | displayText: 40 }} can <b>{{ sentence(d.caps) }}</b> {{ d.where ? 'on these machines' : 'here' }}{{ untilText(d) }}. Your password is asked next.</span></div>
              <div class="actions"><button type="button" class="btn" (click)="dialog.set(null)">Cancel</button>
                <button type="button" class="btn primary" [disabled]="!d.caps.length || !d.who || d.busy || (d.until === 'day' && !d.day)" (click)="give()">{{ d.old ? 'Save' : 'Give access' }}</button></div>
            }
            @case ('remove') {
              @if (person(d.g)?.you) { <p>You can no longer use {{ name() | displayText: 40 }} until you give yourself access again. Your open terminals close within 5 seconds.</p> }
              @else { <p>{{ personName(d.g) | displayText: 40 }} can no longer use {{ name() | displayText: 40 }}. Their open terminals close within 5 seconds.</p> }
              @if (d.g.group_id) { <div class="notice-box attn">This access was given on the group {{ d.g.group | displayText: 40 }}. It ends on every machine of the group.</div> }
              <div class="notice-box">The programs keep running. End them yourself if they should stop.</div>
              <p class="hint">What was done here stays in the audit log.</p>
              @if (d.error) { <div class="notice-box attn" role="alert">{{ d.error }}</div> }
              <div class="actions"><button type="button" class="btn" (click)="dialog.set(null)">Cancel</button><button type="button" class="btn danger-fill" [disabled]="d.busy" (click)="remove(d)">Take access away</button></div>
            }
            @case ('client') {
              <div class="notice-box attn" role="alert">Programs on {{ name() | displayText: 40 }} run under one account, so people on it could reach each other's work. It is used by people of another client{{ clientsOf(d.who) }}.</div>
              <p>Use another machine for this person, or take the other access away first.</p>
              @if (limited().length) { <div class="chips"><span class="hint">Now here:</span>@for (p of limited(); track p.member_id) { <span class="chip">{{ p.name | displayText: 40 }} · {{ p.clients!.join(', ') | displayText: 60 }}</span> }</div> }
              <div class="actions"><button type="button" class="btn" (click)="dialog.set(null)">Close</button><a class="btn" routerLink="/machines">Show other machines</a></div>
            }
          }
        </div>
      </div>
    }
  `,
})
export class AccessPage {
  private hub = inject(HubApi);
  private notices = inject(Notices);
  private sync = inject(SyncService);
  private params = toSignal(inject(ActivatedRoute).paramMap, { requireSync: true });
  protected id = computed(() => this.params().get('machineId') ?? '');
  protected machine = computed(() => this.sync.machineById().get(this.id()));
  protected name = computed(() => this.machine()?.display_name ?? 'this machine');
  /** OC-16: the Hub runs or reaches it itself, with one account for everybody. */
  protected shared = computed(() => ['hub-core', 'hub-ssh'].includes(this.machine()?.route ?? ''));
  protected access = signal<Access | null>(null);
  protected error = signal('');
  protected dialog = signal<ADialog | null>(null);
  protected free = computed(() => (this.access() ? candidates(this.access()!) : []));
  /** The groups this machine is in. */
  protected groups = signal<MachineGroup[]>([]);
  protected canGive = computed(() => this.free().length > 0 || this.groups().some((g) => this.freeFor(g.group_id).length > 0));
  protected onlyYou = computed(() => this.access()?.grants.every((g) => this.person(g)?.you) ?? false);
  /** The people here who are limited to a client. */
  protected limited = computed(() => this.access()?.people.filter((p) => p.clients?.length && this.access()!.grants.some((g) => g.member_id === p.member_id)) ?? []);
  protected presets = PRESETS;
  protected columns = [GROUPS.slice(0, 1), GROUPS.slice(1)];
  protected chips = chips;
  protected sentence = sentence;
  protected same = samePermissions;
  protected isNas = isNas;
  protected roleLabel = roleLabel;
  protected routeName = routeName;
  protected dot = machineDot;

  constructor() {
    effect(() => {
      this.id();
      untracked(() => {
        this.access.set(null);
        this.dialog.set(null);
        void this.load();
      });
    });
  }

  protected async load() {
    const id = this.id();
    this.error.set('');
    try {
      const a = await this.hub.access(id);
      if (id === this.id()) this.access.set(a);
      // Without them the page still works for this machine alone.
      const l = a.managed ? await this.hub.labels().catch(() => null) : null;
      if (id === this.id()) this.groups.set(l?.groups.filter((g) => g.machines.includes(id)) ?? []);
    } catch (e) {
      if (id !== this.id()) return;
      const err = e as ApiError;
      this.error.set(err.code === 'not_permitted' ? 'Only an Owner or Administrator sees who may use a machine.' : err.unavailable ? 'This Hub does not offer access lists yet.' : errorText(e));
    }
  }

  protected evening() {
    return evening(new Date());
  }

  protected person(g: Grant): Person | undefined {
    return this.access()?.people.find((p) => p.member_id === g.member_id);
  }

  protected personName(g: Grant) {
    return this.person(g)?.name ?? '?';
  }

  protected nameOf(member: string) {
    return this.access()?.people.find((p) => p.member_id === member)?.name ?? '?';
  }

  protected role(p: Person) {
    return ROLES[p.role] ?? p.role;
  }

  protected roleOf(g: Grant) {
    const p = this.person(g);
    return p ? this.role(p) : '';
  }

  protected color(g: Grant) {
    return COLORS[Math.max(0, this.access()!.people.findIndex((p) => p.member_id === g.member_id)) % COLORS.length];
  }

  protected clientsOf(member: string) {
    const c = this.access()?.people.find((p) => p.member_id === member)?.clients;
    return c?.length ? displayText(`; ${this.nameOf(member)} belongs to ${c.join(', ')}`, 120) : '';
  }

  protected when(ms: number) {
    const d = new Date(ms);
    const time = d.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
    const now = new Date();
    const year = d.getFullYear() === now.getFullYear() ? undefined : 'numeric';
    return d.toDateString() === now.toDateString() ? `today ${time}` : `${d.toLocaleDateString([], { day: 'numeric', month: 'short', year })}, ${time}`;
  }

  protected title(d: ADialog): string {
    const m = displayText(this.name(), 40);
    if (d.kind === 'give') return d.old ? `Change the access of ${displayText(this.nameOf(d.who), 40)} to ${m}` : `Give access to ${m}`;
    if (d.kind === 'client') return `${displayText(this.nameOf(d.who), 40)} cannot be given access here`;
    return this.person(d.g)?.you ? 'Take your own access away?' : `Take the access of ${displayText(this.personName(d.g), 40)} away?`;
  }

  protected onlyLooks(d: GiveDialog) {
    return this.access()?.people.find((p) => p.member_id === d.who)?.role === 'viewer';
  }

  protected freeFor(group: string | null) {
    return this.access() ? candidates(this.access()!, group) : [];
  }

  protected groupText(id: string) {
    const n = this.groups().find((g) => g.group_id === id)?.machines.length ?? 0;
    return `This opens ${n === 1 ? 'the one machine' : `all ${n} machines`} of the group, and every machine that is added to it later.`;
  }

  protected pickWhere(value: string) {
    const where = value || null;
    this.edit((d) => {
      const free = this.freeFor(where);
      const who = free.some((p) => p.member_id === d.who) ? d.who : (free[0]?.member_id ?? '');
      return { where, who, error: '', caps: this.onlyLooks({ ...d, who }) ? ['view'] : d.caps };
    });
  }

  protected openGive() {
    const where = this.free().length ? null : (this.groups().find((g) => this.freeFor(g.group_id).length)?.group_id ?? null);
    const p = this.freeFor(where)[0];
    if (p) this.dialog.set({ kind: 'give', who: p.member_id, where, old: null, caps: ['view'], until: 'none', day: '', reason: '', error: '', busy: false });
  }

  protected openChange(g: Grant) {
    this.dialog.set({ kind: 'give', who: g.member_id, where: g.group_id, old: g, caps: g.capabilities, until: g.expires_at ? 'day' : 'none', day: g.expires_at ? localInput(g.expires_at) : '', reason: g.reason ?? '', error: '', busy: false });
  }

  /** Changes the open dialog as it is now. Never from what the template drew: a second click can come before the next drawing, and
   *  would bring back what the first one changed (an end that was just chosen, for one). */
  protected edit(part: Partial<Omit<GiveDialog, 'kind'>> | ((d: GiveDialog) => Partial<GiveDialog>)) {
    this.dialog.update((d) => (d?.kind === 'give' ? { ...d, ...(typeof part === 'function' ? part(d) : part) } : d));
  }

  protected pickPerson(who: string) {
    this.edit((d) => ({ who, error: '', caps: this.onlyLooks({ ...d, who }) ? ['view'] : d.caps }));
  }

  protected tick(id: string, on: boolean) {
    this.edit((d) => ({ caps: toggled(d.caps, id, on), error: '' }));
  }

  private end(d: GiveDialog): number | null {
    return d.until === 'none' ? null : d.until === 'evening' ? this.evening().at : d.day ? new Date(d.day).getTime() : null;
  }

  protected untilText(d: GiveDialog) {
    const t = this.end(d);
    return t ? `, until ${this.when(t)}` : '';
  }

  protected async give() {
    const d = this.dialog();
    if (d?.kind !== 'give' || d.busy) return;
    const expires_at = this.end(d);
    if (expires_at !== null && expires_at <= Date.now()) return this.dialog.set({ ...d, error: 'This time is over already. Choose a later one.' });
    this.dialog.set({ ...d, busy: true, error: '' });
    try {
      await this.hub.giveAccess(this.id(), { member_id: d.who, capabilities: d.caps, expires_at, reason: d.reason.trim(), replaces: d.old ? [d.old.grant_id] : [], group_id: d.where });
      this.dialog.set(null);
      this.notices.show(`${displayText(this.nameOf(d.who), 40)} can ${sentence(d.caps)} on ${displayText(this.name(), 40)}.`, 'ok');
      await this.load();
    } catch (e) {
      const code = (e as ApiError).code;
      if (code === 'other_client') return this.dialog.set({ kind: 'client', who: d.who });
      if (code === 'grants_changed') {
        // Somebody else was faster: what they did is shown, not overwritten.
        this.dialog.set(null);
        this.notices.show('Not saved: this access was changed meanwhile. Look at the list and try again.', 'warn');
        return this.load();
      }
      this.dialog.set({ ...d, busy: false, error: errorText(e) });
    }
  }

  protected async remove(d: Extract<ADialog, { kind: 'remove' }>) {
    this.dialog.set({ ...d, busy: true, error: '' });
    try {
      await this.hub.removeAccess(this.id(), d.g.grant_id);
    } catch (e) {
      // Gone already is what was wanted.
      if ((e as ApiError).code !== 'not_found') return this.dialog.set({ ...d, busy: false, error: errorText(e) });
    }
    this.dialog.set(null);
    this.notices.show('Access taken away.', 'ok');
    await this.load();
  }
}
