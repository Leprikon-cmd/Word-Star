# WS-013 — Release dictionary report

Base: `cefc7ea290932b481ca25de738e230507a6860ff`

Branch: `task/ws-013-release-dictionary`

## Change

- Added `scripts/prepare_release_dictionary.py`, pinned to the verified input resource SHA-256 `15d1d1abcec5e5f807617e5ba1b97bb69c0ccf0528d16346bbfc61f7ddf1725a`. It removes rows whose author token is `нет`, validates the three signed sources and nonempty definitions, checks input/output counts, and refuses to write outside a Git-ignored output path.
- Prepared the local ignored `Word Star/dictionary.json`: 130,207 input rows → 111,312 release rows; 18,895 legacy rows removed. Release resource and built app bundle SHA-256: `e4e42698ed56f3a2c601fa487d26c07c8aa6958774d02878f400bf72dd545dc5`.
- Removed the legacy author toggle and filter exception; supported sources are Ожегов, Евгеньева, and Даль. Saved `enabledAuthors=["нет"]` migrates to all three; mixed legacy selections retain their supported authors. New-install defaults select all three.
- Kept dictionary articles intact, including the 403 ordinary-hyphen entries. A shared game eligibility predicate excludes words containing ordinary, nonbreaking, soft, and typographic dash characters from seed selection, candidate answers, mission pools, and reachability calculations. No dash-key articles were deleted or merged.
- Updated only the stale GitHub dictionary fact on «О проекте». Saved party snapshots and archived games retain their original words and scores. No dictionary corpus, quotations, or generated dictionary resource is tracked in Git.

## Mission 33 and existing saves

- The new board answer is `морозилка`, with clue «Отделение холодильника, где лёд не тает.» Mission ID 33 and the existing goals remain unchanged: 9 words and 125 stars.
- The filtered board has 363 eligible words and 7,785 available base stars. The answer and both configured targets are reachable.
- An in-progress pre-release mission 33 whose saved valid-word set contains `заморозка` resumes on its old board, keeps the old clue, and can continue using the old answer. The active snapshot test checks board, found words, score 147, active game ID and reached goal. The archive test checks board matching and the revealed/solved answer. Completed mission state, history, and prior points are preserved; no old record is recalculated.
- The ordinary-hyphen corpus audit found 403 retained dictionary entries; the tests verify `баба-яга` remains a dictionary article but is not playable, while independently defined `бабаяга` remains playable. Nonbreaking-hyphen `баба‑яга` is also excluded from new game pools.

## Verification

- `python3 -m unittest discover -s scripts -p 'test_prepare_release_dictionary.py' -v`: 4 passed.
- Release dictionary audit: 111,312 records, zero `нет` author records, zero empty definitions, exactly the three supported sources; SHA-256 matches the prepared resource and built app bundle.
- `xcodebuild build -project 'Word Star.xcodeproj' -scheme 'WS-013-Local-Tests' -configuration Release -destination 'generic/platform=iOS' -derivedDataPath /tmp/atlas-ws-release-derived CODE_SIGNING_ALLOWED=NO`: succeeded.
- Full unit target: 85 tests passed, 0 failures. Includes settings migration, saved party/history preservation, active and archived legacy mission 33, dash eligibility, all 35 missions on the filtered release dictionary, and free-play threshold cases. `простак` reaches 292 stars against 200; `обскурант` reaches 575 against 350.
- Clean-install UI campaign scenario on a dedicated iPhone 17 Pro / iOS 26.5 simulator: 1 test passed, 0 failures. It completed missions 1–35 including the new mission 33 board, then relaunched and resumed free play.
- `git diff --check`: passed.

## Limits

- The full UI test target and an in-place upgrade UI scenario were not verified; the clean-install end-to-end campaign path was verified. No physical-device install, push, merge, or publication was performed.
- Release corpus generation is local and reproducible from the pinned input, but the generated dictionary is ignored and intentionally absent from Git. The app build was unsigned and not installed.
