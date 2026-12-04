# Spikes for WATCH_PLAN.md PR0

Throwaway code. It lives only on the `spike/watch-pr0` branch and never merges.

- `targets/watch/` and `modules/watch-link/` at the repo root: an empty Apple Watch target and a WatchConnectivity logger. Used for Spike A (prebuild, archive, validate) and Spike B (link on paired simulators).
- `spikes/wear-link/`: a Wear OS app and a phone app with the package `com.freiolabs.knowme`. Each writes one DataItem and logs what it receives. Build with `./gradlew :wear:assembleDebug :phone:assembleDebug`. Read results with `adb logcat -s KMSPIKE`.

Results are in `DECISIONS.md` on `feat/standalone-watch-apps`, dated 2026-12-03.
