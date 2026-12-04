import type { Habit, Moment, Reason } from '@/db/schema';
import { DAY_MS } from '@/lib/dates';
import { habitLabel, habitQuestion, presetForKind } from '@/lib/habits';
import { DOC_MOMENT_DAYS, MAX_DOC_MOMENTS, parseWatchDoc } from '@/lib/watch/contract';
import type { PhoneDoc } from '@/lib/watch/contract';

/** The `settings` key that holds the link state as JSON. */
export const LINK_STATE_SETTING = 'watch_link';

export type LinkState = {
  /** Random id for this phone install. Never the proxy's rate-limit id. */
  phoneId: string;
  /** The watch install the acknowledgement below belongs to. */
  watchId: string | null;
  /** The highest watch change saved from that install. */
  ackedSeq: number;
  /** Watch habit id to the phone habit it merged into. */
  habitMap: Record<string, string>;
};

export type PhoneData = {
  habits: Habit[];
  reasons: Reason[];
  moments: Moment[];
  lastUsed: Record<string, string>;
  feelingTags: string[];
  helperTags: string[];
};

export type SyncPlan = {
  /** Rows to add, and the link state to store with them. Null when nothing changed. */
  save: { habits: Habit[]; moments: Moment[]; state: LinkState } | null;
  /** The document to publish. Null until the watch says the person tapped Link. */
  publish: PhoneDoc | null;
};

/** The stored link state, or a fresh one for a phone that has never linked. */
export function readLinkState(stored: string | null, newPhoneId: string): LinkState {
  const fresh: LinkState = { phoneId: newPhoneId, watchId: null, ackedSeq: 0, habitMap: {} };
  if (stored === null) return fresh;
  try {
    const v = JSON.parse(stored) as Partial<LinkState> | null;
    if (!v || typeof v.phoneId !== 'string' || !v.phoneId) return fresh;
    const map = v.habitMap && typeof v.habitMap === 'object' ? v.habitMap : {};
    return {
      phoneId: v.phoneId,
      watchId: typeof v.watchId === 'string' ? v.watchId : null,
      ackedSeq: typeof v.ackedSeq === 'number' && Number.isInteger(v.ackedSeq) && v.ackedSeq > 0 ? v.ackedSeq : 0,
      habitMap: Object.fromEntries(Object.entries(map).filter((e): e is [string, string] => typeof e[1] === 'string')),
    };
  } catch {
    return fresh;
  }
}

/**
 * One pass of the phone's side of the watch link, with no I/O. `raw` is
 * whatever the watch last published. `stored` is the link state as it sits
 * in settings, so the plan can tell when it needs saving.
 */
export function planSync(raw: unknown, data: PhoneData, state: LinkState, stored: string | null, now: Date): SyncPlan {
  const parsed = parseWatchDoc(raw);
  if (!parsed || !parsed.doc.linked) return { save: null, publish: null };
  const { doc } = parsed;

  // A different watch install counts its changes from 1 again.
  const acked = state.watchId === doc.watchId ? state.ackedSeq : 0;
  const habitMap = { ...state.habitMap };
  const habits = [...data.habits];
  const newHabits: Habit[] = [];
  const newMoments: Moment[] = [];
  const knownMoments = new Set(data.moments.map((m) => m.id));

  for (const change of doc.outbox) {
    if (change.seq <= acked) continue;
    if (change.kind === 'habit') {
      if (habitMap[change.id] || habits.some((h) => h.id === change.id)) continue;
      const same = habits.find((h) => h.kind === change.habitKind);
      if (same) {
        habitMap[change.id] = same.id;
        continue;
      }
      const habit: Habit = {
        id: change.id, name: presetForKind(change.habitKind)!.label, kind: change.habitKind, question: null, created_at: change.created_at,
      };
      habits.push(habit);
      newHabits.push(habit);
      continue;
    }
    const habitId = habitMap[change.habit_id] ?? change.habit_id;
    // A moment for a habit the phone no longer tracks has nowhere to go. It is still acknowledged.
    if (!habits.some((h) => h.id === habitId) || knownMoments.has(change.id)) continue;
    knownMoments.add(change.id);
    newMoments.push({
      id: change.id, habit_id: habitId, created_at: change.created_at, intensity: change.intensity, context: change.context,
      feelings: change.feelings, outcome: change.outcome, helpers: change.helpers, note: null, is_demo: false,
    });
  }

  const next: LinkState = { phoneId: state.phoneId, watchId: doc.watchId, ackedSeq: Math.max(acked, parsed.maxSeq), habitMap };
  const changed = newHabits.length > 0 || newMoments.length > 0 || JSON.stringify(next) !== stored;

  const lastUsed = { ...data.lastUsed };
  for (const m of newMoments) {
    if (m.outcome === 'used' && m.created_at > (lastUsed[m.habit_id] ?? '')) lastUsed[m.habit_id] = m.created_at;
  }
  const since = new Date(now.getTime() - DOC_MOMENT_DAYS * DAY_MS).toISOString();
  const moments = [...data.moments, ...newMoments]
    .filter((m) => m.created_at >= since)
    .sort((a, b) => (a.created_at === b.created_at ? (a.id < b.id ? -1 : 1) : a.created_at < b.created_at ? 1 : -1))
    .slice(0, MAX_DOC_MOMENTS);

  return {
    save: changed ? { habits: newHabits, moments: newMoments, state: next } : null,
    publish: {
      v: 1,
      phoneId: next.phoneId,
      ack: { watchId: doc.watchId, seq: next.ackedSeq },
      habits: habits.map((h) => ({
        id: h.id, kind: h.kind, label: habitLabel(h), question: habitQuestion(h), created_at: h.created_at, last_used_at: lastUsed[h.id] ?? null,
      })),
      reasons: data.reasons.map((r) => ({ id: r.id, habit_id: r.habit_id, text: r.text, sort_order: r.sort_order })),
      // Only what Today and I'm in it show on the watch. Never the note.
      moments: moments.map((m) => ({ id: m.id, habit_id: m.habit_id, created_at: m.created_at, intensity: m.intensity, outcome: m.outcome, helpers: m.helpers })),
      feelingTags: data.feelingTags,
      helperTags: data.helperTags,
    },
  };
}
