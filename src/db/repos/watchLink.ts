import { db } from '@/db/client';
import type { Habit, Moment, Reason } from '@/db/schema';

type MomentRow = Omit<Moment, 'feelings' | 'helpers' | 'is_demo'> & { feelings: string; helpers: string; is_demo: number };

export type WatchLinkRows = {
  habits: Habit[];
  reasons: Reason[];
  /** Moments at or after `sinceIso`, newest first. */
  moments: Moment[];
  /** Habit id to the time of its latest "used" moment, over all time. */
  lastUsed: Record<string, string>;
};

/** Everything the phone's side of the watch link reads, in one place. */
export async function loadWatchLinkRows(sinceIso: string): Promise<WatchLinkRows> {
  const [habits, reasons, momentRows, used] = await Promise.all([
    db.getAllAsync<Habit>('SELECT * FROM habits ORDER BY created_at'),
    db.getAllAsync<Reason>('SELECT * FROM reasons ORDER BY sort_order'),
    db.getAllAsync<MomentRow>('SELECT * FROM moments WHERE created_at >= ? ORDER BY created_at DESC', sinceIso),
    db.getAllAsync<{ habit_id: string; at: string }>(
      "SELECT habit_id, MAX(created_at) AS at FROM moments WHERE outcome = 'used' GROUP BY habit_id",
    ),
  ]);
  return {
    habits,
    reasons,
    moments: momentRows.map((r) => ({
      ...r,
      feelings: JSON.parse(r.feelings) as string[],
      helpers: JSON.parse(r.helpers) as string[],
      is_demo: r.is_demo === 1,
    })),
    lastUsed: Object.fromEntries(used.map((u) => [u.habit_id, u.at])),
  };
}

/**
 * Saves what a linked watch sent, with the link state that says it was saved,
 * in one transaction. Rows already present are left alone, so saving the same
 * watch document twice changes nothing.
 */
export async function saveWatchMerge(habits: readonly Habit[], moments: readonly Moment[], linkStateKey: string, linkState: string): Promise<void> {
  await db.withTransactionAsync(async () => {
    for (const h of habits) {
      await db.runAsync(
        'INSERT OR IGNORE INTO habits (id, name, kind, question, created_at) VALUES (?, ?, ?, ?, ?)',
        h.id, h.name, h.kind, h.question, h.created_at,
      );
    }
    for (const m of moments) {
      await db.runAsync(
        `INSERT OR IGNORE INTO moments (id, habit_id, created_at, intensity, context, feelings, outcome, helpers, note, is_demo)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        m.id, m.habit_id, m.created_at, m.intensity, m.context,
        JSON.stringify(m.feelings), m.outcome, JSON.stringify(m.helpers), m.note, m.is_demo ? 1 : 0,
      );
    }
    await db.runAsync('INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)', linkStateKey, linkState);
  });
}
