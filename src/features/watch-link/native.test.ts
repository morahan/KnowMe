import { readFileSync } from 'node:fs';
import { join } from 'node:path';

const root = join(__dirname, '../../..');
const read = (path: string) => readFileSync(join(root, path), 'utf8');

// native.ts describes the module in TypeScript and the native halves implement it by name.
// Nothing checks those names at build time, and a miss would fail silently: the link is optional.
describe('the native watch link matches native.ts', () => {
  const config = JSON.parse(read('modules/watch-link/expo-module.config.json'));
  const halves = {
    swift: read('modules/watch-link/ios/WatchLinkModule.swift'),
    kotlin: read('modules/watch-link/android/src/main/java/com/freiolabs/knowme/watchlink/WatchLinkModule.kt'),
  };

  it('is registered under the name the app asks for', () => {
    expect(read('src/features/watch-link/native.ts')).toContain("requireOptionalNativeModule<WatchLinkNative>('WatchLink')");
    expect(config.apple.modules).toEqual(['WatchLinkModule']);
    expect(config.android.modules).toEqual(['com.freiolabs.knowme.watchlink.WatchLinkModule']);
    expect(halves.kotlin).toContain('package com.freiolabs.knowme.watchlink');
  });

  describe.each(Object.entries(halves))('%s', (_name, source) => {
    it.each(['Name("WatchLink")', 'AsyncFunction("getWatchDoc")', 'AsyncFunction("publish")', 'Events("onWatchDoc")'])('has %s', (line) => {
      expect(source).toContain(line);
    });
  });

  it('starts the Apple session at launch, so a document the watch left is there before any screen', () => {
    expect(config.apple.appDelegateSubscribers).toEqual(['WatchLinkAppDelegateSubscriber']);
  });
});

// The Wear OS app and the phone app find each other by these names. Each side spells them itself.
describe('the Wear OS link uses the same names on both sides', () => {
  const phone = read('modules/watch-link/android/src/main/java/com/freiolabs/knowme/watchlink/WatchLinkModule.kt');
  const watch = read('wear/app/src/main/java/com/freiolabs/knowme/wear/link/PhoneLink.kt');

  it('each side reads where the other writes', () => {
    expect(phone).toContain('PHONE_DOC_PATH = "/knowme/phone-doc"');
    expect(watch).toContain('Uri.parse("wear://*/knowme/phone-doc")');
    expect(watch).toContain('WATCH_DOC_PATH = "/knowme/watch-doc"');
    expect(phone).toContain('Uri.parse("wear://*/knowme/watch-doc")');
    expect(phone).toContain('const val KEY = "doc"');
    expect(watch).toContain('const val KEY = "doc"');
  });

  it('the phone declares the capability the watch looks for', () => {
    expect(watch).toContain('PHONE_CAPABILITY = "knowme_phone"');
    expect(read('modules/watch-link/android/src/main/res/values/wear.xml')).toContain('<item>knowme_phone</item>');
  });

  it('both apps are one package, which the Data Layer requires', () => {
    const phonePackage = JSON.parse(read('app.json')).expo.android.package;
    expect(read('wear/app/build.gradle.kts')).toContain(`applicationId = "${phonePackage}"`);
  });
});
