import { describe, expect, it } from 'vitest';
import { Access, CAPS, PRESETS, candidates, chips, evening, localInput, sentence, toggled } from './access';

describe('access words', () => {
  it('ticks what a permission needs and unticks what needs it', () => {
    expect(toggled([], 'git_write', true)).toEqual(['view', 'git', 'git_write']);
    expect(toggled(['view', 'files', 'files_write', 'control'], 'files', false)).toEqual(['view', 'control']);
    expect(toggled(PRESETS[2].caps, 'view', false)).toEqual([]);
    for (const p of PRESETS) for (const id of p.caps) expect(p.caps).toContain(CAPS.find((c) => c.id === id)!.needs ?? id);
  });

  it('says what a person can do, and hides nothing it does not know', () => {
    expect(sentence(['files', 'view', 'control'])).toBe('look, type and read files');
    expect([sentence(['view']), sentence([])]).toEqual(['look', 'nothing']);
    expect(chips(PRESETS[2].caps)).toEqual(['Everything']);
    expect(chips(['view', 'later'])).toEqual(['Look', 'later']);
  });

  it('offers the people who have no line of their own', () => {
    const p = (member_id: string, role = 'operator', active = true) => ({ member_id, name: member_id, role, you: false, active, clients: null });
    const g = (member_id: string, capabilities = ['view'], group: string | null = null) => ({ grant_id: 'g', member_id, capabilities, issued_at: 0, expires_at: null, reason: null, granted_by: null, group, group_id: group && 'mg_' + group });
    const a: Access = { managed: true, people: [p('has'), p('group'), p('nas', 'admin'), p('audits', 'auditor'), p('off', 'operator', false), p('new')], grants: [g('has'), g('group', ['view'], 'build'), g('nas', ['nas_admin'])] };
    expect(candidates(a).map((x) => x.member_id)).toEqual(['group', 'nas', 'new']);
    expect(candidates(a, 'mg_build').map((x) => x.member_id)).toEqual(['has', 'nas', 'new']);
  });

  it('knows the next evening and the local time of a field', () => {
    const early = evening(new Date(2026, 11, 26, 9)), late = evening(new Date(2026, 11, 31, 17, 45));
    expect([early.label, late.label]).toEqual(['Today 18:00', 'Tomorrow 18:00']);
    expect(localInput(late.at)).toBe('2027-01-01T18:00');
    expect(new Date(localInput(early.at)).getTime()).toBe(early.at);
  });
});
