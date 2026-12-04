import watchCopy from '../../../watch-shared/copy.json';
import type { Habit, Moment, Reason } from '@/db/schema';
import { MAX_DOC_MOMENTS } from '@/lib/watch/contract';
import type { WatchChange, WatchDoc } from '@/lib/watch/contract';
import { emptyWatchState, reduce, toWatchDoc, view } from '@/lib/watch/reference';
import type { WatchState } from '@/lib/watch/reference';
import { planSync, readLinkState } from './logic';
import type { LinkState, PhoneData } from './logic';

const NOW = new Date('2026-12-03T22:00:00.000Z');
const fresh: LinkState = { phoneId: 'phone-1', watchId: null, ackedSeq: 0, habitMap: {} };
const alcohol: Habit = { id: 'p-alc', name: 'Alcohol', kind: 'alcohol', question: null, created_at: '2026-10-01T10:00:00.000Z' };
const sugar: Habit = { id: 'p-sugar', name: 'Sugar', kind: 'custom', question: 'eat sweets', created_at: '2026-10-05T10:00:00.000Z' };
const reasons: Reason[] = [{ id: 'r1', habit_id: null, text: 'Be present with my kids', sort_order: 0 }];
const phoneMoment: Moment = {
  id: 'p-m1', habit_id: 'p-alc', created_at: '2026-12-02T20:00:00.000Z', intensity: 6, context: 'social',
  feelings: ['lonely'], outcome: 'rode_it_out', helpers: ['music'], note: 'the long private note', is_demo: false,
};
const data = (over: Partial<PhoneData> = {}): PhoneData => ({
  habits: [alcohol, sugar], reasons, moments: [phoneMoment], lastUsed: {}, feelingTags: ['bored'], helperTags: ['walk'], ...over,
});
const habitChange = (seq: number, id: string, habitKind: 'alcohol' | 'nicotine'): WatchChange =>
  ({ seq, kind: 'habit', id, habitKind, created_at: '2026-11-20T09:00:00.000Z' });
const momentChange = (seq: number, id: string, habit_id: string, outcome: 'used' | 'rode_it_out' = 'used'): WatchChange => ({
  seq, kind: 'moment', id, habit_id, created_at: `2026-12-01T21:${String(seq).padStart(2, '0')}:00.000Z`, intensity: 7,
  context: 'home', feelings: [], outcome, helpers: outcome === 'used' ? [] : ['walk'],
});
const watchDoc = (outbox: WatchChange[], over: Partial<WatchDoc> = {}): WatchDoc => ({ v: 1, watchId: 'watch-a', linked: true, outbox, ...over });
const firstLink = watchDoc([habitChange(1, 'w-alc', 'alcohol'), habitChange(2, 'w-nic', 'nicotine'), momentChange(3, 'w-m1', 'w-alc'), momentChange(4, 'w-m2', 'w-nic', 'rode_it_out')]);

describe('planSync', () => {
  it('saves and publishes nothing until the watch says Link was tapped', () => {
    expect(planSync(watchDoc([momentChange(1, 'w-m1', 'p-alc')], { linked: false }), data(), fresh, null, NOW)).toEqual({ save: null, publish: null });
    expect(planSync(null, data(), fresh, null, NOW)).toEqual({ save: null, publish: null });
    expect(planSync({ v: 2 }, data(), fresh, null, NOW)).toEqual({ save: null, publish: null });
  });

  it('merges a watch preset into the phone habit of the same kind and keeps a new one', () => {
    const plan = planSync(firstLink, data(), fresh, null, NOW);
    expect(plan.save?.habits).toEqual([{ id: 'w-nic', name: 'Nicotine', kind: 'nicotine', question: null, created_at: '2026-11-20T09:00:00.000Z' }]);
    expect(plan.save?.moments.map((m) => [m.id, m.habit_id, m.note, m.is_demo])).toEqual([['w-m1', 'p-alc', null, false], ['w-m2', 'w-nic', null, false]]);
    expect(plan.save?.state).toEqual({ phoneId: 'phone-1', watchId: 'watch-a', ackedSeq: 4, habitMap: { 'w-alc': 'p-alc' } });
    expect(plan.publish?.ack).toEqual({ watchId: 'watch-a', seq: 4 });
  });

  it('changes nothing when the same document is read again', () => {
    const first = planSync(firstLink, data(), fresh, null, NOW);
    const saved = first.save!;
    const after = data({ habits: [alcohol, sugar, ...saved.habits], moments: [phoneMoment, ...saved.moments] });
    const second = planSync(firstLink, after, saved.state, JSON.stringify(saved.state), NOW);
    expect(second.save).toBeNull();
    expect(second.publish?.moments.map((m) => m.id).sort()).toEqual(first.publish?.moments.map((m) => m.id).sort());
  });

  it('uses the stored map for a moment that arrives after its habit was merged', () => {
    const state: LinkState = { ...fresh, watchId: 'watch-a', ackedSeq: 2, habitMap: { 'w-alc': 'p-alc' } };
    const plan = planSync(watchDoc([momentChange(3, 'w-m1', 'w-alc')]), data(), state, JSON.stringify(state), NOW);
    expect(plan.save?.moments.map((m) => m.habit_id)).toEqual(['p-alc']);
  });

  it('starts counting again for a reinstalled watch, without adding rows twice', () => {
    const state: LinkState = { ...fresh, watchId: 'watch-old', ackedSeq: 40, habitMap: {} };
    const plan = planSync(watchDoc([momentChange(1, 'w-m9', 'p-alc'), momentChange(2, 'p-m1', 'p-alc')]), data(), state, JSON.stringify(state), NOW);
    expect(plan.save?.moments.map((m) => m.id)).toEqual(['w-m9']);
    expect(plan.save?.state).toMatchObject({ watchId: 'watch-a', ackedSeq: 2 });
  });

  it('acknowledges a moment for a habit the phone no longer tracks, and drops it', () => {
    const plan = planSync(watchDoc([momentChange(1, 'w-m1', 'gone')]), data(), fresh, null, NOW);
    expect(plan.save?.moments).toEqual([]);
    expect(plan.publish?.ack?.seq).toBe(1);
  });

  it('never puts a note, a context, or a feeling in what it publishes', () => {
    const text = JSON.stringify(planSync(firstLink, data(), fresh, null, NOW).publish);
    expect(text).not.toContain('the long private note');
    expect(text).not.toContain('"note"');
    expect(text).not.toContain('lonely');
    expect(text).not.toContain('social');
  });

  it('sends each habit ready to show, with its latest "did" time', () => {
    const plan = planSync(firstLink, data({ lastUsed: { 'p-sugar': '2026-06-01T12:00:00.000Z', 'p-alc': '2026-11-25T20:00:00.000Z' } }), fresh, null, NOW);
    expect(plan.publish?.habits).toEqual([
      { id: 'p-alc', kind: 'alcohol', label: 'Alcohol', question: 'Did you have a drink?', created_at: alcohol.created_at, last_used_at: '2026-12-01T21:03:00.000Z' },
      { id: 'p-sugar', kind: 'custom', label: 'Sugar', question: 'Did you eat sweets?', created_at: sugar.created_at, last_used_at: '2026-06-01T12:00:00.000Z' },
      { id: 'w-nic', kind: 'nicotine', label: 'Nicotine', question: 'Did you use nicotine?', created_at: '2026-11-20T09:00:00.000Z', last_used_at: null },
    ]);
  });

  it('sends the newest moments of the last 90 days, capped', () => {
    const old: Moment = { ...phoneMoment, id: 'old', created_at: '2026-08-01T10:00:00.000Z' };
    const many = Array.from({ length: MAX_DOC_MOMENTS + 20 }, (_, i): Moment => ({
      ...phoneMoment, id: `m${String(i).padStart(4, '0')}`, created_at: new Date(Date.parse('2026-11-01T00:00:00.000Z') + i * 60_000).toISOString(),
    }));
    const doc = planSync(watchDoc([]), data({ moments: [old, ...many] }), fresh, null, NOW).publish!;
    expect(doc.moments).toHaveLength(MAX_DOC_MOMENTS);
    expect(doc.moments[0]?.id).toBe(`m${String(MAX_DOC_MOMENTS + 19).padStart(4, '0')}`);
    expect(doc.moments.some((m) => m.id === 'old')).toBe(false);
  });

  it('stores the link state once even when the watch sent nothing new', () => {
    const plan = planSync(watchDoc([]), data(), fresh, null, NOW);
    expect(plan.save).toEqual({ habits: [], moments: [], state: { ...fresh, watchId: 'watch-a' } });
    expect(planSync(watchDoc([]), data(), plan.save!.state, JSON.stringify(plan.save!.state), NOW).save).toBeNull();
  });
});

describe('readLinkState', () => {
  it('starts fresh from nothing or from damaged JSON', () => {
    expect(readLinkState(null, 'new')).toEqual({ phoneId: 'new', watchId: null, ackedSeq: 0, habitMap: {} });
    expect(readLinkState('{nope', 'new').phoneId).toBe('new');
    expect(readLinkState('{"phoneId":""}', 'new').phoneId).toBe('new');
  });

  it('keeps the stored phone id', () => {
    const state: LinkState = { phoneId: 'kept', watchId: 'w', ackedSeq: 7, habitMap: { a: 'b' } };
    expect(readLinkState(JSON.stringify(state), 'new')).toEqual(state);
  });
});

describe('phone and watch together', () => {
  const defaults = { presets: watchCopy.presets, feelingTags: watchCopy.feelingTags, helperTags: watchCopy.helperTags };

  it('a watch used alone, then linked, ends with everything on both and nothing pending', () => {
    let watch: WatchState = emptyWatchState('watch-a');
    watch = reduce(watch, { type: 'pickHabits', habits: [
      { id: 'w-alc', habitKind: 'alcohol', created_at: '2026-11-20T09:00:00.000Z' },
      { id: 'w-nic', habitKind: 'nicotine', created_at: '2026-11-20T09:00:00.000Z' },
    ] });
    watch = reduce(watch, { type: 'logMoment', moment: {
      id: 'w-m1', habit_id: 'w-alc', created_at: '2026-12-03T09:00:00.000Z', intensity: 7, context: 'home', feelings: [], outcome: 'rode_it_out', helpers: ['walk'],
    } });
    expect(planSync(JSON.parse(JSON.stringify(toWatchDoc(watch))), data(), fresh, null, NOW).publish).toBeNull();

    watch = reduce(watch, { type: 'link' });
    const plan = planSync(JSON.parse(JSON.stringify(toWatchDoc(watch))), data(), fresh, null, NOW);
    watch = reduce(watch, { type: 'phoneDoc', doc: JSON.parse(JSON.stringify(plan.publish)) });

    expect(watch.outbox).toEqual([]);
    const shown = view(watch, NOW.toISOString(), defaults);
    expect(shown.habits.map((h) => h.id)).toEqual(['p-alc', 'p-sugar', 'w-nic']);
    expect(shown.today.map((m) => [m.id, m.habitId])).toEqual([['w-m1', 'p-alc']]);
    expect(shown.habits[0]?.topHelpers).toEqual(['walk', 'music']);
    expect(shown.habits[0]?.reasons).toEqual(['Be present with my kids']);
  });
});
