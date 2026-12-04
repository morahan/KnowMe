/// <reference types="node" />
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import watchCopy from '../../../watch-shared/copy.json';
import { MAX_OUTBOX_PER_DOC, parseWatchDoc } from './contract';
import { emptyWatchState, reduce, toWatchDoc, view } from './reference';
import type { ViewDefaults, WatchEvent, WatchState } from './reference';

const dir = join(process.cwd(), 'watch-shared', 'fixtures');
const defaults: ViewDefaults = { presets: watchCopy.presets, feelingTags: watchCopy.feelingTags, helperTags: watchCopy.helperTags };

type Fixture = { name: string; initial: WatchState; events: WatchEvent[]; now: string; expect: unknown };

const run = (f: Fixture) => {
  const state = f.events.reduce(reduce, f.initial);
  return { state, watchDoc: toWatchDoc(state), view: view(state, f.now, defaults) };
};

describe('watch fixtures', () => {
  const files = readdirSync(dir).filter((n) => /^watch-.*\.json$/.test(n));

  it('has fixtures to run', () => {
    expect(files.length).toBeGreaterThanOrEqual(10);
  });

  it.each(files)('%s matches the reference', (file) => {
    const path = join(dir, file);
    const fixture = JSON.parse(readFileSync(path, 'utf8')) as Fixture;
    const actual = JSON.parse(JSON.stringify(run(fixture))) as unknown;
    // `UPDATE_WATCH_FIXTURES=1 yarn test reference` rewrites the expected halves after a deliberate change.
    if (process.env.UPDATE_WATCH_FIXTURES) {
      writeFileSync(path, JSON.stringify({ ...fixture, expect: actual }, null, 2) + '\n');
      return;
    }
    expect(fixture.expect).not.toBeNull();
    expect(actual).toEqual(fixture.expect);
  });

  it.each(files)('%s publishes a document the phone accepts whole', (file) => {
    const fixture = JSON.parse(readFileSync(join(dir, file), 'utf8')) as Fixture;
    const doc = run(fixture).watchDoc;
    expect(parseWatchDoc(JSON.parse(JSON.stringify(doc)))?.doc).toEqual(doc);
  });
});

describe('watch documents', () => {
  const moment = (i: number) => ({
    id: `m${i}`, habit_id: 'h', created_at: '2026-12-01T10:00:00.000Z', intensity: 5,
    context: 'home' as const, feelings: [], outcome: 'used' as const, helpers: [],
  });

  it('publishes nothing but its id before Link', () => {
    const state = reduce(emptyWatchState('w'), { type: 'logMoment', moment: moment(1) });
    expect(toWatchDoc(state)).toEqual({ v: 1, watchId: 'w', linked: false, outbox: [] });
  });

  it('sends a long history in batches, oldest first', () => {
    let state = emptyWatchState('w');
    for (let i = 0; i < MAX_OUTBOX_PER_DOC + 50; i++) state = reduce(state, { type: 'logMoment', moment: moment(i) });
    state = reduce(state, { type: 'link' });
    const first = toWatchDoc(state).outbox;
    expect(first).toHaveLength(MAX_OUTBOX_PER_DOC);
    expect(first[0]?.seq).toBe(1);
    state = reduce(state, {
      type: 'phoneDoc',
      doc: { v: 1, phoneId: 'p', ack: { watchId: 'w', seq: MAX_OUTBOX_PER_DOC }, habits: [], reasons: [], moments: [], feelingTags: [], helperTags: [] },
    });
    expect(toWatchDoc(state).outbox.map((c) => c.seq)).toEqual(Array.from({ length: 50 }, (_, i) => MAX_OUTBOX_PER_DOC + 1 + i));
  });
});

describe('parseWatchDoc', () => {
  const good = { seq: 2, kind: 'moment', id: 'm', habit_id: 'h', created_at: '2026-12-01T10:00:00.000Z', intensity: 5, context: 'home', feelings: [], outcome: 'used', helpers: [] };

  it.each([null, 'x', [], { v: 2, watchId: 'w', linked: true, outbox: [] }, { v: 1, linked: true, outbox: [] }, { v: 1, watchId: 'w', linked: 'yes', outbox: [] }])(
    'rejects %p', (raw) => {
      expect(parseWatchDoc(raw)).toBeNull();
    },
  );

  it('drops a malformed change but still counts its seq, so the phone acknowledges it', () => {
    const parsed = parseWatchDoc({
      v: 1, watchId: 'w', linked: true,
      outbox: [good, { ...good, seq: 3, intensity: 11 }, { ...good, seq: 4, context: 'moon' }, { seq: 5, kind: 'habit', id: 'h', habitKind: 'custom', created_at: good.created_at }, { ...good, seq: 6, note: 'never read' }],
    });
    expect(parsed?.doc.outbox.map((c) => c.seq)).toEqual([2, 6]);
    expect(parsed?.maxSeq).toBe(6);
    expect(parsed?.doc.outbox[1]).not.toHaveProperty('note');
  });

  it('reads nothing from the outbox of a watch that is not linked', () => {
    expect(parseWatchDoc({ v: 1, watchId: 'w', linked: false, outbox: [good] })).toEqual({ doc: { v: 1, watchId: 'w', linked: false, outbox: [] }, maxSeq: 0 });
  });
});
