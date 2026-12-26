import type { Machine } from './wire';

/** M14-S5 (#120): groups, tags and favourites of machines, and the filters of the Machines page (board V2-Web-Machine-Registry). */
export interface MachineGroup {
  group_id: string;
  name: string;
  rev: number;
  machines: string[];
  /** How many people have access through it; `null` for who does not manage machines. */
  people: number | null;
}

export interface Labels {
  /** `false`: a Hub on SQLite has neither groups nor tags. */
  managed: boolean;
  groups: MachineGroup[];
  tags: Record<string, string[]>;
}

export interface MachineFilter {
  text: string;
  group: string;
  tag: string;
  state: '' | 'online' | 'offline' | 'attention';
  favourites: boolean;
}

export const NO_FILTER: MachineFilter = { text: '', group: '', tag: '', state: '', favourites: false };
export const NO_LABELS: Labels = { managed: false, groups: [], tags: {} };
export const FAVOURITES = 'favorite_machines';

/** Somebody has to do something before the machine works. */
export const needsAttention = (m: Machine) => ['pending_review', 'needs_login', 'identity_conflict'].includes(m.state);
export const filtered = (f: MachineFilter) => JSON.stringify(f) !== JSON.stringify(NO_FILTER);

export function favourites(values: Record<string, unknown>): string[] {
  const v = values[FAVOURITES];
  return Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : [];
}

/** What the filter leaves: favourites first, then in the order given. */
export function shownMachines(all: Machine[], l: Labels, f: MachineFilter, fav: string[]): Machine[] {
  const words = f.text.trim().toLowerCase().split(/\s+/).filter(Boolean);
  const group = l.groups.find((g) => g.group_id === f.group);
  const hit = all.filter((m) => {
    const tags = l.tags[m.machine_id] ?? [];
    const text = [m.display_name, m.hostname, m.os, m.arch, ...tags.map((t) => '#' + t), ...l.groups.filter((g) => g.machines.includes(m.machine_id)).map((g) => g.name)].join(' ').toLowerCase();
    return (
      words.every((w) => text.includes(w)) &&
      (!f.group || !!group?.machines.includes(m.machine_id)) &&
      (!f.tag || tags.includes(f.tag)) &&
      (!f.favourites || fav.includes(m.machine_id)) &&
      (!f.state || (f.state === 'attention' ? needsAttention(m) : f.state === 'online' ? m.state === 'online' : m.state !== 'online' && !needsAttention(m)))
    );
  });
  return [...hit.filter((m) => fav.includes(m.machine_id)), ...hit.filter((m) => !fav.includes(m.machine_id))];
}

/** Every tag with how many machines have it, by name. */
export function tagCounts(l: Labels): [string, number][] {
  const n = new Map<string, number>();
  for (const t of Object.values(l.tags).flat()) n.set(t, (n.get(t) ?? 0) + 1);
  return [...n].sort((a, b) => a[0].localeCompare(b[0]));
}

/** `#prod, backup lab` as the Hub takes it; it checks each one. */
export const typedTags = (s: string): string[] => [...new Set(s.split(/[\s,]+/).map((t) => t.replace(/^#+/, '').toLowerCase()).filter(Boolean))].sort();
