/**
 * Reference for the logic both watch apps implement (Swift and Kotlin).
 * Not used by the phone app. `reference.test.ts` runs it against
 * `watch-shared/fixtures/watch-*.json`, and the watch apps' own tests run
 * the same fixtures, so the three stay in step.
 */
import type { PhoneDoc, PhoneDocMoment, PresetKind, WatchChange, WatchDoc, WatchMomentChange } from './contract';
import { MAX_OUTBOX_PER_DOC } from './contract';

export type LocalHabit = { id: string; habitKind: PresetKind; created_at: string };

export type WatchState = {
  watchId: string;
  linked: boolean;
  nextSeq: number;
  /** Presets picked on the watch. Kept for good: they name habits in changes the phone has not confirmed. */
  localHabits: LocalHabit[];
  outbox: WatchChange[];
  /** The last PhoneDoc applied. Null until the first one arrives. */
  phone: PhoneDoc | null;
  /** The phone install this watch agreed to share with. Null from each Link tap until that phone first answers. */
  linkedPhoneId: string | null;
};

export type NewWatchMoment = Omit<WatchMomentChange, 'seq' | 'kind'>;

export type WatchEvent =
  | { type: 'pickHabits'; habits: LocalHabit[] }
  | { type: 'logMoment'; moment: NewWatchMoment }
  | { type: 'link' }
  | { type: 'notNow' }
  | { type: 'phoneDoc'; doc: PhoneDoc };

export const emptyWatchState = (watchId: string): WatchState => ({
  watchId, linked: false, nextSeq: 1, localHabits: [], outbox: [], phone: null, linkedPhoneId: null,
});

export function reduce(state: WatchState, event: WatchEvent): WatchState {
  switch (event.type) {
    case 'pickHabits': {
      const fresh = event.habits.filter((h) => !state.localHabits.some((l) => l.habitKind === h.habitKind));
      const changes: WatchChange[] = fresh.map((h, i) => ({ seq: state.nextSeq + i, kind: 'habit', ...h }));
      return {
        ...state,
        nextSeq: state.nextSeq + fresh.length,
        localHabits: [...state.localHabits, ...fresh],
        outbox: [...state.outbox, ...changes],
      };
    }
    case 'logMoment':
      return {
        ...state,
        nextSeq: state.nextSeq + 1,
        outbox: [...state.outbox, { seq: state.nextSeq, kind: 'moment', ...event.moment }],
      };
    case 'link':
      // Each Link is a fresh yes: whichever phone answers next is the one agreed to.
      return { ...state, linked: true, linkedPhoneId: null };
    case 'notNow':
      return { ...state, linked: false };
    case 'phoneDoc': {
      // Only a linked watch takes the phone's copy. A new phone install asks again.
      if (!state.linked) return state;
      if (state.linkedPhoneId !== null && state.linkedPhoneId !== event.doc.phoneId) return { ...state, linked: false };
      const ack = event.doc.ack;
      const acked = ack && ack.watchId === state.watchId ? ack.seq : 0;
      return {
        ...state,
        phone: event.doc,
        linkedPhoneId: event.doc.phoneId,
        outbox: state.outbox.filter((c) => c.seq > acked),
      };
    }
  }
}

/** What the watch publishes. Nothing but its id leaves the watch before Link. */
export function toWatchDoc(state: WatchState): WatchDoc {
  return {
    v: 1,
    watchId: state.watchId,
    linked: state.linked,
    outbox: state.linked ? state.outbox.slice(0, MAX_OUTBOX_PER_DOC) : [],
  };
}

export type PresetCopy = Record<PresetKind, { label: string; question: string }>;
export type ViewHabit = { id: string; label: string; question: string; daysSince: number; topHelpers: string[]; reasons: string[] };
export type ViewMoment = { id: string; habitId: string; created_at: string; intensity: number };
export type WatchView = { habits: ViewHabit[]; today: ViewMoment[]; feelingTags: string[]; helperTags: string[] };
export type ViewDefaults = { presets: PresetCopy; feelingTags: string[]; helperTags: string[] };

const DAY_MS = 24 * 60 * 60 * 1000;
/** Calendar day number in UTC. The watch apps take a time zone; the fixtures use UTC. */
const dayIndex = (iso: string) => Math.floor(Date.parse(iso) / DAY_MS);

export function view(state: WatchState, now: string, defaults: ViewDefaults): WatchView {
  const phoneHabits = state.phone?.habits ?? [];
  const pendingHabitIds = new Set(state.outbox.filter((c) => c.kind === 'habit').map((c) => c.id));
  // Before the first PhoneDoc every local habit shows. After it, only those the phone has not confirmed and does not already track.
  const localOnly = state.localHabits.filter(
    (l) => (!state.phone || pendingHabitIds.has(l.id)) && !phoneHabits.some((p) => p.kind === l.habitKind),
  );

  /** The habit a moment belongs to, as shown: the phone's habit wins over a local one of the same kind. */
  const resolve = (habitId: string): string | null => {
    if (phoneHabits.some((p) => p.id === habitId)) return habitId;
    const local = state.localHabits.find((l) => l.id === habitId);
    if (!local) return null;
    const samePreset = phoneHabits.find((p) => p.kind === local.habitKind);
    if (samePreset) return samePreset.id;
    return localOnly.some((l) => l.id === habitId) ? habitId : null;
  };

  const seen = new Set<string>();
  const moments: PhoneDocMoment[] = [];
  const add = (m: PhoneDocMoment) => {
    const habitId = resolve(m.habit_id);
    if (!habitId || seen.has(m.id)) return;
    seen.add(m.id);
    moments.push({ id: m.id, habit_id: habitId, created_at: m.created_at, intensity: m.intensity, outcome: m.outcome, helpers: m.helpers });
  };
  for (const c of state.outbox) if (c.kind === 'moment') add(c);
  for (const m of state.phone?.moments ?? []) add(m);
  // Newest first; id breaks ties so every platform walks the same order.
  moments.sort((a, b) => (a.created_at === b.created_at ? (a.id < b.id ? -1 : 1) : a.created_at < b.created_at ? 1 : -1));

  const today = dayIndex(now);
  const topHelpers = (habitId: string): string[] => {
    const order: string[] = [];
    const counts = new Map<string, number>();
    for (const m of moments) {
      if (m.habit_id !== habitId || m.outcome !== 'rode_it_out') continue;
      for (const h of m.helpers) {
        if (!counts.has(h)) order.push(h);
        counts.set(h, (counts.get(h) ?? 0) + 1);
      }
    }
    // Stable: equal counts keep first-seen order.
    return [...order].sort((a, b) => counts.get(b)! - counts.get(a)!).slice(0, 3);
  };
  const reasons = (habitId: string): string[] => {
    const all = [...(state.phone?.reasons ?? [])].sort((a, b) => a.sort_order - b.sort_order);
    const own = all.filter((r) => r.habit_id === habitId);
    return (own.length > 0 ? own : all.filter((r) => r.habit_id === null)).map((r) => r.text);
  };
  const daysSince = (habitId: string, createdAt: string, lastUsedAt: string | null): number => {
    let from = lastUsedAt;
    for (const m of moments) {
      if (m.habit_id === habitId && m.outcome === 'used' && (!from || m.created_at > from)) from = m.created_at;
    }
    return Math.max(0, today - dayIndex(from ?? createdAt));
  };

  const habits: ViewHabit[] = [
    ...phoneHabits.map((p) => ({
      id: p.id, label: p.label, question: p.question,
      daysSince: daysSince(p.id, p.created_at, p.last_used_at), topHelpers: topHelpers(p.id), reasons: reasons(p.id),
    })),
    ...localOnly.map((l) => ({
      id: l.id, label: defaults.presets[l.habitKind].label, question: defaults.presets[l.habitKind].question,
      daysSince: daysSince(l.id, l.created_at, null), topHelpers: topHelpers(l.id), reasons: reasons(l.id),
    })),
  ];
  return {
    habits,
    today: moments
      .filter((m) => dayIndex(m.created_at) === today)
      .map((m) => ({ id: m.id, habitId: m.habit_id, created_at: m.created_at, intensity: m.intensity })),
    feelingTags: state.phone?.feelingTags ?? defaults.feelingTags,
    helperTags: state.phone?.helperTags ?? defaults.helperTags,
  };
}
