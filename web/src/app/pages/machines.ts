import { NgTemplateOutlet } from '@angular/common';
import { ChangeDetectionStrategy, Component, OnDestroy, computed, effect, inject, signal, untracked } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { ApiError } from '../core/api';
import { DisplayTextPipe, ago, displayText } from '../core/display';
import { HubApi } from '../core/hub';
import { newOpId } from '../core/ids';
import { Notices, errorText } from '../core/notices';
import { SyncService } from '../core/sync';
import { hostKeyCells, keyTypeLabel } from '../core/hostkey';
import { ImportItemBody, addedNotice, changedCandidates, importItem } from '../core/machine-import';
import { connectorCommand, isAgent, machineDot, roleLabel, routeName, routeText } from '../core/terms';
import { Labels, MachineFilter, MachineGroup, FAVOURITES, NO_FILTER, NO_LABELS, favourites, filtered, needsAttention, shownMachines, tagCounts, typedTags } from '../core/labels';
import { HostKeyPreview, ImportAction, ImportCandidate, ImportPreview, Machine, MergePreview, ReviewPreview } from '../core/wire';
import { WorkspaceStore } from '../core/workspace-store';
import { Icon } from '../ui/icon';
import { machineIcon } from '../ui/space-tree';
import { ChipStatus, StatusChip } from '../ui/status-chip';

const CAPS: [string, string][] = [
  ['view', 'View'],
  ['layout_edit', 'Edit layout'],
  ['control', 'Control'],
  ['start', 'Start programs'],
  ['end', 'End terminals'],
  ['files', 'Files'],
  ['git', 'Git'],
  ['agent_answer', 'Answer agents'],
];

/** A host key check of one target: not asked, under way, shown, or failed (its message). */
type KeyState = { state: 'none' } | { state: 'checking' } | { state: 'shown'; key: HostKeyPreview } | { state: 'failed'; error: string };

/** What the owner picked for one import candidate (`later`: not in this commit). */
type Pick = ImportAction | 'later';

type MDialog =
  | { kind: 'rename'; m: Machine; name: string; error: string }
  | { kind: 'review'; m: Machine; preview: ReviewPreview | null; note: string }
  | { kind: 'rebind'; m: Machine; coreId: string; note: string; error: string }
  | { kind: 'merge'; m: Machine; into: string; preview: MergePreview | null; note: string }
  | { kind: 'forget'; m: Machine; error: string }
  | { kind: 'group'; g: MachineGroup | null; name: string; members: string[]; removing: boolean; error: string; busy: boolean }
  | { kind: 'tags'; m: Machine; text: string; was: string[]; error: string }
  | { kind: 'add'; target: string; name: string; key: KeyState; confirmed: boolean; error: string; busy: boolean }
  | {
      kind: 'import';
      preview: ImportPreview | null;
      note: string;
      picks: Record<string, Pick>;
      keys: Record<string, KeyState>;
      confirmed: Record<string, boolean>;
      errors: Record<string, string>;
      error: string;
      busy: boolean;
    };

/** The key shown for a check, if one is. */
function shownKey(k: KeyState | undefined): HostKeyPreview | null {
  return k?.state === 'shown' ? k.key : null;
}

/**
 * Machines (contract PAGES MachinesPage; FigCraft "Mobile · Machines"): every machine with its
 * route, owner device, roots, capabilities, lease enforcement and versions; review, import,
 * merge, rebind, rename, forget, and adding an SSH machine on the Hub. Routes that later slices
 * add (S13) sit behind HubApi; a Hub without them says so instead of pretending.
 */
@Component({
  selector: 'rea-machines',
  imports: [FormsModule, NgTemplateOutlet, RouterLink, DisplayTextPipe, Icon, StatusChip],
  changeDetection: ChangeDetectionStrategy.OnPush,
  styles: [
    `
      .page-inner { max-width: 1240px; gap: 16px; }
      .crumb { display: flex; align-items: center; gap: 8px; color: var(--muted); font-size: 13px; }
      .tiles { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 10px; }
      .tiles button { text-align: left; padding: 12px 14px; color: var(--muted); font-size: 12.5px; line-height: 1.35; }
      .tiles button:hover, .tiles button.on { border-color: var(--accent); }
      .tiles b { display: block; font-size: 20px; color: var(--text); }
      .tiles .ok b { color: var(--ok-text); }
      .tiles .attn b { color: var(--attn-text); }
      .bar { display: flex; flex-wrap: wrap; gap: 8px; }
      .bar input { flex: 1 1 220px; max-width: 320px; }
      .bar select { padding: 0 8px; max-width: 190px; }
      .bar input, .bar select, .bar .btn { height: 34px; font-size: 13px; }
      .bar .btn.on { border-color: var(--accent); background: var(--accent-bg); color: var(--accent-text); }
      .cols { display: grid; grid-template-columns: minmax(0, 1fr) 260px; gap: 16px; align-items: start; }
      .cols.one { grid-template-columns: minmax(0, 1fr); }
      .rows { overflow: hidden; }
      .r { display: grid; grid-template-columns: 34px minmax(150px, 1.3fr) 150px 150px minmax(110px, 1fr) 80px auto; gap: 10px; align-items: center; padding: 9px 14px 9px 8px; border-top: 1px solid var(--line); font-size: 13px; }
      .r:first-child { border-top: 0; }
      .r.th { color: var(--muted); font-size: 12px; }
      .r.need { background: var(--attn-bg); }
      .r .who a { color: var(--text); font: 600 13.5px var(--mono); overflow-wrap: anywhere; }
      .r .who a:hover { color: var(--accent); }
      .r .who .hint { display: block; }
      .star { color: var(--off); }
      .star.on { color: var(--attn); }
      .star.on { --icon-fill: currentColor; }
      .lbl { display: flex; flex-wrap: wrap; gap: 5px; }
      .lbl .chip { height: 21px; font-size: 11.5px; border-radius: 6px; padding: 0 7px; }
      button.chip { background: none; }
      button.chip.accent { background: var(--accent-bg); }
      .lbl .tag { color: var(--muted); font-size: 12px; }
      .mode { display: inline-flex; align-items: center; height: 22px; border-radius: 6px; border: 1px solid var(--line2); font-size: 11.5px; overflow: hidden; white-space: nowrap; }
      .mode b { padding: 0 6px; height: 100%; display: inline-flex; align-items: center; border-right: 1px solid var(--line2); font-family: var(--mono); }
      .mode span { padding: 0 7px; }
      .mode.a { background: var(--accent-bg); color: var(--accent-text); }
      .mode.c { background: var(--ok-bg); color: var(--ok-text); border-color: var(--ok-line); }
      .side { display: flex; flex-direction: column; gap: 14px; }
      .side section { padding: 14px 16px; }
      .side h2 { font-size: 14px; }
      .side .gr { display: flex; align-items: center; width: 100%; gap: 8px; padding: 8px 0; border: 0; border-top: 1px solid var(--line); background: none; font-size: 13px; text-align: left; }
      .side .gr:hover b { color: var(--accent); }
      .side .gr b { flex: 1; font-weight: 500; overflow-wrap: anywhere; }
      .pickm { max-height: 40vh; overflow: auto; display: flex; flex-direction: column; border: 1px solid var(--line-card); border-radius: 10px; padding: 6px 12px; }
      .pickm label { display: flex; align-items: center; gap: 10px; min-height: 34px; font-size: 13.5px; }
      /* A finger needs 44 px. */
      @media (max-width: 760px), (pointer: coarse) { .r .who a, .crumb a, .side .gr, .side button.chip, .pickm label { min-height: 44px; display: inline-flex; align-items: center; } .side .gr, .pickm label { display: flex; } .side button.chip { min-width: 44px; } }
      @media (max-width: 1000px) { .cols { grid-template-columns: minmax(0, 1fr); } }
      @media (max-width: 760px) {
        .r { grid-template-columns: 44px minmax(0, 1fr) auto; }
        .r.th { display: none; }
        .r .st { grid-column: 3; grid-row: 1; }
        .r .md, .r .lbl, .r .seen, .r .go { grid-column: 2 / -1; }
        .r .lbl:empty, .r .go:empty { display: none; }
        .bar input, .bar select, .bar .btn { height: 44px; }
        .bar input { max-width: none; flex-basis: 100%; }
      }
      .m { padding: 16px; display: flex; flex-direction: column; gap: 12px; }
      .m.attn { border-color: var(--attn-line); }
      .mrow { display: flex; align-items: center; gap: 10px; }
      .ic { width: 36px; height: 36px; border-radius: 9px; background: var(--control); color: var(--text2); display: inline-flex; align-items: center; justify-content: center; flex: 0 0 auto; }
      .nm { flex: 1 1 auto; min-width: 0; }
      .nm b { display: block; font-weight: 600; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
      .nm span { display: block; font-size: 12.5px; color: var(--muted); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
      .caps { display: flex; flex-wrap: wrap; gap: 6px; }
      .caps .chip { height: 22px; font-size: 11.5px; }
      .acts { display: flex; flex-wrap: wrap; gap: 8px; }
      .honest { font-size: 13px; color: var(--attn-text); }
      .foot { color: var(--muted); font-size: 12.5px; }
      table.list td.mono { font-size: 12px; }
      .cand { display: flex; flex-direction: column; gap: 8px; padding: 10px 12px; border: 1px solid var(--line-card); border-radius: 10px; }
      .hk { display: flex; flex-direction: column; gap: 8px; }
      .hk .fpr { width: 236px; font-size: 17px; }
      .hk .fpr span { height: 40px; }
      .hk .full { font: 500 12px var(--mono); overflow-wrap: anywhere; color: var(--text2); }
      .tick { display: flex; align-items: center; gap: 10px; min-height: 44px; padding: 0 12px; border-radius: 10px; border: 1px solid var(--line2); background: var(--app); }
      .tick.on { border-color: var(--accent); background: var(--accent-bg); color: var(--accent-text); }
      .tick.off { opacity: .6; }
      ul.plain { margin: 0; padding-left: 18px; display: flex; flex-direction: column; gap: 4px; }
    `,
  ],
  template: `
    <div class="page">
      <div class="page-inner">
        @if (selected()) {
          <nav class="crumb" aria-label="Where you are"><a routerLink="/machines">Machines</a><span aria-hidden="true">›</span><span>{{ current()?.display_name ?? 'Unknown machine' | displayText: 40 }}</span></nav>
          @if (current(); as m) {
            <div class="page-title"><h1 class="grow">{{ m.display_name | displayText: 40 }}</h1>
              <button type="button" class="btn outline" [attr.aria-pressed]="isFav(m)" (click)="star(m)"><span class="star" [class.on]="isFav(m)"><rea-icon name="star" [size]="15" /></span>{{ isFav(m) ? 'Favourite' : 'Add to favourites' }}</button></div>
            <article class="card m" [class.attn]="dot(m) === 'warn'" [attr.aria-label]="m.display_name">
              <div class="mrow">
                <span class="ic"><rea-icon [name]="icon(m)" /></span>
                <span class="nm"><b>{{ m.display_name | displayText: 40 }}</b><span>{{ roleLabel(m) }} · {{ routeName(m) }}@if (m.hostname) { · {{ m.hostname | displayText: 40 }} }</span></span>
                <span class="chip" [class]="'chip ' + chipTone(m)"><span class="dot" [class]="'dot ' + dot(m)"></span>{{ stateLabel(m) }}</span>
              </div>
              @if (routeText(m); as rt) { <div class="honest">{{ rt }}@if (m.why && m.state !== 'unreachable') { · {{ m.why | displayText: 80 }} }</div> }
              <dl class="facts">
                <dt>Last seen</dt><dd>{{ m.state === 'online' ? 'now' : ago(m.last_seen) }}@if (rtt(m); as r) { · {{ r }} ms }</dd>
                <dt>Spaces</dt><dd>{{ spaces(m) }} · {{ agents(m) }} agent{{ agents(m) === 1 ? '' : 's' }} running</dd>
                @if (m.owner_device) { <dt>Owner device</dt><dd>{{ deviceName(m.owner_device) | displayText: 40 }}</dd> }
                <dt>Control</dt><dd>{{ m.lease_enforced ? 'Enforced: one device at a time' : 'Shared input: its desktop does not enforce control' }}</dd>
                <dt>Versions</dt><dd class="mono">{{ versions(m) }}</dd>
                @if (m.roots.length) { <dt>Folders</dt><dd>@for (r of m.roots; track r.id) { <span class="mono">{{ r.label | displayText: 60 }}</span>@if (!$last) {, } }</dd> }
                @if (m.core_id) { <dt>Core id</dt><dd class="mono">{{ m.core_id.slice(0, 12) }}…</dd> }
              </dl>
              @if (groupsOf(m).length || tagsOf(m).length) {
                <div class="lbl" aria-label="Groups and tags">@for (g of groupsOf(m); track g) { <span class="chip">{{ g | displayText: 40 }}</span> } @for (t of tagsOf(m); track t) { <span class="tag">#{{ t }}</span> }</div>
              }
              @if (m.route === 'connector') {
                <div class="caps" aria-label="What this desktop allows from the web">
                  @for (c of caps; track c[0]) { <span class="chip" [class.ok]="m.capabilities[c[0]] === true">{{ m.capabilities[c[0]] === true ? '' : 'No ' }}{{ c[1] }}</span> }
                </div>
              }
              <div class="acts">
                @if (m.state === 'pending_review') { <button type="button" class="btn attn" (click)="openReview(m)">Review…</button> }
                @if (m.state === 'identity_conflict') { <button type="button" class="btn attn" (click)="openRebind(m)">Rebind…</button> }
                <a class="btn sm" [routerLink]="['/spaces']">Spaces</a>
                <a class="btn sm" [routerLink]="['/machines', m.machine_id, 'access']">Access</a>
                @if (labels().managed) { <button type="button" class="btn sm" (click)="openTags(m)">Tags…</button> }
                @if (m.route === 'hub-ssh' && m.state !== 'online') { <button type="button" class="btn sm" (click)="reconnect(m)">Reconnect</button> }
                <button type="button" class="btn sm" (click)="dialog.set({ kind: 'rename', m, name: m.display_name, error: '' })">Rename</button>
                @if (others(m).length) { <button type="button" class="btn sm" (click)="openMerge(m)">Merge…</button> }
                @if (m.route !== 'hub-core') { <button type="button" class="btn danger sm" (click)="dialog.set({ kind: 'forget', m, error: '' })">Forget…</button> }
              </div>
            </article>
          } @else {
            <div class="card empty">This machine is not in your list. It may have been forgotten, or you may not see it. <a routerLink="/machines">All machines</a></div>
          }
        } @else {
          <div class="page-title">
            <div class="grow"><h1>Machines</h1>
              <p class="muted" style="margin-top:6px">{{ online() }} online · {{ sync.machines().length }} in all · Hub {{ sync.hub()?.name | displayText: 40 }}</p></div>
            <rea-status-chip [status]="chip()" />
            <button type="button" class="btn" (click)="openImport()">Import from desktops…</button>
            <button type="button" class="btn primary" (click)="dialog.set({ kind: 'add', target: '', name: '', key: { state: 'none' }, confirmed: false, error: '', busy: false })"><rea-icon name="plus" [size]="14" />Add SSH machine</button>
          </div>

          <div class="tiles">
            <button type="button" class="card ok" [class.on]="filter().state === 'online'" [attr.aria-pressed]="filter().state === 'online'" (click)="toggleState('online')"><b>{{ online() }}</b>online</button>
            <button type="button" class="card" [class.on]="filter().state === 'offline'" [attr.aria-pressed]="filter().state === 'offline'" (click)="toggleState('offline')"><b>{{ sync.machines().length - online() - attention() }}</b>not online</button>
            <button type="button" class="card" [class.attn]="attention() > 0" [class.on]="filter().state === 'attention'" [attr.aria-pressed]="filter().state === 'attention'" (click)="toggleState('attention')"><b>{{ attention() }}</b>{{ attention() === 1 ? 'needs you' : 'need you' }}</button>
          </div>

          <div class="bar" role="search">
            <input type="search" [value]="filter().text" (input)="set({ text: $any($event.target).value })" placeholder="Filter by name, tag, system" aria-label="Filter machines" />
            @if (labels().groups.length) {
              <select [value]="filter().group" (change)="set({ group: $any($event.target).value })" aria-label="Group"><option value="">Every group</option>@for (g of labels().groups; track g.group_id) { <option [value]="g.group_id" [selected]="g.group_id === filter().group">{{ g.name | displayText: 40 }}</option> }</select>
            }
            @if (tags().length) {
              <select [value]="filter().tag" (change)="set({ tag: $any($event.target).value })" aria-label="Tag"><option value="">Every tag</option>@for (t of tags(); track t[0]) { <option [value]="t[0]" [selected]="t[0] === filter().tag">#{{ t[0] }}</option> }</select>
            }
            <button type="button" class="btn sm" [class.on]="filter().favourites" [attr.aria-pressed]="filter().favourites" (click)="set({ favourites: !filter().favourites })"><rea-icon name="star" [size]="14" />Favourites</button>
            @if (isFiltered()) { <button type="button" class="btn ghost sm" (click)="filter.set(none)">Clear</button> }
          </div>

          <div class="cols" [class.one]="!labels().managed">
            <div class="card rows">
              @if (shown().length) { <div class="r th" aria-hidden="true"><span></span><span>Machine</span><span>Reached by</span><span>State</span><span>{{ labels().managed ? 'Groups · tags' : '' }}</span><span>Last seen</span><span></span></div> }
              @for (m of shown(); track m.machine_id) {
                <article class="r" [class.need]="needs(m)" [attr.aria-label]="m.display_name">
                  <button type="button" class="icon-btn star" [class.on]="isFav(m)" [attr.aria-pressed]="isFav(m)" [attr.aria-label]="'Favourite: ' + m.display_name" (click)="star(m)"><rea-icon name="star" [size]="15" /></button>
                  <span class="who"><a [routerLink]="['/machines', m.machine_id]">{{ m.display_name | displayText: 40 }}</a><span class="hint">{{ system(m) }}</span></span>
                  <span class="md"><span class="mode" [class]="'mode ' + mode(m)[0].toLowerCase()"><b>{{ mode(m)[0] }}</b><span>{{ mode(m)[1] }}</span></span></span>
                  <span class="st"><span class="chip" [class]="'chip ' + chipTone(m)"><span class="dot" [class]="'dot ' + dot(m)"></span>{{ stateLabel(m) }}</span></span>
                  <span class="lbl">@for (g of groupsOf(m); track g) { <span class="chip">{{ g | displayText: 40 }}</span> } @for (t of tagsOf(m); track t) { <span class="tag">#{{ t }}</span> }</span>
                  <span class="seen muted">{{ m.state === 'online' ? 'now' : ago(m.last_seen) }}</span>
                  <span class="go">@if (m.state === 'pending_review') { <button type="button" class="btn attn sm" (click)="openReview(m)">Review…</button> }
                    @if (m.state === 'identity_conflict') { <button type="button" class="btn attn sm" (click)="openRebind(m)">Rebind…</button> }</span>
                </article>
              } @empty {
                @if (sync.machines().length) { <div class="empty">No machine fits this filter. <button type="button" class="btn sm" (click)="filter.set(none)">Show all</button></div> }
                @else { <div class="empty">No machines yet. The Hub's own core appears once it is reachable. <a routerLink="/pair">Pair a desktop</a> or add an SSH machine.</div> }
              }
            </div>
            @if (labels().managed) {
              <aside class="side">
                <section class="card" aria-label="Groups"><div class="row"><h2 class="grow">Groups</h2><button type="button" class="btn ghost sm" (click)="openGroup(null)">New group</button></div>
                  @for (g of labels().groups; track g.group_id) { <button type="button" class="gr" (click)="openGroup(g)"><b>{{ g.name | displayText: 40 }}</b><span class="muted">{{ g.machines.length }} machine{{ g.machines.length === 1 ? '' : 's' }}</span></button> }
                  @empty { <p class="hint">Machines under one name, to find them together.</p> }</section>
                @if (tags().length) {
                  <section class="card" aria-label="Tags"><h2 style="margin-bottom:10px">Tags</h2><div class="lbl">@for (t of tags(); track t[0]) { <button type="button" class="chip" [class.accent]="filter().tag === t[0]" (click)="set({ tag: filter().tag === t[0] ? '' : t[0] })">#{{ t[0] }} {{ t[1] }}</button> }</div></section>
                }
              </aside>
            }
          </div>
        }
        <p class="foot">Paired desktops only dial out to the Hub; nothing on them listens for connections. Terminals keep running when this page is closed.</p>
      </div>
    </div>

    @if (dialog(); as d) {
      <div class="dialog-backdrop" (click)="dialog.set(null)">
        <div class="dialog" role="dialog" [attr.aria-label]="title(d)" (click)="$event.stopPropagation()">
          <h3>{{ title(d) }}</h3>
          @switch (d.kind) {
            @case ('rename') {
              <label class="field"><span>Name</span><input [(ngModel)]="d.name" maxlength="64" aria-label="Machine name" /></label>
              @if (d.error) { <div class="notice-box attn" role="alert">{{ d.error }}</div> }
              <div class="actions"><button type="button" class="btn" (click)="dialog.set(null)">Cancel</button><button type="button" class="btn primary" (click)="rename(d)">Save</button></div>
            }
            @case ('review') {
              <p class="hint">{{ d.m.display_name | displayText: 40 }} waits for your review before the Hub shows its spaces and routes to it. Accepting changes nothing on the machine.</p>
              @if (d.preview; as p) {
                <dl class="facts" aria-label="What accepting brings in">
                  <dt>Spaces</dt>
                  <dd>@if (p.spaces.length) { <ul class="plain">@for (s of p.spaces.slice(0, 12); track s.space_id) { <li>{{ (s.name || 'Unnamed space') | displayText: 40 }} · {{ s.tabs }} tab{{ s.tabs === 1 ? '' : 's' }} · {{ s.terminals }} terminal{{ s.terminals === 1 ? '' : 's' }}</li> }</ul>
                      @if (p.spaces.length > 12) { <span class="hint">and {{ p.spaces.length - 12 }} more</span> } } @else { {{ p.source === 'live' ? 'None' : 'Not known' }} }</dd>
                  <dt>Live terminals</dt><dd>{{ p.source === 'live' ? p.terminals_live : 'Not known' }}</dd>
                  <dt>Possible duplicates</dt>
                  <dd>@if (p.duplicates.length) { @for (x of p.duplicates; track x.machine_id) { <div>{{ machineName(x.machine_id) | displayText: 40 }} ({{ x.reason === 'same_core_id' ? 'same core: it may be an older record of this machine' : 'same host name, another core: never merged automatically' }})</div> } } @else { None }</dd>
                  @if (p.conflicting_space_names.length) { <dt>Space names used elsewhere</dt><dd>{{ p.conflicting_space_names.join(', ') | displayText: 120 }}</dd> }
                  <dt>Shared preferences</dt>
                  <dd>@if (!p.prefs_known) { Not known (this machine does not share preferences, or did not say) }
                    @else if (!p.prefs_differences.length) { The same as the Hub }
                    @else { <ul class="plain">@for (x of p.prefs_differences; track x.key) { <li><span class="mono">{{ x.key }}</span>: here {{ prefText(x.here) | displayText: 40 }}, Hub {{ prefText(x.hub) | displayText: 40 }}</li> }</ul>
                      <span class="hint">After you accept, a key set only here goes to the Hub; one set differently on both is listed on that desktop to choose. Nothing is chosen silently.</span> }</dd>
                </dl>
                @if (p.read_only_reason) { <p class="hint">Its layout holds something this version does not understand: it shows read-only on the web.</p> }
                @if (p.note) { <p class="hint">{{ p.note | displayText: 200 }}</p> }
              }
              @if (d.note) { <p class="hint">{{ d.note }}</p> }
              <div class="actions"><button type="button" class="btn" (click)="dialog.set(null)">Later</button><button type="button" class="btn primary" (click)="accept(d.m)">Accept</button></div>
            }
            @case ('rebind') {
              @if (d.m.route === 'hub-ssh') {
                <p class="hint">Another core answers at {{ d.m.display_name | displayText: 40 }} now (its core was wiped or reinstalled). If it is the same server, rebind it: the Hub adds
                  its SSH name again on the Hub core and follows the new core. Its host key must still be the one the Hub trusts; a changed key is refused.
                  Otherwise forget it and add the server again.</p>
              } @else {
                <p class="hint">{{ d.m.display_name | displayText: 40 }} came back with another core id (a reinstalled or wiped core). If it is the same computer, enter the core id it shows
                  (desktop: Settings › Ecosystem; or <span class="mono">{{ connectorCmd(d.m.app_version) }} status</span>). Otherwise forget it and pair the new one.</p>
              }
              <label class="field"><span>New core id</span><input [ngModel]="d.coreId" (ngModelChange)="dialog.set({ kind: 'rebind', m: d.m, coreId: $event, note: '', error: d.error })" class="mono" aria-label="New core id" autocomplete="off" /></label>
              @if (d.note) { <p class="hint">{{ d.note }}</p> }
              @if (d.error) { <div class="notice-box attn" role="alert">{{ d.error }}</div> }
              <div class="actions"><button type="button" class="btn" (click)="dialog.set(null)">Cancel</button><button type="button" class="btn primary" [disabled]="!d.coreId.trim()" (click)="rebind(d)">Rebind</button></div>
            }
            @case ('merge') {
              <p class="hint">For an old record of the same machine (re-added under another name, or a desktop paired again): the machine you merge into keeps its name, route and core; this record is forgotten and its core history moves there. Nothing on either machine changes.</p>
              <label class="field"><span>Merge into</span>
                <select [(ngModel)]="d.into" (ngModelChange)="mergePreview(d)" aria-label="Merge into">
                  @for (o of others(d.m); track o.machine_id) { <option [value]="o.machine_id">{{ o.display_name | displayText: 40 }}</option> }
                </select></label>
              @if (d.preview; as p) {
                @if (p.refused; as r) { <div class="notice-box attn" role="alert">{{ r.message | displayText: 200 }}</div> }
                @else {
                  <dl class="facts" aria-label="What merging does">
                    <dt>Forgotten</dt><dd>{{ p.machine.display_name | displayText: 40 }}</dd>
                    <dt>Kept</dt><dd>{{ p.into.display_name | displayText: 40 }} ({{ routeName(p.into) }})</dd>
                    <dt>Core history moved</dt><dd class="mono">@for (c of p.cores_moved; track c) { {{ c.slice(0, 12) }}… } @empty { — }</dd>
                    @if (p.alias_removed) { <dt>Hub SSH name removed</dt><dd class="mono">{{ p.alias_removed | displayText: 40 }}</dd> }
                    @if (p.sightings_dropped || p.sightings_relinked) { <dt>Sightings</dt><dd>{{ p.sightings_dropped }} dropped · {{ p.sightings_relinked }} relinked</dd> }
                  </dl>
                }
              }
              @if (d.note) { <p class="hint">{{ d.note }}</p> }
              <div class="actions"><button type="button" class="btn" (click)="dialog.set(null)">Cancel</button><button type="button" class="btn primary" [disabled]="!d.preview?.allowed" (click)="merge(d)">Merge</button></div>
            }
            @case ('forget') {
              <div class="notice-box bad">{{ d.m.display_name | displayText: 40 }} leaves this Hub's list. Nothing on the machine changes and its terminals keep running there.
                @if (d.m.route === 'connector') { Its desktop stays paired: if it connects again, this machine comes back for your review. Revoke its device in Settings › Devices to remove it for good. }
                @if (d.m.route === 'hub-ssh') { The Hub's core forgets its SSH name. }</div>
              @if (d.error) { <div class="notice-box attn" role="alert">{{ d.error }}</div> }
              <div class="actions"><button type="button" class="btn" (click)="dialog.set(null)">Cancel</button><button type="button" class="btn danger-fill" (click)="forget(d)">Forget</button></div>
            }
            @case ('group') {
              @if (d.removing) {
                <p>The group {{ d.g!.name | displayText: 40 }} goes away. Its machines stay.</p>
                @if (d.g!.people) { <div class="notice-box attn">{{ d.g!.people }} {{ d.g!.people === 1 ? 'person has' : 'people have' }} access through it. That access ends too.</div> }
                @if (d.error) { <div class="notice-box attn" role="alert">{{ d.error }}</div> }
                <div class="actions"><button type="button" class="btn" (click)="editGroup({ removing: false })">Back</button><button type="button" class="btn danger-fill" [disabled]="d.busy" (click)="deleteGroup()">Delete group</button></div>
              } @else {
                <label class="field"><span>Name</span><input [value]="d.name" (input)="editGroup({ name: $any($event.target).value })" maxlength="40" aria-label="Group name" autocomplete="off" /></label>
                <div class="pickm" role="group" aria-label="Machines in this group">
                  @for (m of sync.machines(); track m.machine_id) { <label><input type="checkbox" [checked]="d.members.includes(m.machine_id)" (change)="tickMember(m.machine_id, $any($event.target).checked)" />{{ m.display_name | displayText: 40 }}</label> }
                </div>
                @if (d.g?.people) { <div class="notice-box attn">{{ d.g!.people }} {{ d.g!.people === 1 ? 'person has' : 'people have' }} access through this group. A machine you add is open to them at once.</div> }
                @if (d.error) { <div class="notice-box attn" role="alert">{{ d.error }}</div> }
                <div class="actions">@if (d.g) { <button type="button" class="btn danger" (click)="editGroup({ removing: true, error: '' })">Delete…</button> }<span class="spacer"></span>
                  <button type="button" class="btn" (click)="dialog.set(null)">Cancel</button><button type="button" class="btn primary" [disabled]="!d.name.trim() || d.busy" (click)="saveGroup()">{{ d.g ? 'Save' : 'Create' }}</button></div>
              }
            }
            @case ('tags') {
              <label class="field"><span>Tags, with a space between</span><input [value]="d.text" (input)="typeTags($any($event.target).value)" placeholder="prod backup" aria-label="Tags" autocomplete="off" autocapitalize="off" spellcheck="false" /></label>
              <p class="hint">To filter and search. They give nobody access.</p>
              @if (d.error) { <div class="notice-box attn" role="alert">{{ d.error }}</div> }
              <div class="actions"><button type="button" class="btn" (click)="dialog.set(null)">Cancel</button><button type="button" class="btn primary" (click)="saveTags()">Save</button></div>
            }
            @case ('add') {
              <p class="hint">The Hub's own OpenSSH reaches the machine (its config, keys and known_hosts). Check its host key, compare the fingerprint with what the machine shows (<span class="mono">ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub</span>), then confirm it.</p>
              <label class="field"><span>SSH target</span><input [ngModel]="d.target" (ngModelChange)="setTarget(d, $event)" placeholder="ssh alias, user@host or user@host:port" aria-label="SSH target" /></label>
              <label class="field"><span>Name (optional)</span><input [(ngModel)]="d.name" maxlength="32" aria-label="Name" placeholder="a-z, 0-9, . _ -" /></label>
              <div><button type="button" class="btn sm" [disabled]="!d.target.trim() || d.key.state === 'checking'" (click)="checkKey(d)">{{ d.key.state === 'checking' ? 'Reading its host key…' : 'Check host key' }}</button></div>
              <ng-container *ngTemplateOutlet="hostKeyTpl; context: { k: d.key }" />
              <label class="tick" [class.on]="d.confirmed" [class.off]="!confirmable(d.key)">
                <input type="checkbox" [checked]="d.confirmed" [disabled]="!confirmable(d.key)" (change)="setConfirmed(d, $any($event.target).checked)" aria-label="The machine shows the same fingerprint" />
                The machine shows the same fingerprint
              </label>
              @if (d.error) { <div class="notice-box attn" role="alert">{{ d.error }}</div> }
              <div class="actions"><button type="button" class="btn" (click)="dialog.set(null)">Cancel</button>
                <button type="button" class="btn primary" [disabled]="!d.target.trim() || d.busy || !(d.confirmed && confirmable(d.key))" (click)="add(d)">{{ d.busy ? 'Connecting…' : 'Add machine' }}</button></div>
            }
            @case ('import') {
              @if (d.note) { <p class="hint">{{ d.note }}</p> }
              @if (d.preview; as p) { <p class="hint">{{ p.answered }} of {{ p.asked }} online desktop{{ p.asked === 1 ? '' : 's' }} answered. Machines are matched by core id only; a host name match is a hint, never merged automatically.</p> }
              @for (c of d.preview?.candidates ?? []; track c.sighting_id) {
                <div class="cand" [attr.aria-label]="'Candidate ' + c.alias">
                  <div class="row"><b>{{ c.alias || c.host | displayText: 40 }}</b><span class="spacer"></span>
                    <span class="chip" [class.attn]="c.classification === 'possible'" [class.ok]="c.classification === 'certain'">{{ classText(c) }}</span></div>
                  <span class="hint"><span class="mono">{{ c.target | displayText: 80 }}</span> · host {{ c.host | displayText: 40 }} · listed by {{ machineName(c.seen_by) | displayText: 40 }}</span>
                  @if (c.classification === 'certain' && c.match_machine_id) { <span class="hint">The same core as {{ machineName(c.match_machine_id) | displayText: 40 }}: the same machine, seen from that desktop.</span> }
                  @if (c.classification === 'possible' && c.match_machine_id) { <span class="hint">Same host name as {{ machineName(c.match_machine_id) | displayText: 40 }}, but another core: it is a different core on that host, or that machine was reinstalled. It stays separate unless you merge it later.</span> }
                  <select [ngModel]="d.picks[c.sighting_id]" (ngModelChange)="setPick(d, c.sighting_id, $event)" aria-label="What to do">
                    <option value="later">Decide later</option>
                    @if (c.classification === 'certain' && c.match_machine_id) { <option value="link">It is {{ machineName(c.match_machine_id) | displayText: 40 }}</option> }
                    @if (c.classification !== 'certain' && c.addable) { <option value="add_to_hub">Add to the Hub</option> }
                    <option value="ignore">Ignore</option>
                  </select>
                  @if (d.picks[c.sighting_id] === 'add_to_hub') {
                    <div><button type="button" class="btn sm" [disabled]="d.keys[c.sighting_id]?.state === 'checking'" (click)="checkCandidateKey(d, c)">{{ d.keys[c.sighting_id]?.state === 'checking' ? 'Reading its host key…' : 'Check host key' }}</button></div>
                    <ng-container *ngTemplateOutlet="hostKeyTpl; context: { k: d.keys[c.sighting_id] ?? { state: 'none' } }" />
                    <label class="tick" [class.on]="d.confirmed[c.sighting_id]" [class.off]="!confirmable(d.keys[c.sighting_id])">
                      <input type="checkbox" [checked]="!!d.confirmed[c.sighting_id]" [disabled]="!confirmable(d.keys[c.sighting_id])" (change)="setCandidateConfirmed(d, c.sighting_id, $any($event.target).checked)" aria-label="The machine shows the same fingerprint" />
                      The machine shows the same fingerprint
                    </label>
                  }
                  @if (d.errors[c.sighting_id]) { <div class="notice-box attn" role="alert">{{ d.errors[c.sighting_id] | displayText: 300 }}</div> }
                </div>
              }
              @if (d.error) { <div class="notice-box attn" role="alert">{{ d.error }}</div> }
              <div class="actions"><button type="button" class="btn" (click)="dialog.set(null)">Close</button>
                <button type="button" class="btn primary" [disabled]="!picked(d) || d.busy" (click)="commitImport(d)">{{ d.busy ? 'Working…' : 'Apply' }}</button></div>
            }
          }
        </div>
      </div>
    }

    <ng-template #hostKeyTpl let-k="k">
      @if (k.state === 'shown') {
        <div class="hk" aria-label="Host key">
          <div class="hint">{{ keyType(k.key.key_type) }} host key of <span class="mono">{{ k.key.known_as | displayText: 60 }}</span></div>
          <div class="fpr" role="img" [attr.aria-label]="'Fingerprint ' + k.key.fingerprint">@for (c of cells(k.key.fingerprint); track $index) { <span>{{ c }}</span> }</div>
          <div class="full">{{ k.key.fingerprint }}</div>
          @switch (k.key.trust) {
            @case ('trusted') { <span class="hint">The Hub already trusts this key.</span> }
            @case ('unknown') { <span class="hint">New to the Hub: confirming it adds this key to the Hub's known_hosts.</span> }
            @case ('changed') { <div class="notice-box bad" role="alert">The Hub already trusts another key for this machine (@for (x of k.key.known; track x.fingerprint) {<span class="mono">{{ x.fingerprint }}</span> }). A changed host key is refused and never replaced from here.</div> }
          }
        </div>
      } @else if (k.state === 'failed') {
        <div class="notice-box attn" role="alert">{{ k.error | displayText: 300 }}</div>
      }
    </ng-template>
  `,
})
export class MachinesPage implements OnDestroy {
  protected sync = inject(SyncService);
  private store = inject(WorkspaceStore);
  private hub = inject(HubApi);
  private notices = inject(Notices);
  private route = inject(ActivatedRoute);
  private router = inject(Router);
  private params = toSignal(this.route.paramMap, { requireSync: true });
  protected selected = computed(() => this.params().get('machineId'));
  protected dialog = signal<MDialog | null>(null);
  protected now = signal(Date.now());
  private tick = setInterval(() => this.now.set(Date.now()), 15000);
  protected chip = computed<ChipStatus>(() => this.sync.state());
  protected online = computed(() => this.sync.machines().filter((m) => m.state === 'online').length);
  protected caps = CAPS;
  protected icon = machineIcon;
  protected dot = machineDot;
  protected roleLabel = roleLabel;
  protected routeName = routeName;
  protected connectorCmd = connectorCommand;
  protected routeText = routeText;

  protected labels = signal<Labels>(NO_LABELS);
  protected filter = signal<MachineFilter>(NO_FILTER);
  protected none = NO_FILTER;
  protected needs = needsAttention;
  protected current = computed(() => this.sync.machineById().get(this.selected() ?? ''));
  protected attention = computed(() => this.sync.machines().filter(needsAttention).length);
  protected fav = computed(() => favourites(this.sync.prefs().values));
  protected shown = computed(() => shownMachines(this.sync.machines(), this.labels(), this.filter(), this.fav()));
  protected tags = computed(() => tagCounts(this.labels()));
  protected isFiltered = computed(() => filtered(this.filter()));
  /** Groups and tags are not in the live connection, but a change to them gives their machines a new `rev`, which is. */
  private revs = computed(() => this.sync.machines().map((m) => `${m.machine_id} ${m.rev}`).join());
  /** A new or renamed group without machines tells nobody: it is read when the page is looked at. */
  private onFocus = () => void this.loadLabels();

  constructor() {
    effect(() => {
      this.selected();
      untracked(() => this.dialog.set(null));
    });
    // Several machines at once are one reading.
    effect((onCleanup) => {
      this.revs();
      const t = setTimeout(() => void this.loadLabels(), 60);
      onCleanup(() => clearTimeout(t));
    });
    addEventListener('focus', this.onFocus);
  }

  private gone = false;

  ngOnDestroy() {
    this.gone = true;
    clearInterval(this.tick);
    removeEventListener('focus', this.onFocus);
  }

  protected ago(ms: number | null) {
    return ago(ms, this.now());
  }

  private async loadLabels() {
    if (this.gone) return;
    try {
      this.labels.set((await this.hub.labels()) ?? NO_LABELS);
    } catch {
      // An older Hub, or no answer now: the list works without them.
    }
  }

  protected set(part: Partial<MachineFilter>) {
    this.filter.update((f) => ({ ...f, ...part }));
  }

  protected toggleState(state: MachineFilter['state']) {
    this.filter.update((f) => ({ ...f, state: f.state === state ? '' : state }));
  }

  protected groupsOf(m: Machine) {
    return this.labels().groups.filter((g) => g.machines.includes(m.machine_id)).map((g) => g.name);
  }

  protected tagsOf(m: Machine) {
    return this.labels().tags[m.machine_id] ?? [];
  }

  protected isFav(m: Machine) {
    return this.fav().includes(m.machine_id);
  }

  protected system(m: Machine) {
    return displayText([m.hostname && m.hostname !== m.display_name ? m.hostname : '', m.os, m.arch].filter(Boolean).join(' · '), 60) || roleLabel(m);
  }

  /** The letters of the design: A the Hub dials SSH, C the machine dials out, H the Hub itself. */
  protected mode(m: Machine): [string, string] {
    return m.route === 'hub-ssh' ? ['A', 'SSH from Hub'] : m.route === 'connector' ? ['C', 'Desktop link'] : m.route === 'hub-core' ? ['H', 'Hub core'] : ['–', 'No route'];
  }

  protected async star(m: Machine) {
    const { values, revs } = this.sync.prefs();
    const now = favourites(values);
    const value = now.includes(m.machine_id) ? now.filter((x) => x !== m.machine_id) : [...now, m.machine_id];
    try {
      const r = await this.hub.patchPrefs([{ key: FAVOURITES, value, base_rev: revs[FAVOURITES] ?? 0 }]);
      if (r.results[0] && !r.results[0].ok) this.notices.show('Not saved: your favourites were changed on another device just now. Try again.', 'warn');
    } catch (e) {
      this.notices.error(e, 'Not saved');
    }
  }

  protected openGroup(g: MachineGroup | null) {
    this.dialog.set({ kind: 'group', g, name: g?.name ?? '', members: g?.machines ?? [], removing: false, error: '', busy: false });
  }

  /** Changes the open dialog as it is now, not as it was drawn (see AccessPage.edit). */
  protected editGroup(part: Partial<Omit<Extract<MDialog, { kind: 'group' }>, 'kind'>>) {
    this.dialog.update((d) => (d?.kind === 'group' ? { ...d, ...part } : d));
  }

  protected tickMember(id: string, on: boolean) {
    this.dialog.update((d) => (d?.kind === 'group' ? { ...d, members: on ? [...new Set([...d.members, id])] : d.members.filter((x) => x !== id) } : d));
  }

  private async withGroup(work: (d: Extract<MDialog, { kind: 'group' }>) => Promise<void>) {
    const d = this.dialog();
    if (d?.kind !== 'group' || d.busy) return;
    this.editGroup({ busy: true, error: '' });
    try {
      await work(d);
      this.dialog.set(null);
    } catch (e) {
      const code = (e as ApiError).code;
      if (code === 'rev_mismatch' || code === 'not_found') {
        this.dialog.set(null);
        this.notices.show('Not saved: this group was changed meanwhile. Look at it and try again.', 'warn');
      } else this.editGroup({ busy: false, error: errorText(e) });
    }
    await this.loadLabels();
  }

  protected saveGroup() {
    return this.withGroup((d) => (d.g ? this.hub.changeGroup(d.g.group_id, d.name.trim(), d.members, d.g.rev) : this.hub.createGroup(d.name.trim(), d.members)));
  }

  protected deleteGroup() {
    return this.withGroup((d) => this.hub.deleteGroup(d.g!.group_id));
  }

  protected openTags(m: Machine) {
    const was = this.tagsOf(m);
    this.dialog.set({ kind: 'tags', m, text: was.join(' '), was, error: '' });
  }

  protected typeTags(text: string) {
    this.dialog.update((d) => (d?.kind === 'tags' ? { ...d, text, error: '' } : d));
  }

  protected async saveTags() {
    const d = this.dialog();
    if (d?.kind !== 'tags') return;
    try {
      await this.hub.setTags(d.m.machine_id, typedTags(d.text), d.was);
      this.dialog.set(null);
    } catch (e) {
      if ((e as ApiError).code !== 'rev_mismatch') return this.dialog.set({ ...d, error: errorText(e) });
      this.dialog.set(null);
      this.notices.show('Not saved: these tags were changed meanwhile. Look at them and try again.', 'warn');
    }
    await this.loadLabels();
  }

  protected rtt(m: Machine) {
    return this.sync.machineSync(m.machine_id)?.rtt_ms ?? null;
  }

  protected spaces(m: Machine) {
    return this.store.machine(m.machine_id)?.spaces.length ?? 0;
  }

  protected agents(m: Machine) {
    return (this.store.machine(m.machine_id)?.terminals ?? []).filter(isAgent).length;
  }

  protected deviceName(id: string) {
    return this.sync.devices().find((d) => d.device_id === id)?.name ?? id;
  }

  protected machineName(id: string) {
    return this.sync.machineById().get(id)?.display_name ?? id;
  }

  protected others(m: Machine) {
    return this.sync.machines().filter((o) => o.machine_id !== m.machine_id);
  }

  protected versions(m: Machine): string {
    return [m.core_version ? `herdr-core ${m.core_version}` : '', m.app_version ? `OpTermix ${m.app_version}` : ''].filter(Boolean).join(' · ') || '—';
  }

  protected stateLabel(m: Machine): string {
    return m.state === 'online' ? 'Online' : displayText(m.state.replace(/_/g, ' '), 30).replace(/^./, (c) => c.toUpperCase());
  }

  protected chipTone(m: Machine): string {
    const d = machineDot(m);
    return d === 'ok' ? 'ok' : d === 'warn' ? 'attn' : d === 'bad' ? 'bad' : d === 'busy' ? 'info' : 'off';
  }

  protected title(d: MDialog): string {
    switch (d.kind) {
      case 'rename':
        return 'Rename machine';
      case 'review':
        return `Review ${displayText(d.m.display_name, 40)}`;
      case 'rebind':
        return 'Rebind to a new core';
      case 'merge':
        return `Merge ${displayText(d.m.display_name, 40)}`;
      case 'group':
        return d.removing ? `Delete the group ${displayText(d.g!.name, 40)}?` : d.g ? `Group ${displayText(d.g.name, 40)}` : 'New group';
      case 'tags':
        return `Tags of ${displayText(d.m.display_name, 40)}`;
      case 'forget':
        return `Forget ${displayText(d.m.display_name, 40)}?`;
      case 'add':
        return 'Add an SSH machine to the Hub';
      case 'import':
        return 'Import machines your desktops know';
    }
  }

  protected cells = hostKeyCells;
  protected keyType = keyTypeLabel;

  /** A fingerprint is shown and the Hub would take it (not a changed key). */
  protected confirmable(k: KeyState | undefined): boolean {
    const key = shownKey(k);
    return !!key && key.trust !== 'changed';
  }

  protected prefText(v: unknown): string {
    return v === null || v === undefined ? 'not set' : typeof v === 'string' ? v : JSON.stringify(v);
  }

  protected classText(c: ImportCandidate): string {
    return c.classification === 'certain' ? 'Same core' : c.classification === 'possible' ? 'Possible duplicate' : 'New';
  }

  protected picked(d: Extract<MDialog, { kind: 'import' }>): boolean {
    return Object.values(d.picks).some((p) => p !== 'later');
  }

  private unavailable(e: unknown, what: string): string {
    return e instanceof ApiError && e.unavailable ? `${what} is not available on this Hub yet.` : errorText(e);
  }

  protected async rename(d: Extract<MDialog, { kind: 'rename' }>) {
    try {
      await this.hub.renameMachine(d.m.machine_id, d.name.trim(), d.m.rev);
      this.dialog.set(null);
    } catch (e) {
      const err = e as ApiError;
      this.dialog.set({ ...d, error: err.code === 'rev_mismatch' ? 'It was changed on another device meanwhile. Your text is kept: save again to use it.' : errorText(e) });
    }
  }

  protected async openReview(m: Machine) {
    this.dialog.set({ kind: 'review', m, preview: null, note: 'Loading the preview…' });
    try {
      const p = await this.hub.reviewPreview(m.machine_id);
      this.dialog.set({ kind: 'review', m, preview: p, note: '' });
    } catch (e) {
      this.dialog.set({ kind: 'review', m, preview: null, note: this.unavailable(e, 'A preview of its spaces') + ' You can still accept it.' });
    }
  }

  protected async accept(m: Machine) {
    try {
      await this.hub.acceptReview(m.machine_id);
      this.dialog.set(null);
      this.notices.show(`${displayText(m.display_name, 40)} accepted.`, 'ok');
    } catch (e) {
      this.notices.error(e, 'Not accepted');
    }
  }

  /** The Rebind dialog starts with the core id the machine waits for (the Hub knows it). */
  protected async openRebind(m: Machine) {
    this.dialog.set({ kind: 'rebind', m, coreId: '', note: 'Reading the core id it waits for…', error: '' });
    let core: string | null = null;
    try {
      core = await this.hub.pendingCoreId(m.machine_id);
    } catch {
      core = null;
    }
    const cur = this.dialog();
    if (cur?.kind !== 'rebind' || cur.m.machine_id !== m.machine_id) return;
    this.dialog.set({
      ...cur,
      coreId: cur.coreId || core || '',
      note: core ? 'This is the core id that answers there now: the Hub read it from the machine.' : 'The Hub does not know the new core id: enter it.',
    });
  }

  protected async rebind(d: Extract<MDialog, { kind: 'rebind' }>) {
    try {
      await this.hub.rebind(d.m.machine_id, d.coreId.trim());
      this.dialog.set(null);
      this.notices.show('Rebound. Its link resumes with a fresh snapshot.', 'ok');
    } catch (e) {
      const err = e as ApiError;
      this.dialog.set({ ...d, error: err.code === 'not_held' ? 'That is not the core id this machine came back with.' : err.code === 'identity_conflict' ? 'Another machine holds that core id.' : errorText(e) });
    }
  }

  protected openMerge(m: Machine) {
    const into = this.others(m)[0]?.machine_id ?? '';
    const d: MDialog = { kind: 'merge', m, into, preview: null, note: '' };
    this.dialog.set(d);
    this.mergePreview(d);
  }

  protected async mergePreview(d: Extract<MDialog, { kind: 'merge' }>) {
    this.dialog.set({ ...d, preview: null, note: 'Loading the preview…' });
    try {
      const p = await this.hub.mergePreview(d.m.machine_id, d.into);
      this.dialog.set({ ...d, preview: p, note: '' });
    } catch (e) {
      this.dialog.set({ ...d, preview: null, note: this.unavailable(e, 'Merging machines') });
    }
  }

  protected async merge(d: Extract<MDialog, { kind: 'merge' }>) {
    if (!d.preview?.allowed) return;
    try {
      await this.hub.merge(d.m.machine_id, d.into, d.preview.machine.rev);
      this.dialog.set(null);
      this.notices.show('Merged.', 'ok');
    } catch (e) {
      this.dialog.set({ ...d, note: errorText(e) });
    }
  }

  protected async forget(d: Extract<MDialog, { kind: 'forget' }>) {
    try {
      const r = await this.hub.forgetMachine(d.m.machine_id);
      this.dialog.set(null);
      this.notices.show(r?.returns_on_connect ? `${displayText(d.m.display_name, 40)} forgotten. Its desktop is still paired: it comes back for review when it connects.` : `${displayText(d.m.display_name, 40)} forgotten.`, 'ok');
      this.router.navigateByUrl('/machines');
    } catch (e) {
      this.dialog.set({ ...d, error: this.unavailable(e, 'Forgetting a machine') });
    }
  }

  protected async reconnect(m: Machine) {
    try {
      await this.hub.connectMachine(m.machine_id);
      this.notices.show('Reconnecting…', 'info');
    } catch (e) {
      this.notices.error(e, 'Not reconnected');
    }
  }

  /** A new target: the key shown was another target's, so nothing is confirmed any more. (Every
   *  change goes through the dialog signal: the page is zoneless and OnPush.) */
  protected setTarget(d: Extract<MDialog, { kind: 'add' }>, target: string) {
    const other = target.trim() !== d.target.trim();
    this.dialog.set(other ? { ...d, target, key: { state: 'none' }, confirmed: false } : { ...d, target });
  }

  protected setConfirmed(d: Extract<MDialog, { kind: 'add' }>, on: boolean) {
    this.dialog.set({ ...d, confirmed: on && this.confirmable(d.key) });
  }

  protected setPick(d: Extract<MDialog, { kind: 'import' }>, id: string, pick: Pick) {
    this.dialog.set({ ...d, picks: { ...d.picks, [id]: pick } });
  }

  protected setCandidateConfirmed(d: Extract<MDialog, { kind: 'import' }>, id: string, on: boolean) {
    this.dialog.set({ ...d, confirmed: { ...d.confirmed, [id]: on && this.confirmable(d.keys[id]) } });
  }

  protected async checkKey(d: Extract<MDialog, { kind: 'add' }>) {
    const target = d.target.trim();
    this.dialog.set({ ...d, key: { state: 'checking' }, confirmed: false, error: '' });
    try {
      const key = await this.hub.hostKey(target);
      const cur = this.dialog();
      if (cur?.kind === 'add' && cur.target.trim() === target) this.dialog.set({ ...cur, key: { state: 'shown', key }, confirmed: false });
    } catch (e) {
      const cur = this.dialog();
      if (cur?.kind !== 'add') return;
      this.dialog.set({ ...cur, key: { state: 'failed', error: this.unavailable(e, 'Checking host keys (and so adding SSH machines)') } });
    }
  }

  private adding = { what: '', id: '' };

  protected async add(d: Extract<MDialog, { kind: 'add' }>) {
    const key = shownKey(d.key);
    if (!(key && d.confirmed && key.trust !== 'changed')) return;
    this.dialog.set({ ...d, busy: true, error: '' });
    try {
      const what = [d.name.trim(), d.target.trim(), key.fingerprint].join('\n');
      // The same request again (after an answer that got lost) has the same id: the Hub adds the machine once.
      if (this.adding.what !== what) this.adding = { what, id: newOpId() };
      const machine = await this.hub.addSshMachine(d.name.trim(), d.target.trim(), key.fingerprint, this.adding.id);
      this.adding = { what: '', id: '' };
      if (!machine?.machine_id) {
        this.dialog.set(null);
        this.notices.show('The Hub was interrupted while it added this machine. Look at the list before you try again.', 'warn');
        return;
      }
      this.dialog.set(null);
      // S13 review round 2: "Added." only for a machine the Hub uses now; a held one says why.
      const n = addedNotice(machine);
      this.notices.show(n.text, n.tone);
    } catch (e) {
      const err = e as ApiError;
      const msg = errorText(e);
      // The key changed since it was shown: it must be checked (and confirmed) again.
      const again = err?.code === 'fingerprint_mismatch' || err?.code === 'host_key_changed';
      this.dialog.set({
        ...d,
        busy: false,
        key: again ? { state: 'none' } : d.key,
        confirmed: again ? false : d.confirmed,
        error: /Host key verification failed/i.test(msg) ? "The machine's host key is not trusted by the Hub, or it changed. Check its host key again." : msg,
      });
    }
  }

  protected async openImport() {
    const d: MDialog = { kind: 'import', preview: null, note: 'Asking your desktops which machines they know…', picks: {}, keys: {}, confirmed: {}, errors: {}, error: '', busy: false };
    this.dialog.set(d);
    try {
      const p = await this.hub.importPreview();
      const picks: Record<string, Pick> = {};
      // Nothing is chosen for the owner: every candidate starts at "Decide later" (a same-core match
      // is offered as "It is <machine>", one pick away).
      for (const c of p?.candidates ?? []) picks[c.sighting_id] = 'later';
      this.dialog.set({ ...d, preview: p, picks, note: p?.candidates?.length ? '' : 'Your desktops reported no other machines.' });
    } catch (e) {
      this.dialog.set({ ...d, note: this.unavailable(e, 'Importing machines from desktops') });
    }
  }

  protected async checkCandidateKey(d: Extract<MDialog, { kind: 'import' }>, c: ImportCandidate) {
    const set = (k: KeyState) => {
      const cur = this.dialog();
      if (cur?.kind === 'import') this.dialog.set({ ...cur, keys: { ...cur.keys, [c.sighting_id]: k }, confirmed: { ...cur.confirmed, [c.sighting_id]: false } });
    };
    set({ state: 'checking' });
    try {
      set({ state: 'shown', key: await this.hub.hostKey(c.target) });
    } catch (e) {
      set({ state: 'failed', error: this.unavailable(e, 'Checking host keys') });
    }
  }

  protected async commitImport(d: Extract<MDialog, { kind: 'import' }>) {
    const items: ImportItemBody[] = [];
    for (const [sighting_id, action] of Object.entries(d.picks)) {
      if (action === 'later') continue;
      const c = d.preview?.candidates.find((x) => x.sighting_id === sighting_id);
      if (!c) continue;
      if (action === 'add_to_hub') {
        const key = shownKey(d.keys[sighting_id]);
        // The key was checked for this candidate's target (checkCandidateKey): the item names that
        // target and core, so the Hub adds exactly what was checked.
        if (!key || !d.confirmed[sighting_id] || key.trust === 'changed' || key.target !== c.target) {
          this.dialog.set({ ...d, error: 'Check the host key of every machine you add to the Hub and confirm its fingerprint.' });
          return;
        }
        items.push(importItem(c, action, key.fingerprint));
      } else items.push(importItem(c, action));
    }
    this.dialog.set({ ...d, busy: true, error: '', errors: {} });
    try {
      const r = await this.hub.importCommit(items);
      const failed = (r?.results ?? []).filter((x) => !x.ok);
      if (!failed.length) {
        this.dialog.set(null);
        this.notices.show(items.length === 1 ? 'Done.' : `Done: ${items.length} machines.`, 'ok');
        return;
      }
      const errors: Record<string, string> = {};
      for (const f of failed) errors[f.sighting_id] = f.error?.message ?? 'Not done';
      // What went through is no longer a candidate; the rest stay with their reasons.
      const done = new Set((r?.results ?? []).filter((x) => x.ok).map((x) => x.sighting_id));
      const preview = d.preview ? { ...d.preview, candidates: d.preview.candidates.filter((c) => !done.has(c.sighting_id)) } : null;
      const picks = Object.fromEntries(Object.entries(d.picks).filter(([k]) => !done.has(k)));
      this.dialog.set({ ...d, preview, picks, errors, busy: false, error: `${failed.length} of ${items.length} not done.` });
    } catch (e) {
      const err = e as ApiError;
      const sid = (err?.body as any)?.sighting_id as string | undefined;
      if (err?.code === 'sighting_changed') {
        await this.reloadImport(d, sid);
        return;
      }
      this.dialog.set({ ...d, busy: false, error: errorText(e), errors: sid ? { [sid]: errorText(e) } : {} });
    }
  }

  /** S13 review round 2: a desktop names another target or core for a candidate than the preview
   *  showed (`409 sighting_changed`, nothing done). The preview is read again; every candidate whose
   *  target or core changed loses the host key shown for it and its confirmation. */
  private async reloadImport(d: Extract<MDialog, { kind: 'import' }>, sid: string | undefined) {
    let preview = d.preview;
    try {
      preview = await this.hub.importPreview();
    } catch {
      // Keep the old list; the changed candidate still loses its key below.
    }
    const changed = changedCandidates(d.preview, preview);
    if (sid) changed.add(sid);
    const keys: Record<string, KeyState> = {};
    const confirmed: Record<string, boolean> = {};
    const picks: Record<string, Pick> = {};
    for (const c of preview?.candidates ?? []) {
      picks[c.sighting_id] = d.picks[c.sighting_id] ?? 'later';
      if (!changed.has(c.sighting_id)) {
        if (d.keys[c.sighting_id]) keys[c.sighting_id] = d.keys[c.sighting_id];
        if (d.confirmed[c.sighting_id]) confirmed[c.sighting_id] = true;
      }
    }
    const errors: Record<string, string> = sid ? { [sid]: 'This machine changed since you checked it (another target or core): check its host key again.' } : {};
    this.dialog.set({ ...d, preview, picks, keys, confirmed, errors, busy: false, error: 'Nothing was done: a machine changed since the preview.' });
  }
}
