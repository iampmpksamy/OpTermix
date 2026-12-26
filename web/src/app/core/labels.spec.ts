import { describe, expect, it } from 'vitest';
import { Labels, NO_FILTER, favourites, filtered, shownMachines, tagCounts, typedTags } from './labels';
import type { Machine } from './wire';

const m = (id: string, state = 'online', more = {}) => ({ machine_id: id, display_name: id, hostname: null, os: 'linux', arch: null, state, ...more }) as unknown as Machine;
const all = [m('alpha'), m('beta', 'offline'), m('gamma', 'pending_review', { os: 'windows' })];
const l: Labels = { managed: true, groups: [{ group_id: 'g', name: 'Build', rev: 1, machines: ['alpha', 'beta'], people: 0 }], tags: { alpha: ['prod'], gamma: ['prod', 'gpu'] } };
const show = (f: Partial<typeof NO_FILTER>, fav: string[] = []) => shownMachines(all, l, { ...NO_FILTER, ...f }, fav).map((x) => x.machine_id);

describe('the list of machines', () => {
  it('filters by words, group, tag, state and favourites, all at once', () => {
    expect(show({})).toEqual(['alpha', 'beta', 'gamma']);
    expect([show({ text: '#prod linux' }), show({ text: 'build' }), show({ group: 'g' }), show({ tag: 'gpu' })]).toEqual([['alpha'], ['alpha', 'beta'], ['alpha', 'beta'], ['gamma']]);
    expect([show({ state: 'online' }), show({ state: 'offline' }), show({ state: 'attention' })]).toEqual([['alpha'], ['beta'], ['gamma']]);
    expect(show({ group: 'g', favourites: true }, ['beta', 'gamma'])).toEqual(['beta']);
    expect(show({ group: 'deleted meanwhile' })).toEqual([]);
  });

  it('puts favourites first', () => {
    expect(show({}, ['gamma'])).toEqual(['gamma', 'alpha', 'beta']);
    expect(favourites({ favorite_machines: ['a', 3] })).toEqual(['a']);
    expect(favourites({})).toEqual([]);
  });

  it('counts and reads tags', () => {
    expect(tagCounts(l)).toEqual([['gpu', 1], ['prod', 2]]);
    expect(typedTags(' #Prod, backup  prod')).toEqual(['backup', 'prod']);
    expect([filtered(NO_FILTER), filtered({ ...NO_FILTER, tag: 'x' })]).toEqual([false, true]);
  });
});
