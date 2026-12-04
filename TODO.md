# TODO.md

## Watch apps (WATCH_PLAN.md)
- [ ] PR3, the standalone Apple Watch app, waits for review before it merges. Screenshots: `just prebuild && just watch-walk`, then `dist/watch-walk/` (2026-12-03).
- [ ] PR4, the Apple link, waits for review before it merges. Proof: `just prebuild && just watch-link-walk`, then `dist/watch-link-walk/` (2026-12-03).
- [ ] The Apple link is proven on paired simulators only. Not proven without an Apple Watch: the link on real hardware, how long a document takes to cross with the phone asleep, and the largest document a real pair accepts. The largest seen in the simulator was 58.6 KB, and the worst case by arithmetic is 68.7 KB (200 changes, or 300 moments and 20 habits) (2026-12-03).
- [ ] Unlinking is one-sided: after Not now the phone stops publishing, and the watch keeps the last copy it was sent until the app is deleted. Decide whether Not now should also drop the phone's copy from the watch (2026-12-03).
- [ ] Time the watch Log flow by hand on a real watch. The target is under 10 seconds. The test robot took 18 seconds for the long path (8 taps: Log, Next, where, one feeling, Next, No, one helper, Save) on a loaded Mac (2026-12-03).
- [ ] Not proven without an Apple Watch: wrist taps at each turn of the breath, the breath continuing with the wrist down, and Get support rows starting a call or a text (2026-12-03).
- [ ] The watch UI test target is added to the generated `ios/` project by `scripts/add-watch-uitests.rb`. It needs `xcodeproj`, the gem CocoaPods installs for the system Ruby. Wire `just watch-walk` into CI in PR7 if Xcode Cloud can run it (2026-12-03).
- [ ] `ReflectCard › gives up with the calm error when the proxy never answers` fails in about half of full `yarn test` runs while this Mac is under heavy load (load average over 100 from other work), and passes alone 3 of 3 times. Nothing under `src/features/reflect` changed on this branch. Find why its fake-timer wait depends on real time (2026-12-03).
- [ ] PR2 live walk of the phone app is not done. The Device panel driver answered "Remote daemon RPC protocol is incompatible" (daemon 0.21.36 running, 0.21.41 required), and restarting it would cut off other sessions. Walk Setup, Log, Today, I'm in it, Patterns, and Me on iOS and Android once it works, and confirm a moment still saves with the database change listener on (2026-12-03).
- [ ] iOS cold start with and without the watch link is not resolved. 15 interleaved launches each gave medians of 2.02 s without and 1.96 s with, on a Mac with a load average above 40, where sets vary by up to 14 percent. The limit is a 50 ms rise. Measure on a quiet machine: build once with `modules/watch-link/expo-module.config.json` moved away and once with it in place (`pod install` after each), then run `PhoneWalk/testLaunchTime` against each build in turn (2026-12-03).
- [ ] Onboarding still says "Everything stays on this phone. No account." It is true until a person links a watch, which is their own choice. Revisit the line, and the store screenshot that shows it, when the watch apps ship (2026-12-03).
- [ ] A new phone install starts from its own data plus what the watch had not yet confirmed. Restoring a phone from a linked watch is not built (2026-12-03).
- [ ] PR5, the standalone Wear OS app, waits for review before it merges. Screenshots: `just wear-test`, then `dist/wear-walk/` (2026-12-03).
- [ ] The Wear OS app has never run on a watch or an emulator. Not proven: wrist taps, the crown turning the number and scrolling, swipe-to-dismiss on every screen, the clock sliding away as a page scrolls, the breath with the wrist down, Get support starting a call, and cold start under 1.5 seconds. Connect the real watch over `adb`, or get an emulator to boot, and walk it (2026-12-03).
- [ ] On Wear OS the screen is kept on for the breath, but nothing keeps the app in front if the watch returns to its face. The session survives by its end time and reopens on the breath. Consider an ongoing activity so the watch face shows a way back (2026-12-03).
- [ ] The Wear walk runs on Android 15 under Robolectric. Move it to Android 16 when the build moves to Java 21 (2026-12-03).
- [ ] PR6, the Wear OS link, waits for review, and for its first real run. The watch half passes its walk against a stand-in phone (`just wear-test`, `dist/wear-link-walk/`), and the phone half compiles. Nothing has crossed a real Data Layer. First run: install a debug build of each app, signed with the same debug key, on the real watch and its phone over `adb`, and walk the five PR4 scenarios plus Bluetooth off and on (2026-12-03).
- [ ] Not known until that run: whether a data item the watch wrote before the phone app was installed reaches the new install (the watch stamps each launch so its first send is always new), and how long a document takes to cross with the phone asleep (2026-12-03).
- [ ] A phone paired with two watches reads the first watch document it finds. Release 1 supports one linked watch per phone (2026-12-03).
- [ ] Spike C, the Wear OS link, is not run. No new Android emulator boots on this Mac (even `knowme_pixel` dies with SIGSEGV, from the shell and from the Device panel) while `Pixel_7_API_36` and `WF_Pixel_Fold_API_36` from other work keep running. Emulator pairing also needs a Google sign-in on a Play Store phone image, because the pairing app only comes from Play. Run it on the real watch and phone over `adb`, or on emulators after a restart and a sign-in. The spike apps are on branch `spike/watch-pr0` under `spikes/wear-link/` (2026-12-03).
- [ ] App Store Connect reports version 0.0.3 as approved, but `app.json` on `main` says 0.0.2 build 8. Find out what shipped 0.0.3 and bring `app.json` in line before the next upload (2026-12-03).
- [ ] The Wear OS system image `android-36;android-wear-signed` and the phone image `android-36;google_apis_playstore` are downloaded. AVD `knowme_wear` exists (2026-12-03).

- [ ] PR7, release prep, is done as far as it goes without an upload (2026-12-03). Ready: `just deploy-wear` (signed bundle checked against the upload key), the iOS recipe that signs both apps, `app.json` at 0.1.0 build 9, store text and watch screenshots in `marketing/ios/v0.1.0` and `marketing/android/v0.1.0`, and the privacy policy source. Not done, each needs an upload and so the go: `altool --validate-app` on the 0.1.0 archive, the Wear OS internal track, TestFlight.
- [ ] The live privacy page at knowmejournal.com/privacy still has the 0.0.1 text. `marketing/shared/legal/PRIVACY_POLICY.md` now covers the watch apps and the link. Publish it before 0.1.0 is submitted.
- [ ] Store art and one app line still say "only on this phone" where a linked watch makes untrue: phone screenshot `05-privacy.png` on both stores, the Play feature graphic and the App Store header ("Stored only on your phone."), and the onboarding hint ("Everything stays on this phone. No account."). The 0.1.0 descriptions say "your own devices". Decide whether to redraw the images (`marketing/tools/generate_screenshots.py`).
- [ ] Watch store screenshots are stand-ins: Apple's come from the simulator's Debug build and `04-breath.png` shows the red "no iPhone" mark; Wear OS's come from the JVM walk. Shoot both sets again from the builds that ship.
- [ ] `app.json` said build 8 was next, but build 8 went to the App Store as 0.0.3 on 2026-11-25 from somewhere else. `app.json` now holds 9. Whether Play has a build 8 is unknown; 9 is safe either way. Find what shipped 0.0.3, so the numbers stop drifting.
- [ ] `just deploy` bumps the build number before `_ship-android`, so the phone bundle's folder and file name carry the next number while the bundle inside carries the one that shipped. Left alone here; the Wear OS bundle is built before the bump.
- [ ] Xcode Cloud (`ios/ci_scripts/ci_post_clone.sh`) was not run with the watch target. Its prebuild adds the target; its signing for `com.freiolabs.knowme.watchkitapp` is unproven.

## Verify on a real device / account
- [ ] Set a monthly spend cap / prepaid limit on the DeepInfra account; the one-letter-a-day limit is app-side only and a script can call the proxy directly (2026-11-04).
- [ ] First real `just deploy-ios`: signed archive and upload were not run by the agent (they create certs/profiles in the Freio Labs account); the unsigned Release archive passes (2026-11-04).
- [x] knowmejournal.com apex points at Vercel; /privacy and /terms return 200 (2026-11-06).
- [x] support@knowmejournal.com forwards to morahan.mike@gmail.com (Namecheap Redirect Email); send a test mail to confirm delivery (2026-11-07).
- [x] Play Console setup is 14 of 14; answers in `marketing/android/v0.0.1/listing/2026.11.06-StoreMetadata.md` (2026-11-06).
- [x] Play: production release (build 3) and listing sent for review together with open testing (2026-11-06).
- [x] App Store: App Privacy published (Device ID, App Functionality, not linked, no tracking) build 3 uploaded with the new Apple Distribution certificate, attached to 0.0.1 and submitted for App Review (2026-11-07).
- [x] App Store: replied to the Guideline 2.1 Information Needed message (walkthrough https://youtu.be/NPIfyLfMYqE plus answers; text in `marketing/ios/v0.0.1/review/2026.11.08-AppReviewReply.md`) and resubmitted 0.0.1 with build 6 (f2dae43, adds the Get support Text links); Waiting for Review (2026-11-09).
- [x] App Store: 0.0.2 (build 7, same app code as 0.0.1 build 6) submitted with "What's New" and a new iPhone Duo screenshot set; Waiting for Review (2026-11-10).
- [ ] App Store: Duo screenshot 06-reflect stalled at UPLOAD_COMPLETE on four uploads (also re-encoded), so 0.0.2 went out with Duo 01–05. The PNG matches 01–05 in format (2007×2853, 8-bit RGB, no alpha), so the stall was on Apple's side. ASC refuses a new version while 0.0.2 is Waiting for Review (409 "cannot create a new version of the App in the current state", 2026-11-10). Once 0.0.2 clears review, create the next version; it inherits Duo 01–05, and this uploads only 06: `node scripts/asc-screenshots.mjs <version> APP_IPHONE_DUO marketing/ios/<version>/screenshots/iPhone-Duo` (2026-11-10).
- [ ] App Store: the walkthrough was recorded in the iOS Simulator; if Apple asks for a physical device, re-record the same steps on an iPhone (2026-11-09).
- [ ] iOS builds 4 and 5 were uploaded to App Store Connect on 2026-11-07 without app.json being bumped, so build 4 collided; app.json now holds 7. Find out what uploaded 4 and 5 (2026-11-09).
- [ ] `just deploy-ios` now signs by hand with both App Store profiles and uploads with `altool` (2026-12-03), but the recipe has not run end to end. The same archive, export, and `altool --validate-app` commands passed by hand that day. The recipe run stopped at signing: the signing keychain was locked and `~/.knowme/ios-distribution/keychain.pass` does not open `freio-signing.keychain-db`. Put the right password in that file, or unlock the keychain, then run `just _ipa-ios` (it uploads nothing).
- [ ] Play: upload native debug symbols for build 3 (Play warns; the uploaded bundle had them stripped to fit the browser's 50 MB limit) (2026-11-06).
- [x] Play warnings "Unregistered package name" (key `B3:CA:…:BF:D1`) and privacy policy "DNS name not found" were for G-Force Monitor, not KnowMe. The key is registered and verified for com.freiolabs.gforcemonitor, its privacy URL `https://1023.digital/legal/gforcemonitor/privacy/` returns 200, and it was published 2026-11-10. KnowMe is registered with 3 verified keys and Policy status shows no issues (2026-11-10).
- [ ] Re-shoot the Android store screenshots on the emulator from a Release build; they use cropped iPhone captures because the Device panel needs ffmpeg with libx264 for Android (2026-11-06).
- [ ] Android upload is manual in Play Console; automate with a Play service account once the app exists there (2026-11-04).
- [ ] Play versions 2 and 3 were uploaded as "-slim" copies without debug symbols (version 2 also without its R8 map). Attach `dist/android/<v>/play-attachments/` (mapping + native-debug-symbols zip) in App bundle explorer → that version → Downloads, or replace them with build 4 (2026-11-06).
- [x] Build 4 uploaded whole (mapping + symbols) to an internal-testing draft; Play lists mapping.txt and native-debug-symbols.zip for it (2026-11-06).
- [x] Production and open testing both resubmitted with build 4 (R8 map + native symbols); review restarted with build 4 only (2026-11-06).
- [ ] Open testing track is paused; resume it only if you want public testers (2026-11-06).
- [ ] Internal testing has build 4 live ("Msfm" list). Install it from https://play.google.com/apps/internaltest/4699837133086644398 and walk launch → Log → I'm in it → Patterns → Reflect → Me to confirm R8 and resource shrinking broke nothing (2026-11-06).
- [ ] Verify habit-specific Yes/No logging and custom question create/edit/relaunch on iOS and Android, including keyboard, large text, and both themes (2026-11-04); automated tests pass, this feature has not had a device walk.
- [ ] Deploy the neutral-count app/proxy contract together and verify a live reflection uses "times it passed" / "times you did"; deployment and live verification remain pending (2026-11-04).
- [ ] Visually check the softened layered BreathCircle through full cycles on iOS and Android in dark/light mode, with Reduce Motion and large text; agent device access was disabled during this polish pass (2026-11-03).
- [x] Proxy live on DeepInfra Llama 3.3 70B; a live letter returns 200 (2026-11-03).
- [ ] Check the largest Dynamic Type sizes on device (text scales by default; simulator pass was at default size).
- [ ] Android nav bar color in both schemes (status bar is themed via `expo-status-bar`; nav bar needs a device check).
- [ ] Splash background is a single dark `#0F1115` in `app.json` (Expo takes one color); check it reads fine in light mode.

## Device verification (2026-11-03, iPhone 17 Pro sim + Pixel 7 API 34 emu)
- [x] Full DEMO.md walk on iOS and Android with demo data: Setup → Today → Log → Save → I'm in it (breath, countdown, re-check save) → Me demo load → Patterns insights → crisis card (moment not saved) → Reflect offline error. Light theme rendered correctly on both.
- [x] Fixed on the way: unused `react-native-reanimated` broke CocoaPods; added `expo-dev-client`; moved splash to the `expo-splash-screen` plugin (Expo Doctor); Log Save stayed disabled after the first save (tabs stay mounted) — now reloads on focus; one inconsistent dedupe expectation in `habits.test.ts`.
- [ ] Android Device-panel streaming is unavailable in this environment (host `ffmpeg` PATH); the emulator was driven over adb instead. No app issue.

## Android emulator walk (2026-11-04, Pixel 7 AVD, Android 16 / API 36)
- [x] Onboarding (Next/Back/Skip, slide 4 scrolls) → Setup incl. "Something else" custom habit → Me (habits, reasons, demo load/clear, 988 opens dialer, Tell someone opens share sheet, "How KnowMe works" replay) → I'm in it (picker, reasons, breath, re-check save) → Log (long custom feeling + quick tag, Used hides helpers, note, save; real Gboard keeps field and Save visible) → Patterns → Reflect (live letter names peakHours) → crisis note and crisis reason (card first, nothing saved, Text 988 opens Messages, hardware Back closes the card).
- [x] Fixed on the way: leaving Setup by hardware Back kept re-opening it on every launch; "1 days"; auto tag cut mid-word ("a deadline at work t").
- [ ] Single-select chips (Log "Which one?", I'm in it picker) still announce as checkboxes on TalkBack (see the Chip item below).

## iOS sim walk (2026-11-03, iPhone 18 Pro sim, iOS 27.2)
- [x] Setup (incl. per-habit reasons) → Today → I'm in it (picker, per-habit reason, helpers, re-check save) → Log (custom tag, save) → Patterns (empty-ish and demo) → Reflect (live letter) → crisis note (card first, nothing saved) → Me (habits, demo load/clear) → onboarding (fresh install).
- [x] Support links and the crisis card's call/text buttons show the number in an alert where there is no Phone app (verified on the iOS sim).
- [x] Patterns "What helps" lists how many rode-out moments each helper showed up on, not an always-100% rate.
- [x] Reflect summary carries `peakHours` ("8pm to 11pm"), the same window Patterns names, derived from byHour (SAFETY §4: hours). The proxy field guide mentions it; redeploy the proxy to pick that up (the field reaches Llama either way). The window still differs from Patterns' (7 vs 90 days) by design.
- [x] Log's "Other" input shows one counter; the 140 limit appears only once text runs long.
- [x] Intensity insight uses whole numbers.
- [x] Hour insight waits for 5 moments and says "Most" only when the window holds over half.

## Review leftovers (strict pass, 2026-11-03)
- [x] Screen-level crisis tests added with React Native Testing Library (`LogMomentScreen.test.tsx`, `CrisisScreen.test.tsx`): card renders with 988/911/Back, a crisis note persists nothing, an ordinary note saves. Device-verified on both platforms too.
- [ ] Proxy handler integration tests (mocked Llama fetch: 8KB rejection, 429, upstream error) are not automated. Crisis, prompt, and rate-limit units are tested; the handler order (crisis before rate limit before fetch) is inspected, not executed.
- [ ] With Reduce Motion on, the breath circle is still and shows no in/out word. Decide on device whether a static word would help or just add noise.
- [ ] `Chip` and other toggles announce as checkboxes; check VoiceOver/TalkBack reading order on device.

## Bug-hunt leftovers (2026-11-04)
- [ ] Device walk of the 2026-11-04 fixes (Me remove confirm, Reflect button under a saved letter, crisis card Back with no history, Setup preset-name dedupe); the iOS sim was held by another session during the bug hunt.
- [ ] `router.replace('/(tabs)')` from Setup / Onboarding replay / Log save may stack a second tabs copy; check Android Back on device.
- [ ] Clearing demo data leaves the Cannabis/Gambling habits and demo reasons it added on an empty install.
- [ ] I'm in it saves every moment as `context: 'home'`, which skews Patterns places.
- [ ] Crisis card can stack on repeated matches (`SafetyProvider`).
- [ ] Me rename rejects empty or duplicate names silently; the custom habit chip reads "Sugar times" to screen readers; chart Y labels may clip at the largest font sizes.

## If this ships beyond the demo
- [ ] Crisis eval (`proxy/eval/crisisEval.ts`) is ~70 English phrases written by us, not a clinical validation. Grow it with real-world phrasing (and other languages) and have someone with crisis-line experience review the screen prompt.
- [ ] Clef (Cloudflare decision model on DeepInfra) scored 91–96% recall vs the Llama screen's 96% and missed "standing at the edge of the balcony"; revisit if latency or cost matters.
- [ ] Rate limit is per warm Vercel instance only. Use shared storage (e.g. Upstash) for a real limit.
- [ ] "How much can I safely use?" is handled by the system prompt only. Add a proxy-side dosing-phrase check if it ever matters.
- [ ] Light-theme polish pass; dark is the designed default.
- [ ] iOS uploads warn "Upload Symbols Failed" for React, ReactNativeDependencies and hermesvm: RN 0.88 ships them prebuilt without dSYMs, so crashes inside them don't symbolicate (our code still does). `RCT_SYMBOLICATE_PREBUILT_FRAMEWORKS=1` at pod install covers React only; the other two need their dSYMs fetched into the archive or RN built from source.

## Done (kept for the record)
- [x] Scaffold, theme, data layer with repository unit tests.
- [x] Setup, Log, Today, I'm in it, Patterns, Reflect, Me, Safety, demo data.
- [x] Crisis parity test between app and proxy term lists.
- [x] Demo data isolated with `is_demo`.
