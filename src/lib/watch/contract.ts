import { CONTEXTS, HABIT_KINDS, OUTCOMES } from '@/db/schema';
import type { Context, HabitKind, Outcome, Reason } from '@/db/schema';

/**
 * The watch link (WATCH_PLAN.md). Two documents, one per side. Each side
 * overwrites its own and reads the other's latest copy. Nothing in either
 * document is a note, and neither goes to a KnowMe server.
 */
export type PresetKind = Exclude<HabitKind, 'custom'>;

export type WatchHabitChange = { seq: number; kind: 'habit'; id: string; habitKind: PresetKind; created_at: string };
export type WatchMomentChange = {
  seq: number;
  kind: 'moment';
  id: string;
  habit_id: string;
  created_at: string;
  intensity: number;
  context: Context;
  feelings: string[];
  outcome: Outcome;
  helpers: string[];
};
export type WatchChange = WatchHabitChange | WatchMomentChange;

/** Written by the watch. `outbox` is empty until the person taps Link. */
export type WatchDoc = { v: 1; watchId: string; linked: boolean; outbox: WatchChange[] };

/** A habit as the watch shows it. The phone sends the label and the question ready to display. */
export type PhoneDocHabit = {
  id: string;
  kind: HabitKind;
  label: string;
  question: string;
  created_at: string;
  last_used_at: string | null;
};
/** No note, no context, no feelings: the watch only needs what Today and I'm in it show. */
export type PhoneDocMoment = {
  id: string;
  habit_id: string;
  created_at: string;
  intensity: number;
  outcome: Outcome;
  helpers: string[];
};

/** Written by the phone, and only after it reads `linked: true`. */
export type PhoneDoc = {
  v: 1;
  phoneId: string;
  /** The highest watch change the phone has saved, and which watch install it came from. */
  ack: { watchId: string; seq: number } | null;
  habits: PhoneDocHabit[];
  reasons: Reason[];
  moments: PhoneDocMoment[];
  feelingTags: string[];
  helperTags: string[];
};

/** How many changes one WatchDoc carries. A longer history drains over several exchanges. */
export const MAX_OUTBOX_PER_DOC = 200;
/** The phone sends moments from this many days back, newest first, up to MAX_DOC_MOMENTS. */
export const DOC_MOMENT_DAYS = 90;
export const MAX_DOC_MOMENTS = 300;
const MAX_TAGS = 16;
const MAX_TAG_CHARS = 140;
const PRESET_KINDS: readonly string[] = HABIT_KINDS.filter((k) => k !== 'custom');

const isRecord = (v: unknown): v is Record<string, unknown> => typeof v === 'object' && v !== null && !Array.isArray(v);
const isId = (v: unknown): v is string => typeof v === 'string' && v.length > 0 && v.length <= 64;
const isIso = (v: unknown): v is string => typeof v === 'string' && !Number.isNaN(Date.parse(v));
const isSeq = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v) && v > 0;
const isTags = (v: unknown): v is string[] =>
  Array.isArray(v) && v.length <= MAX_TAGS && v.every((t) => typeof t === 'string' && t.length > 0 && t.length <= MAX_TAG_CHARS);

function parseChange(v: unknown): WatchChange | null {
  if (!isRecord(v) || !isSeq(v.seq) || !isId(v.id) || !isIso(v.created_at)) return null;
  if (v.kind === 'habit') {
    if (typeof v.habitKind !== 'string' || !PRESET_KINDS.includes(v.habitKind)) return null;
    return { seq: v.seq, kind: 'habit', id: v.id, habitKind: v.habitKind as PresetKind, created_at: v.created_at };
  }
  if (v.kind !== 'moment') return null;
  const { intensity, context, outcome } = v;
  if (!isId(v.habit_id) || typeof intensity !== 'number' || !Number.isInteger(intensity) || intensity < 1 || intensity > 10) return null;
  if (!CONTEXTS.includes(context as Context) || !OUTCOMES.includes(outcome as Outcome)) return null;
  if (!isTags(v.feelings) || !isTags(v.helpers)) return null;
  return {
    seq: v.seq, kind: 'moment', id: v.id, habit_id: v.habit_id, created_at: v.created_at, intensity,
    context: context as Context, feelings: v.feelings, outcome: outcome as Outcome, helpers: v.helpers,
  };
}

export type ParsedWatchDoc = {
  doc: WatchDoc;
  /** The highest `seq` the watch sent, counting entries that failed to parse, so a bad entry is acknowledged and never resent forever. */
  maxSeq: number;
};

/**
 * The one place watch data enters the phone. Returns null for anything that
 * is not a version 1 document. A malformed change is dropped, not fatal.
 */
export function parseWatchDoc(raw: unknown): ParsedWatchDoc | null {
  if (!isRecord(raw) || raw.v !== 1 || !isId(raw.watchId) || typeof raw.linked !== 'boolean' || !Array.isArray(raw.outbox)) return null;
  const entries = raw.outbox.slice(0, MAX_OUTBOX_PER_DOC);
  let maxSeq = 0;
  const outbox: WatchChange[] = [];
  for (const entry of entries) {
    if (isRecord(entry) && isSeq(entry.seq)) maxSeq = Math.max(maxSeq, entry.seq);
    const change = parseChange(entry);
    if (change) outbox.push(change);
  }
  outbox.sort((a, b) => a.seq - b.seq);
  return { doc: { v: 1, watchId: raw.watchId, linked: raw.linked, outbox: raw.linked ? outbox : [] }, maxSeq: raw.linked ? maxSeq : 0 };
}
