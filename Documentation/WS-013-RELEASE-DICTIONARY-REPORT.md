# WS-013 — Release dictionary report

Base: `cefc7ea290932b481ca25de738e230507a6860ff`

Branch: `task/ws-013-release-dictionary`

## Change

- Added `scripts/prepare_release_dictionary.py`, pinned to the verified input resource SHA-256 `15d1d1abcec5e5f807617e5ba1b97bb69c0ccf0528d16346bbfc61f7ddf1725a`. It removes rows whose author token is `нет`, validates the three signed sources and nonempty definitions, checks the expected input/output counts, and refuses to write outside a Git-ignored output path.
- Prepared the local ignored `Word Star/dictionary.json`: 130,207 input rows → 111,312 release rows; 18,895 legacy rows removed. Release resource SHA-256: `e4e42698ed56f3a2c601fa487d26c07c8aa6958774d02878f400bf72dd545dc5`.
- Removed the legacy author toggle and filter exception; supported sources are Ожегов, Евгеньева, and Даль. Saved `enabledAuthors=["нет"]` migrates to all three; mixed legacy selections retain their supported authors. New-install defaults select all three.
- Updated only the stale GitHub dictionary fact on «О проекте». Saved party snapshots and archived games retain their original words and scores.
- No dictionary corpus, quotations, or generated dictionary resource is tracked in Git.

## Verification

- `python3 -m unittest discover -s scripts -p 'test_prepare_release_dictionary.py' -v`: 4 passed.
- Five focused Swift tests passed on a separate iPhone 17 Pro / iOS 26.5 simulator clone: clean and legacy settings migration, saved party/history preservation, campaign answer/goal audit, and free-play thresholds.
- Targeted settings UI test passed on that isolated simulator: the three supported sources are present and the legacy toggle is absent.
- `xcodebuild ... -configuration Release -destination 'generic/platform=iOS' ... build`: succeeded. The resulting app bundle dictionary matches the prepared resource SHA-256 and has 111,312 records, zero `нет` author rows, zero empty definitions, and exactly the three supported sources.
- `git diff --check`: passed.

## Release blocker found

The filtered dictionary makes 34 of 35 campaign missions playable and their configured answer, word, and star goals remain reachable. Mission 33 is the single exception: its answer `заморозка` occurs only in a row authored `нет`, so the new release resource correctly omits it. The existing end-to-end campaign progression test also stops at mission 33 for this reason. No mission target or star goal was changed.

For owner decision: either approve a sourced replacement answer and riddle/board for mission 33 (gameplay change), authorize a permitted signed definition source for `заморозка` (dictionary-content change), or hold the release until one of those is resolved. The removed list was not restored.

Free-flight cases from the filtered dictionary remain viable: `простак` provides 292 available stars for the 7-letter 200-star target; `обскурант` provides 575 for the 9-letter 350-star target.

The first full unit-target run reported 79 passed and 4 failed before fixes to two test fixtures and the audit expectation. The remaining observed campaign-progression failure is mission 33 above; the full target was not rerun after those focused fixes. No physical device installation, push, merge, or publication was performed.
