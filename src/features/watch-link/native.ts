import { requireOptionalNativeModule } from 'expo';

/**
 * The native half of the watch link (`modules/watch-link`). Documents cross
 * as JSON strings. Null where the module is not built in, so the phone app
 * runs the same with no watch support at all.
 */
export type WatchLinkNative = {
  /** The latest document the watch published, or null when there is none. */
  getWatchDoc(): Promise<string | null>;
  /** Replaces the document the watch reads. */
  publish(phoneDoc: string): Promise<void>;
  addListener(event: 'onWatchDoc', listener: () => void): { remove(): void };
};

export const watchLink = requireOptionalNativeModule<WatchLinkNative>('WatchLink');
