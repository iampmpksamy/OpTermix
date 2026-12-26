import { signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { ActivatedRoute, convertToParamMap } from '@angular/router';
import { of } from 'rxjs';
import { describe, expect, it, vi } from 'vitest';
import { Access } from '../core/access';
import { ApiError } from '../core/api';
import { HubApi } from '../core/hub';
import { MachineGroup } from '../core/labels';
import { SyncService } from '../core/sync';
import { AccessPage } from './access';

const settle = () => new Promise((r) => setTimeout(r));
const person = (name: string, role: string, more = {}) => ({ member_id: `mb_${name}`, name, role, you: false, active: true, clients: null, ...more });
const grant = (name: string, capabilities: string[], more = {}) => ({ grant_id: `gr_${name}`, member_id: `mb_${name}`, capabilities, issued_at: 1, expires_at: null, reason: null, granted_by: 'owner', group: null, group_id: null, ...more });
const ME = person('owner', 'owner', { you: true });
const ALL = ['view', 'layout_edit', 'control', 'start', 'end', 'files', 'files_write', 'git', 'git_write', 'agent_answer'];

async function open(access: Access, hub: Partial<Record<'giveAccess' | 'removeAccess', unknown>> = {}, groups: MachineGroup[] = []) {
  const machine = { machine_id: 'mc_1', display_name: 'build-01', role: 'ssh-server', route: 'hub-ssh', state: 'online' };
  const api = { labels: vi.fn(async () => ({ managed: true, groups, tags: {} })), access: vi.fn(async () => access), giveAccess: vi.fn(async () => {}), removeAccess: vi.fn(async () => {}), ...hub };
  await TestBed.configureTestingModule({
    imports: [AccessPage],
    providers: [{ provide: HubApi, useValue: api }, { provide: SyncService, useValue: { machineById: signal(new Map([['mc_1', machine]])) } }, { provide: ActivatedRoute, useValue: { paramMap: of(convertToParamMap({ machineId: 'mc_1' })) } }],
  }).compileComponents();
  const f = TestBed.createComponent(AccessPage);
  const next = async () => { f.detectChanges(); await settle(); await f.whenStable(); f.detectChanges(); };
  await next();
  const el = f.nativeElement as HTMLElement;
  const click = async (text: string, inside: ParentNode = el) => { const b = (Array.from(inside.querySelectorAll('button')) as HTMLButtonElement[]).filter((x) => x.textContent!.trim() === text).at(-1); if (!b) throw new Error(`no button ${text}`); b.click(); await next(); };
  return { api, el, next, click, text: () => el.textContent!.replace(/\s+/g, ' '), dialog: () => el.querySelector('[role=dialog]') };
}

describe('access page', () => {
  it('gives a person what is ticked, until the time chosen', async () => {
    const p = await open({ managed: true, people: [ME, person('ravi', 'operator'), person('vera', 'viewer')], grants: [grant('owner', ALL)] });
    expect(p.text()).toContain('Only you can use build-01');
    expect(p.text()).toContain('One client on this machine');
    await p.click('Give access');
    await p.click('Work');
    expect(p.dialog()!.textContent).toContain('look, type, start terminals, arrange, read files and see Git changes');
    const look = p.dialog()!.querySelector('input[type=checkbox]') as HTMLInputElement;
    look.click(); await p.next();
    expect(p.dialog()!.querySelectorAll('input:checked').length).toBe(0);
    await p.click('Look only');
    await p.click('Give access', p.dialog()!);
    expect(p.api.giveAccess).toHaveBeenCalledWith('mc_1', { member_id: 'mb_ravi', capabilities: ['view'], expires_at: null, reason: '', replaces: [], group_id: null });
    expect(p.dialog()).toBeNull();
  });

  it('keeps every choice when clicks come faster than the page is drawn', async () => {
    const p = await open({ managed: true, people: [ME, person('ravi', 'operator')], grants: [grant('owner', ALL)] });
    await p.click('Give access');
    const button = (t: RegExp) => (Array.from(p.dialog()!.querySelectorAll('button')) as HTMLButtonElement[]).find((b) => t.test(b.textContent!))!;
    const why = p.dialog()!.querySelector('input[aria-label=Why]') as HTMLInputElement;
    button(/Work/).click();
    button(/18:00/).click();
    why.value = 'the build';
    why.dispatchEvent(new Event('input'));
    (p.dialog()!.querySelectorAll('input[type=checkbox]')[1] as HTMLInputElement).click(); // was not ticked when drawn: stays ticked
    await p.next();
    await p.click('Give access', p.dialog()!);
    expect(p.api.giveAccess).toHaveBeenCalledWith('mc_1', { member_id: 'mb_ravi', capabilities: ['view', 'control', 'start', 'layout_edit', 'files', 'git'], expires_at: expect.any(Number), reason: 'the build', replaces: [], group_id: null });
  });

  it('offers a viewer only looking', async () => {
    const p = await open({ managed: true, people: [ME, person('vera', 'viewer')], grants: [grant('owner', ALL)] });
    await p.click('Give access');
    expect(p.dialog()!.textContent).toContain('A Viewer can only look');
    expect(p.dialog()!.querySelectorAll('input[type=checkbox]:not(:disabled)').length).toBe(1);
  });

  it('changes exactly the line that is shown, and does not overwrite another change', async () => {
    const giveAccess = vi.fn(async () => { throw new ApiError(409, 'grants_changed', 'x'); });
    const p = await open({ managed: true, people: [ME, person('ravi', 'operator')], grants: [grant('ravi', ['view', 'files'])] }, { giveAccess });
    await p.click('Change');
    await p.click('Save');
    expect(giveAccess).toHaveBeenCalledWith('mc_1', { member_id: 'mb_ravi', capabilities: ['view', 'files'], expires_at: null, reason: '', replaces: ['gr_ravi'], group_id: null });
    expect(p.dialog()).toBeNull();
    expect(p.api.access).toHaveBeenCalledTimes(2);
  });

  it('gives access to a whole group and says what that opens', async () => {
    const group = { group_id: 'mg_1', name: 'build', rev: 1, machines: ['mc_1', 'mc_2', 'mc_3'], people: 0 }, elsewhere = { ...group, group_id: 'mg_2', name: 'lab', machines: ['mc_9'] };
    const p = await open({ managed: true, people: [ME, person('ravi', 'operator')], grants: [grant('owner', ALL), grant('ravi', ['view'])] }, {}, [group, elsewhere]);
    await p.click('Give access');
    const where = p.dialog()!.querySelector('select[aria-label=Where]') as HTMLSelectElement;
    expect(Array.from(where.options).map((o) => o.textContent!.trim())).toEqual(['Only this machine', 'The group build']);
    // Everybody has a line for the machine alone already: only the group is left to choose.
    expect([where.options[0].disabled, where.value]).toEqual([true, 'mg_1']);
    expect(p.dialog()!.textContent).toContain('This opens all 3 machines of the group');
    const who = p.dialog()!.querySelector('select[aria-label=Who]') as HTMLSelectElement;
    who.value = 'mb_ravi'; who.dispatchEvent(new Event('change')); await p.next();
    await p.click('Give access', p.dialog()!);
    expect(p.api.giveAccess).toHaveBeenCalledWith('mc_1', { member_id: 'mb_ravi', capabilities: ['view'], expires_at: null, reason: '', replaces: [], group_id: 'mg_1' });
  });

  it('says why a person of another client is refused', async () => {
    const giveAccess = vi.fn(async () => { throw new ApiError(409, 'other_client', 'x'); });
    const p = await open({ managed: true, people: [ME, person('meena', 'operator', { clients: ['Acme'] }), person('ravi', 'operator', { clients: ['Lotus'] })], grants: [grant('ravi', ['view']), grant('owner', ALL)] }, { giveAccess });
    await p.click('Give access');
    await p.click('Give access', p.dialog()!);
    expect(p.dialog()!.textContent).toContain('meena cannot be given access here');
    expect(p.dialog()!.textContent).toContain('meena belongs to Acme');
    expect(p.dialog()!.textContent).toContain('ravi · Lotus');
  });

  it('takes access away after asking, and warns the owner about their own', async () => {
    const p = await open({ managed: true, people: [ME], grants: [grant('owner', ALL)] });
    expect(p.text()).toContain('There is nobody else on this Hub yet');
    expect(p.el.querySelector('.head button')).toBeNull();
    await p.click('Remove');
    expect(p.dialog()!.textContent).toContain('Take your own access away?');
    await p.click('Take access away');
    expect(p.api.removeAccess).toHaveBeenCalledWith('mc_1', 'gr_owner');
  });

  it('says so on a Hub without access lists', async () => {
    const p = await open({ managed: false, people: [], grants: [] });
    expect(p.text()).toContain('This Hub has one owner');
    expect(p.el.querySelectorAll('button').length).toBe(0);
  });
});
