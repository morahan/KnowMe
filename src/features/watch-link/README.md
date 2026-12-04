# watch-link

The phone's side of the watch link (`WATCH_PLAN.md`). No screen.

- `logic.ts`: `planSync` takes what a linked watch published and the phone's rows, and returns the rows to add and the `PhoneDoc` to publish. Pure.
- `hooks.ts`: `useWatchLink` runs a pass on launch, when the watch publishes, on app state changes, and after any database write. `app/_layout.tsx` mounts it.
- `native.ts`: the one door to `modules/watch-link`. Null when the module is not built in.

Rules: nothing is published until the watch says the person tapped Link. A `PhoneDoc` never holds a note. Saving the same watch document twice changes nothing.

Uses `db/repos/watchLink`, `db/repos/settings`, `lib/watch/contract`, `lib/habits`, `lib/tags`.
