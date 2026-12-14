# WS-017 · Single save for accepted gesture words

Branch: `task/ws-017-single-save`

Base: `b9a8b168fb01cabcf24ba1b7a7bff28fe4d52cfc`

Dictionary SHA-256: `e4e42698ed56f3a2c601fa487d26c07c8aa6958774d02878f400bf72dd545dc5`

## Change

`GameBoardView` now passes an optional `AtlasGestureTrace` to `tryAddWord`. The view model adds a matching trace only inside the accepted, new-word branch and includes it in that branch's existing `saveProgress()`. Text entry keeps the default `nil` argument. Invalid words, duplicates and a trace whose word does not match the accepted word add no trace. The second post-acceptance save was removed.

The final word still updates scoring, full-set state and victory flags before saving. `checkLevelCompletion` does not save independently; the accepted-word path calls `saveProgress()` once. In `GameProgressManager`, an ordinary active save serializes/stores one full game snapshot. A winning active save serializes/stores the archive and active snapshot. Therefore the source-level path count is two full-snapshot save passes to one for a normal accepted gesture, and four stored full snapshots to two on an ordinary winning move. These are counts from the code path, not timed performance measurements. Archived games update the selected archive ID; a different current game ID is preserved.

## Verification

- `git diff --check` passed.
- Dictionary hash matches the contract; no dictionary file changed.
- Escalated `xcodebuild test` on iPhone 16 Pro / iOS 18.6 ran five selected Swift Testing cases in one suite; all five passed. Coverage: accepted word and full saved fields, no-gesture input, invalid and duplicate input, winning last word with gesture, archived ID isolation, unreadable archive protection, and reset cancellation preserving saved trace. Result: `/tmp/atlas-ws017-derived/WS017-verified-tests.xcresult`.
- An earlier test-filter attempt ran zero tests and was discarded; the corrected Swift Testing identifiers above were confirmed by the five-test run.

## Limits

No before/after timing on a synthetic large archive was run, and no physical iPhone profiling or manual drag-cancellation UI run was performed. The reduction evidence is the removed call and the resulting save-path counts above; it is not an iPhone measurement. The long UI suite was not run.
