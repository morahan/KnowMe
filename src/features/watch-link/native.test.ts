import { readFileSync } from 'node:fs';
import { join } from 'node:path';

const root = join(__dirname, '../../..');
const read = (path: string) => readFileSync(join(root, path), 'utf8');

// native.ts describes the module in TypeScript and the native halves implement it by name.
// Nothing checks those names at build time, and a miss would fail silently: the link is optional.
describe('the native watch link matches native.ts', () => {
  const swift = read('modules/watch-link/ios/WatchLinkModule.swift');

  it('is registered under the name the app asks for', () => {
    expect(read('src/features/watch-link/native.ts')).toContain("requireOptionalNativeModule<WatchLinkNative>('WatchLink')");
    expect(swift).toContain('Name("WatchLink")');
    expect(JSON.parse(read('modules/watch-link/expo-module.config.json')).apple.modules).toEqual(['WatchLinkModule']);
  });

  it.each(['AsyncFunction("getWatchDoc")', 'AsyncFunction("publish")', 'Events("onWatchDoc")'])('has %s', (line) => {
    expect(swift).toContain(line);
  });

  it('starts the session at launch, so a document the watch left is there before any screen', () => {
    expect(JSON.parse(read('modules/watch-link/expo-module.config.json')).apple.appDelegateSubscribers).toEqual([
      'WatchLinkAppDelegateSubscriber',
    ]);
  });
});
