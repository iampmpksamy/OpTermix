import { signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { ActivatedRoute, convertToParamMap, provideRouter } from '@angular/router';
import { of } from 'rxjs';
import { describe, expect, it, vi } from 'vitest';
import { ApiError } from '../core/api';
import { HubApi } from '../core/hub';
import { Labels } from '../core/labels';
import { SyncService } from '../core/sync';
import { WorkspaceStore } from '../core/workspace-store';
import { MachinesPage } from './machines';

const settle = () => new Promise((r) => setTimeout(r, 80));
const machine = (id: string) => ({ machine_id: id, display_name: id, hostname: null, os: 'linux', arch: null, state: 'online', route: 'connector', role: 'desktop', capabilities: {}, roots: [], rev: 1, last_seen: null, core_id: null, owner_device: null });

async function open(labels: Labels, hub: Record<string, unknown> = {}) {
  const all = [machine('one'), machine('two')];
  const api = { labels: vi.fn(async () => labels), changeGroup: vi.fn(async () => {}), createGroup: vi.fn(async () => {}), patchPrefs: vi.fn(async () => ({ results: [{ ok: true }] })), ...hub };
  const sync = { machines: signal(all), machineById: signal(new Map(all.map((m) => [m.machine_id, m]))), hub: signal(null), state: signal('up_to_date'), devices: signal([]), prefs: signal({ values: { favorite_machines: ['two'] }, revs: { favorite_machines: 4 } }), machineSync: () => null };
  await TestBed.configureTestingModule({
    imports: [MachinesPage],
    providers: [provideRouter([]), { provide: HubApi, useValue: api }, { provide: SyncService, useValue: sync }, { provide: WorkspaceStore, useValue: { machine: () => null } }, { provide: ActivatedRoute, useValue: { paramMap: of(convertToParamMap({})) } }],
  }).compileComponents();
  const f = TestBed.createComponent(MachinesPage);
  const el = f.nativeElement as HTMLElement;
  const next = async () => { f.detectChanges(); await settle(); await f.whenStable(); f.detectChanges(); };
  await next();
  const button = (t: string) => (Array.from(el.querySelectorAll('button')) as HTMLButtonElement[]).filter((b) => b.textContent!.trim().startsWith(t)).at(-1)!;
  return { api, el, next, button, names: () => Array.from(el.querySelectorAll('article')).map((a) => a.getAttribute('aria-label')) };
}
const L: Labels = { managed: true, groups: [{ group_id: 'g', name: 'build', rev: 3, machines: ['one'], people: 2 }], tags: {} };

describe('the machines page', () => {
  it('lists favourites first and saves a new one against what it saw', async () => {
    const p = await open(L);
    expect(p.names()).toEqual(['two', 'one']);
    (p.el.querySelector('[aria-label="Favourite: one"]') as HTMLButtonElement).click();
    expect(p.api.patchPrefs).toHaveBeenCalledWith([{ key: 'favorite_machines', value: ['two', 'one'], base_rev: 4 }]);
  });

  it('keeps every tick when they come faster than the page is drawn, and says who gets access', async () => {
    const p = await open(L);
    p.button('build').click(); await p.next();
    expect(p.el.querySelector('[role=dialog]')!.textContent).toContain('2 people have access through this group');
    const boxes = p.el.querySelectorAll('[role=dialog] input[type=checkbox]') as NodeListOf<HTMLInputElement>;
    boxes[0].click(); boxes[1].click(); await p.next();
    p.button('Save').click(); await p.next();
    expect(p.api.changeGroup).toHaveBeenCalledWith('g', 'build', ['two'], 3);
  });

  it('does not overwrite a group that was changed meanwhile', async () => {
    const p = await open(L, { changeGroup: vi.fn(async () => { throw new ApiError(409, 'rev_mismatch', 'x'); }) });
    p.button('build').click(); await p.next();
    p.button('Save').click(); await p.next();
    expect(p.el.querySelector('[role=dialog]')).toBeNull();
    expect(p.api.labels).toHaveBeenCalledTimes(2);
  });

  it('adds with the same id until it has an answer, and with another one for another machine', async () => {
    const ids: string[] = [];
    const fpr = 'SHA256:' + 'A'.repeat(43);
    let fails = true;
    const addSshMachine = vi.fn(async (_n: string, _t: string, _f: string, id: string) => { ids.push(id); if (fails) throw new ApiError(0, 'offline', 'x'); return machine('new'); });
    const p = await open(L, { addSshMachine, hostKey: vi.fn(async () => ({ fingerprint: fpr, trust: 'unknown', key_type: 'ssh-ed25519', known: [], known_as: 'x' })) });
    const type = (label: string, v: string) => { const i = p.el.querySelector(`[aria-label="${label}"]`) as HTMLInputElement; i.value = v; i.dispatchEvent(new Event('input')); };
    const fill = async (target: string) => { type('SSH target', target); await p.next(); p.button('Check host key').click(); await p.next(); (p.el.querySelector('[role=dialog] input[type=checkbox]') as HTMLInputElement).click(); await p.next(); };
    p.button('Add SSH machine').click(); await p.next();
    await fill('rea@one');
    p.button('Add machine').click(); await p.next();
    fails = false;
    p.button('Add machine').click(); await p.next();
    p.button('Add SSH machine').click(); await p.next();
    await fill('rea@one');
    p.button('Add machine').click(); await p.next();
    expect(ids.length).toBe(3);
    expect([ids[0] === ids[1], ids[1] === ids[2], /^op_/.test(ids[0])]).toEqual([true, false, true]);
  });

  it('has no groups on a Hub without them', async () => {
    const p = await open({ managed: false, groups: [], tags: {} });
    expect(p.names().length).toBe(2);
    expect(p.el.querySelector('aside')).toBeNull();
  });
});
