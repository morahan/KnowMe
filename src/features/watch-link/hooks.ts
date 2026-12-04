import { useEffect } from 'react';
import { AppState } from 'react-native';
import { onDbChange } from '@/db/client';
import { getSetting } from '@/db/repos/settings';
import { loadWatchLinkRows, saveWatchMerge } from '@/db/repos/watchLink';
import { FEELINGS, HELPERS } from '@/db/schema';
import { DAY_MS } from '@/lib/dates';
import { newId } from '@/lib/ids';
import { FEELING_TAGS_SETTING, HELPER_TAGS_SETTING, parseStoredTags } from '@/lib/tags';
import { DOC_MOMENT_DAYS } from '@/lib/watch/contract';
import { LINK_STATE_SETTING, planSync, readLinkState } from './logic';
import { watchLink } from './native';
import type { WatchLinkNative } from './native';

/** Reads what the watch published, saves it, and publishes the phone's reply. Safe to run any number of times. */
export async function syncOnce(native: WatchLinkNative, now = new Date()): Promise<void> {
  const text = await native.getWatchDoc();
  if (text === null) return;
  let raw: unknown;
  try {
    raw = JSON.parse(text);
  } catch {
    return;
  }
  const [rows, stored, feelings, helpers] = await Promise.all([
    loadWatchLinkRows(new Date(now.getTime() - DOC_MOMENT_DAYS * DAY_MS).toISOString()),
    getSetting(LINK_STATE_SETTING),
    getSetting(FEELING_TAGS_SETTING),
    getSetting(HELPER_TAGS_SETTING),
  ]);
  const data = { ...rows, feelingTags: parseStoredTags(feelings, FEELINGS), helperTags: parseStoredTags(helpers, HELPERS) };
  const plan = planSync(raw, data, readLinkState(stored, newId()), stored, now);
  if (plan.save) {
    await saveWatchMerge(plan.save.habits, plan.save.moments, LINK_STATE_SETTING, JSON.stringify(plan.save.state));
  }
  if (plan.publish) await native.publish(JSON.stringify(plan.publish));
}

/**
 * Keeps a linked watch and this phone in step while the app is open: on
 * launch, when the watch publishes, when the app comes forward or leaves,
 * and after any local write. Does nothing where there is no watch support.
 */
export function useWatchLink(): void {
  useEffect(() => {
    const native = watchLink;
    if (!native) return;
    let running = false;
    let again = false;
    let timer: ReturnType<typeof setTimeout> | undefined;
    const run = () => {
      if (running) {
        again = true;
        return;
      }
      running = true;
      // The link is a bonus. A failed pass must never surface in a screen; the next trigger tries again.
      syncOnce(native).catch(() => undefined).finally(() => {
        running = false;
        if (again) {
          again = false;
          run();
        }
      });
    };
    // A save touches several rows; one pass after they settle is enough.
    const soon = () => {
      clearTimeout(timer);
      timer = setTimeout(run, 400);
    };
    run();
    const watchSub = native.addListener('onWatchDoc', run);
    const appSub = AppState.addEventListener('change', run);
    const stopDb = onDbChange(soon);
    return () => {
      clearTimeout(timer);
      watchSub.remove();
      appSub.remove();
      stopDb();
    };
  }, []);
}
