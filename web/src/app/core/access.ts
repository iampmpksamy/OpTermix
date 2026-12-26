/** M14-S2 (#117): who may use a machine, in the words of the Access page (UI/UX v2 boards V2-Web-Machine-Access, -Grant-Access, -Access-Cases). */

import type { IconName } from '../ui/icon';

export interface Person {
  member_id: string;
  name: string;
  role: string;
  you: boolean;
  active: boolean;
  /** `null`: the organization's own staff, not limited to clients. */
  clients: string[] | null;
}

export interface Grant {
  grant_id: string;
  member_id: string;
  capabilities: string[];
  issued_at: number;
  expires_at: number | null;
  reason: string | null;
  granted_by: string | null;
  /** The machine group it was given on; `null` for the machine itself. */
  group: string | null;
  group_id: string | null;
}

export interface Access {
  /** `false`: a Hub on SQLite, with one owner who may do everything. */
  managed: boolean;
  people: Person[];
  grants: Grant[];
}

export interface Cap {
  id: string;
  label: string;
  hint: string;
  /** For the summary: "Ravi can look, type and …". */
  verb: string;
  chip: string;
  needs?: string;
}

export const GROUPS: { title: string; icon: IconName; caps: Cap[] }[] = [
  {
    title: 'Terminals',
    icon: 'terminal',
    caps: [
      { id: 'view', label: 'Look', hint: 'Sees terminals, spaces and agents. Needed for all the rest', verb: 'look', chip: 'Look' },
      { id: 'control', label: 'Type and take control', hint: 'Runs commands as the account of this machine', verb: 'type', chip: 'Type', needs: 'view' },
      { id: 'start', label: 'Start terminals and agents', hint: '', verb: 'start terminals', chip: 'Start', needs: 'view' },
      { id: 'end', label: 'End terminals', hint: 'Ends the programs in them', verb: 'end terminals', chip: 'End', needs: 'view' },
      { id: 'layout_edit', label: 'Arrange', hint: 'Spaces, tabs, panes and names', verb: 'arrange', chip: 'Arrange', needs: 'view' },
    ],
  },
  {
    title: 'Files',
    icon: 'folder',
    caps: [
      { id: 'files', label: 'Read files', hint: 'In the shared folders of this machine', verb: 'read files', chip: 'Files', needs: 'view' },
      { id: 'files_write', label: 'Change files', hint: 'Create, rename, move, upload, trash', verb: 'change files', chip: 'Change files', needs: 'files' },
    ],
  },
  {
    title: 'Git',
    icon: 'git',
    caps: [
      { id: 'git', label: 'See changes', hint: '', verb: 'see Git changes', chip: 'Git', needs: 'view' },
      { id: 'git_write', label: 'Stage and commit', hint: '', verb: 'commit', chip: 'Commit', needs: 'git' },
    ],
  },
  { title: 'Agents', icon: 'bell', caps: [{ id: 'agent_answer', label: 'Answer an agent', hint: 'Allow or refuse what it asks', verb: 'answer agents', chip: 'Answer agents', needs: 'view' }] },
];
export const CAPS: Cap[] = GROUPS.flatMap((g) => g.caps);

export const PRESETS: { label: string; caps: string[] }[] = [
  { label: 'Look only', caps: ['view'] },
  { label: 'Work', caps: ['view', 'control', 'start', 'layout_edit', 'files', 'git'] },
  { label: 'Everything', caps: CAPS.map((c) => c.id) },
];

export const samePermissions = (a: string[], b: string[]) => a.length === b.length && a.every((x) => b.includes(x));

/** Ticking brings what the permission needs; unticking takes what needs it. */
export function toggled(caps: string[], id: string, on: boolean): string[] {
  const out = new Set(caps);
  if (on) for (let c: Cap | undefined = CAPS.find((x) => x.id === id); c; c = CAPS.find((x) => x.id === c?.needs)) out.add(c.id);
  else {
    out.delete(id);
    for (let more = true; more; ) {
      more = false;
      for (const c of CAPS) if (out.has(c.id) && c.needs && !out.has(c.needs)) more = out.delete(c.id);
    }
  }
  return CAPS.filter((c) => out.has(c.id)).map((c) => c.id);
}

export function chips(caps: string[]): string[] {
  if (samePermissions(caps, PRESETS[2].caps)) return ['Everything'];
  // A permission that this version does not know keeps its name: it must not look as if it were not there.
  return [...CAPS.filter((c) => caps.includes(c.id)).map((c) => c.chip), ...caps.filter((c) => !CAPS.some((x) => x.id === c)).map((c) => (c === 'nas_admin' ? 'Manages the NAS' : c))];
}

/** "look, type and read files" */
export function sentence(caps: string[]): string {
  const v = CAPS.filter((c) => caps.includes(c.id)).map((c) => c.verb);
  return v.length < 2 ? (v[0] ?? 'nothing') : `${v.slice(0, -1).join(', ')} and ${v[v.length - 1]}`;
}

export const isNas = (g: Grant) => g.capabilities.includes('nas_admin');

/** Who can still be given access, to the machine or to a group: active, with a role that can use a machine, and without a line there. */
export function candidates(a: Access, group: string | null = null): Person[] {
  return a.people.filter((p) => p.active && p.role !== 'auditor' && !a.grants.some((g) => g.member_id === p.member_id && (g.group_id ?? null) === group && !isNas(g)));
}

/** The next 18:00, at least half an hour away. */
export function evening(now: Date): { label: string; at: number } {
  const t = new Date(now);
  t.setHours(18, 0, 0, 0);
  if (t.getTime() - now.getTime() >= 30 * 60_000) return { label: 'Today 18:00', at: t.getTime() };
  t.setDate(t.getDate() + 1);
  return { label: 'Tomorrow 18:00', at: t.getTime() };
}

/** A time as the value of `<input type="datetime-local">`, in this browser's time zone. */
export function localInput(ms: number): string {
  const d = new Date(ms);
  const two = (n: number) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${two(d.getMonth() + 1)}-${two(d.getDate())}T${two(d.getHours())}:${two(d.getMinutes())}`;
}
