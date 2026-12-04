/**
 * The watch apps read their words from `watch-shared/copy.json`. The phone
 * keeps its own in each feature's `copy.ts`. This test is the guard that
 * a phrase both show never reads two ways.
 */
import watchCopy from '../../../watch-shared/copy.json';
import { CONTEXTS, FEELINGS, HELPERS } from '@/db/schema';
import type { Habit } from '@/db/schema';
import { copy as inIt } from '@/features/in-it/copy';
import { copy as log } from '@/features/log-moment/copy';
import { defaultTags } from '@/features/log-moment/logic';
import { copy as safety } from '@/features/safety/copy';
import { copy as setup } from '@/features/setup/copy';
import { copy as today } from '@/features/today/copy';
import { PRESET_HABITS } from '@/lib/habits';

const s = watchCopy.strings;

describe('watch copy parity', () => {
  it('names and asks about each preset the way the phone does', () => {
    expect(Object.keys(watchCopy.presets).sort()).toEqual(PRESET_HABITS.map((p) => p.kind).sort());
    for (const preset of PRESET_HABITS) {
      const habit: Habit = { id: 'x', name: preset.label, kind: preset.kind, question: null, created_at: '' };
      expect(watchCopy.presets[preset.kind]).toEqual({ label: preset.label, question: log.outcome(habit) });
    }
  });

  it('offers the same places and default tags', () => {
    expect(watchCopy.contexts).toEqual([...CONTEXTS]);
    expect(watchCopy.feelingTags).toEqual(defaultTags(FEELINGS));
    expect(watchCopy.helperTags).toEqual(defaultTags(HELPERS));
  });

  it('shares its phrases with the phone screens', () => {
    expect(s.setupTitle).toBe(setup.title);
    expect(s.done).toBe(setup.done);
    expect([s.todayTitle, s.imInIt, s.todayEmpty]).toEqual([today.title, today.imInIt, today.empty]);
    expect([s.daySince, s.daysSince]).toEqual([today.daysSince(1), today.daysSince(2)]);
    expect([s.logHabit, s.logIntensity, s.logContext, s.logFeelings, s.logHelpers]).toEqual(
      [log.habit, log.intensity, log.context, log.feelings, log.helpers],
    );
    expect([s.yes, s.no, s.save]).toEqual([log.yes, log.no, log.save]);
    expect([s.breatheIn, s.breatheOut, s.yourReasons, s.whatHelps, s.whereNow, s.through, s.close]).toEqual(
      [inIt.breatheIn, inIt.breatheOut, inIt.yourReasons, inIt.whatHelps, inIt.whereNow, inIt.through, inIt.close],
    );
    expect(s.supportBody).toBe(safety.body);
    expect(s.noPhoneBody.replace('%@', '988')).toBe(safety.noPhoneBody('988'));
  });

  it('follows the voice rules: no exclamation points, no emoji', () => {
    const all = [...Object.values(s), ...watchCopy.support.flatMap((l) => [l.label, l.detail])];
    for (const text of all) {
      expect(text).not.toMatch(/!/);
      expect(text).not.toMatch(/\p{Extended_Pictographic}/u);
    }
  });
});
