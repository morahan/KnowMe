// Tags for feelings and helpers: the offered lists and how a typed word becomes one.
// Shared by Log and by the watch link, which sends the offered lists to a linked watch.

/** Custom tags stay short so chips do not crowd the group. The input allows more while typing. */
export const MAX_TAG_CHARS = 20;

/** Trim, collapse spaces, and cap a typed word at tag length. */
export function normalizeTag(raw: string): string {
  const clean = raw.trim().replace(/\s+/g, ' ');
  if (clean.length <= MAX_TAG_CHARS) return clean;
  const cut = clean.slice(0, MAX_TAG_CHARS);
  // Never end on half a word ("a deadline at work t"): back up to the last
  // whole word when there is one; a single long word is cut as is.
  const lastSpace = cut.lastIndexOf(' ');
  if (clean[MAX_TAG_CHARS] !== ' ' && lastSpace > 0) return cut.slice(0, lastSpace).trim();
  return cut.trim();
}

/** Settings keys holding each group's edited preset list (on-device only). */
export const FEELING_TAGS_SETTING = 'tag_presets.feelings';
export const HELPER_TAGS_SETTING = 'tag_presets.helpers';

/** The offered tags in a preset list: every preset except the Other entry, which only opens the custom input. */
export function defaultTags(presets: readonly string[]): string[] {
  return presets.filter((p) => p !== 'other');
}

/**
 * The preset list to offer: the stored list when it reads as a JSON array
 * (an empty array means every preset was removed), otherwise the defaults.
 * Entries are cleaned like typed tags, deduped, and never include `other`.
 */
export function parseStoredTags(raw: string | null, presets: readonly string[]): string[] {
  if (raw === null) return defaultTags(presets);
  let parsed: unknown;
  try {
    parsed = JSON.parse(raw);
  } catch {
    return defaultTags(presets);
  }
  if (!Array.isArray(parsed)) return defaultTags(presets);
  const out: string[] = [];
  for (const entry of parsed) {
    if (typeof entry !== 'string') continue;
    const tag = normalizeTag(entry);
    if (!tag || tag.toLowerCase() === 'other') continue;
    if (out.some((t) => t.toLowerCase() === tag.toLowerCase())) continue;
    out.push(tag);
  }
  return out;
}
