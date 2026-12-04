/* eslint-disable import/first -- jest.mock must precede the repo imports it mocks */
/**
 * Repository tests against an in-memory fake of the expo-sqlite async API.
 * The fake dispatches on the exact SQL the repos issue; it stores rows as
 * plain objects and implements the WHERE/ORDER clauses the repos use.
 */
type Row = Record<string, unknown>;

const tables: Record<string, Row[]> = { habits: [], reasons: [], moments: [], settings: [] };

function reset(): void {
  for (const k of Object.keys(tables)) tables[k] = [];
}

const fakeDb = {
  async runAsync(sql: string, ...args: unknown[]): Promise<void> {
    const s = sql.replace(/\s+/g, ' ').trim();
    if (s.startsWith('INSERT INTO habits')) {
      tables.habits!.push({ id: args[0], name: args[1], kind: args[2], question: args[3], created_at: args[4] });
    } else if (s.startsWith('UPDATE habits SET name = ?, question = ?')) {
      const row = tables.habits!.find((r) => r.id === args[2]);
      if (row) Object.assign(row, { name: args[0], question: args[1] });
    } else if (s.startsWith('UPDATE habits')) {
      const row = tables.habits!.find((r) => r.id === args[1]);
      if (row) row.name = args[0];
    } else if (s.startsWith('DELETE FROM habits')) {
      tables.habits = tables.habits!.filter((r) => r.id !== args[0]);
      tables.moments = tables.moments!.filter((r) => r.habit_id !== args[0]); // ON DELETE CASCADE
      tables.reasons = tables.reasons!.filter((r) => r.habit_id !== args[0]); // ON DELETE CASCADE
    } else if (s.startsWith('DELETE FROM reasons WHERE habit_id IS NULL')) {
      tables.reasons = tables.reasons!.filter((r) => r.habit_id !== null);
    } else if (s.startsWith('DELETE FROM reasons WHERE habit_id = ?')) {
      tables.reasons = tables.reasons!.filter((r) => r.habit_id !== args[0]);
    } else if (s.startsWith('DELETE FROM reasons')) {
      tables.reasons = [];
    } else if (s.startsWith('INSERT INTO reasons')) {
      tables.reasons!.push({ id: args[0], habit_id: args[1], text: args[2], sort_order: args[3] });
    } else if (s.startsWith('INSERT INTO moments')) {
      tables.moments!.push({
        id: args[0], habit_id: args[1], created_at: args[2], intensity: args[3], context: args[4],
        feelings: args[5], outcome: args[6], helpers: args[7], note: args[8], is_demo: args[9],
      });
    } else if (s.startsWith('DELETE FROM moments WHERE is_demo')) {
      tables.moments = tables.moments!.filter((r) => r.is_demo !== 1);
    } else if (s.startsWith('INSERT OR IGNORE INTO habits')) {
      if (!tables.habits!.some((r) => r.id === args[0])) {
        tables.habits!.push({ id: args[0], name: args[1], kind: args[2], question: args[3], created_at: args[4] });
      }
    } else if (s.startsWith('INSERT OR IGNORE INTO moments')) {
      if (!tables.moments!.some((r) => r.id === args[0])) {
        tables.moments!.push({
          id: args[0], habit_id: args[1], created_at: args[2], intensity: args[3], context: args[4],
          feelings: args[5], outcome: args[6], helpers: args[7], note: args[8], is_demo: args[9],
        });
      }
    } else if (s.startsWith('INSERT OR REPLACE INTO settings')) {
      tables.settings = tables.settings!.filter((r) => r.key !== args[0]);
      tables.settings.push({ key: args[0], value: args[1] });
    } else {
      throw new Error(`fakeDb: unhandled runAsync: ${s}`);
    }
  },
  async getAllAsync<T>(sql: string, ...args: unknown[]): Promise<T[]> {
    const s = sql.replace(/\s+/g, ' ').trim();
    if (s.startsWith('SELECT * FROM habits')) {
      return [...tables.habits!].sort(byStr('created_at')) as T[];
    }
    if (s.startsWith('SELECT * FROM reasons WHERE habit_id IS NULL')) {
      return tables.reasons!.filter((r) => r.habit_id === null)
        .sort((a, b) => (a.sort_order as number) - (b.sort_order as number)) as T[];
    }
    if (s.startsWith('SELECT * FROM reasons WHERE habit_id = ?')) {
      return tables.reasons!.filter((r) => r.habit_id === args[0])
        .sort((a, b) => (a.sort_order as number) - (b.sort_order as number)) as T[];
    }
    if (s.startsWith('SELECT * FROM reasons')) {
      return [...tables.reasons!].sort((a, b) =>
        (a.habit_id === null ? 0 : 1) - (b.habit_id === null ? 0 : 1)
        || String(a.habit_id ?? '').localeCompare(String(b.habit_id ?? ''))
        || (a.sort_order as number) - (b.sort_order as number)) as T[];
    }
    if (s.startsWith('SELECT habit_id, MAX(created_at) AS at FROM moments')) {
      const latest: Record<string, string> = {};
      for (const r of tables.moments!.filter((m) => m.outcome === 'used')) {
        const id = r.habit_id as string;
        if ((r.created_at as string) > (latest[id] ?? '')) latest[id] = r.created_at as string;
      }
      return Object.entries(latest).map(([habit_id, at]) => ({ habit_id, at })) as T[];
    }
    if (s.startsWith('SELECT * FROM reasons ORDER BY sort_order')) {
      return [...tables.reasons!].sort((a, b) => (a.sort_order as number) - (b.sort_order as number)) as T[];
    }
    if (s.startsWith('SELECT * FROM moments')) {
      return tables.moments!.filter((r) => (r.created_at as string) >= (args[0] as string))
        .sort((a, b) => byStr('created_at')(b, a)) as T[];
    }
    throw new Error(`fakeDb: unhandled getAllAsync: ${s}`);
  },
  async getFirstAsync<T>(sql: string, ...args: unknown[]): Promise<T | null> {
    const s = sql.replace(/\s+/g, ' ').trim();
    if (s.includes("outcome = 'used'")) {
      const rows = tables.moments!.filter((r) => r.habit_id === args[0] && r.outcome === 'used')
        .sort((a, b) => byStr('created_at')(b, a));
      return (rows[0] as T) ?? null;
    }
    if (s.startsWith('SELECT COUNT(*) AS n FROM moments WHERE is_demo')) {
      return { n: tables.moments!.filter((r) => r.is_demo === 1).length } as T;
    }
    if (s.startsWith('SELECT COUNT(*) AS n FROM moments')) {
      return { n: tables.moments!.length } as T;
    }
    if (s.startsWith('SELECT value FROM settings')) {
      const row = tables.settings!.find((r) => r.key === args[0]);
      return (row as T) ?? null;
    }
    throw new Error(`fakeDb: unhandled getFirstAsync: ${s}`);
  },
  async withTransactionAsync(fn: () => Promise<void>): Promise<void> {
    await fn();
  },
};

const byStr = (key: string) => (a: Row, b: Row) => String(a[key]).localeCompare(String(b[key]));

jest.mock('@/db/client', () => ({ db: fakeDb, migrate: () => undefined }));

import { addHabit, editHabit, listHabits, removeHabit, renameHabit } from './habits';
import { countMoments, deleteDemoMoments, hasDemoMoments, insertMoment, lastUsedAt, listMomentsSince } from './moments';
import { listAllReasons, listReasons, listReasonsForHabit, replaceReasons } from './reasons';
import { getInstallId, getSetting, setSetting } from './settings';
import { loadWatchLinkRows, saveWatchMerge } from './watchLink';

const base = {
  habit_id: 'h1', intensity: 6, context: 'home' as const, feelings: ['bored' as const],
  outcome: 'rode_it_out' as const, helpers: ['tea' as const], note: null,
};

beforeEach(reset);

describe('habits repo', () => {
  it('persists custom questions and edits without losing history or reasons', async () => {
    const habit = await addHabit('Sugar', 'custom', 'eat sweets');
    await insertMoment({ ...base, habit_id: habit.id });
    await replaceReasons(['Feel present'], habit.id);
    expect((await listHabits())[0]?.question).toBe('eat sweets');
    await editHabit(habit.id, 'Sweets', 'have sweets');
    expect((await listHabits())[0]).toMatchObject({ id: habit.id, name: 'Sweets', question: 'have sweets' });
    expect(await countMoments()).toBe(1);
    expect((await listReasonsForHabit(habit.id))[0]?.text).toBe('Feel present');
  });

  it('keeps preset questions null and supports legacy custom nulls', async () => {
    await addHabit('Cannabis', 'cannabis', 'ignored');
    await addHabit('Sugar', 'custom');
    expect((await listHabits()).map((habit) => habit.question)).toEqual([null, null]);
  });
  it('adds and lists habits in creation order', async () => {
    const a = await addHabit('cannabis', 'cannabis');
    await addHabit('Evening walks', 'custom');
    const all = await listHabits();
    expect(all.map((h) => h.name)).toEqual(['cannabis', 'Evening walks']);
    expect(all[0]!.id).toBe(a.id);
  });

  it('renames a habit in place, keeping its moments', async () => {
    const a = await addHabit('nicotine', 'nicotine');
    await insertMoment({ ...base, habit_id: a.id });
    await renameHabit(a.id, 'Vaping');
    const [renamed] = await listHabits();
    expect(renamed).toMatchObject({ id: a.id, name: 'Vaping', kind: 'nicotine' });
    expect(await countMoments()).toBe(1);
  });

  it('removes a habit and cascades its moments', async () => {
    const a = await addHabit('nicotine', 'nicotine');
    await insertMoment({ ...base, habit_id: a.id });
    await removeHabit(a.id);
    expect(await listHabits()).toEqual([]);
    expect(await countMoments()).toBe(0);
  });
});

describe('reasons repo', () => {
  it('trims, drops empties, caps at 8, keeps order', async () => {
    await replaceReasons(['  Sleep better ', '', 'Be present', 'a', 'b', 'c', 'd', 'e', 'f', 'g']);
    const rows = await listReasons();
    expect(rows.map((r) => r.text)).toEqual(['Sleep better', 'Be present', 'a', 'b', 'c', 'd', 'e', 'f']);
    expect(rows.map((r) => r.sort_order)).toEqual([0, 1, 2, 3, 4, 5, 6, 7]);
  });

  it('replaces rather than appends', async () => {
    await replaceReasons(['one']);
    await replaceReasons(['two']);
    expect((await listReasons()).map((r) => r.text)).toEqual(['two']);
  });

  it('keeps the universal list and per-habit lists apart', async () => {
    const a = await addHabit('nicotine', 'nicotine');
    const b = await addHabit('cannabis', 'cannabis');
    await replaceReasons(['For everyone']);
    await replaceReasons(['For my lungs'], a.id);
    await replaceReasons(['Clear head'], b.id);
    expect((await listReasons()).map((r) => r.text)).toEqual(['For everyone']);
    expect((await listReasonsForHabit(a.id)).map((r) => r.text)).toEqual(['For my lungs']);
    const all = (await listAllReasons()).map((r) => r.text);
    expect(all[0]).toBe('For everyone');
    expect(new Set(all)).toEqual(new Set(['For everyone', 'Clear head', 'For my lungs']));
    // Replacing one habit's list never touches the others.
    await replaceReasons(['New lungs reason'], a.id);
    expect((await listReasons()).map((r) => r.text)).toEqual(['For everyone']);
    expect((await listReasonsForHabit(b.id)).map((r) => r.text)).toEqual(['Clear head']);
    // Removing a habit cascades only its own reasons.
    await removeHabit(a.id);
    expect(await listReasonsForHabit(a.id)).toEqual([]);
    expect((await listReasons()).map((r) => r.text)).toEqual(['For everyone']);
  });
});

describe('moments repo', () => {
  it('round-trips JSON arrays and the demo flag', async () => {
    await insertMoment({ ...base, is_demo: true });
    const [m] = await listMomentsSince('2000-01-01T00:00:00.000Z');
    expect(m!.feelings).toEqual(['bored']);
    expect(m!.helpers).toEqual(['tea']);
    expect(m!.is_demo).toBe(true);
  });

  it('rejects out-of-range intensity and unknown enums', async () => {
    await expect(insertMoment({ ...base, intensity: 0 })).rejects.toThrow(RangeError);
    await expect(insertMoment({ ...base, intensity: 11 })).rejects.toThrow(RangeError);
    await expect(insertMoment({ ...base, intensity: 5.5 })).rejects.toThrow(RangeError);
    // @ts-expect-error deliberately invalid enum
    await expect(insertMoment({ ...base, context: 'moon' })).rejects.toThrow(RangeError);
  });

  it('lists newest first and finds last used', async () => {
    await insertMoment({ ...base, created_at: '2026-11-01T20:00:00.000Z' });
    await insertMoment({ ...base, outcome: 'used', helpers: [], created_at: '2026-11-02T21:00:00.000Z' });
    const all = await listMomentsSince('2026-10-01T00:00:00.000Z');
    expect(all.map((m) => m.outcome)).toEqual(['used', 'rode_it_out']);
    expect(await lastUsedAt('h1')).toBe('2026-11-02T21:00:00.000Z');
    expect(await lastUsedAt('other-habit')).toBeNull();
  });

  it('deletes only demo moments', async () => {
    await insertMoment({ ...base, is_demo: true });
    await insertMoment({ ...base });
    expect(await hasDemoMoments()).toBe(true);
    await deleteDemoMoments();
    expect(await countMoments()).toBe(1);
    expect(await hasDemoMoments()).toBe(false);
  });
});

describe('settings repo', () => {
  it('round-trips values and keeps a stable install id', async () => {
    await setSetting('k', 'v');
    expect(await getSetting('k')).toBe('v');
    expect(await getSetting('missing')).toBeNull();
    const id1 = await getInstallId();
    expect(await getInstallId()).toBe(id1);
    expect(id1.length).toBeGreaterThan(4);
  });
});

describe('watch link repo', () => {
  beforeEach(reset);

  it('saves watch rows once, however many times it is asked', async () => {
    const habit = await addHabit('Alcohol', 'alcohol');
    const fromWatch = { id: 'w-nic', name: 'Nicotine', kind: 'nicotine' as const, question: null, created_at: '2026-11-20T09:00:00.000Z' };
    const moment = {
      id: 'w-m1', habit_id: habit.id, created_at: '2026-12-01T21:10:00.000Z', intensity: 7, context: 'home' as const,
      feelings: ['stressed'], outcome: 'used' as const, helpers: [], note: null, is_demo: false,
    };
    await saveWatchMerge([fromWatch], [moment], 'watch_link', '{"ackedSeq":2}');
    await saveWatchMerge([fromWatch], [moment], 'watch_link', '{"ackedSeq":2}');

    const rows = await loadWatchLinkRows('2026-11-01T00:00:00.000Z');
    expect(rows.habits.map((h) => h.id).sort()).toEqual([habit.id, 'w-nic'].sort());
    expect(rows.moments).toEqual([moment]);
    expect(rows.lastUsed).toEqual({ [habit.id]: '2026-12-01T21:10:00.000Z' });
    expect(await getSetting('watch_link')).toBe('{"ackedSeq":2}');
  });

  it('reads moments from the window only, but the latest "did" time from all of them', async () => {
    const habit = await addHabit('Alcohol', 'alcohol');
    await insertMoment({ ...base, habit_id: habit.id, outcome: 'used', created_at: '2026-01-05T10:00:00.000Z' });
    const rows = await loadWatchLinkRows('2026-11-01T00:00:00.000Z');
    expect(rows.moments).toEqual([]);
    expect(rows.lastUsed).toEqual({ [habit.id]: '2026-01-05T10:00:00.000Z' });
  });
});
