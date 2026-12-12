# WS-016 · D · Старая основа миссии 33

База: `6d28d935ff16be4e0c1881a885a58110ea07a63a`

Ветка: `task/ws-016-legacy-mission-33`

## Изменение

Единая функция выбирает основные слова по сохранённой доске и её сохранённым словам. У старой доски «заморозка» основное слово — «заморозка»; у нынешней доски остаются текущие основные слова миссии 33. Этот выбор используется для прогресса, подсчёта основных и бонусных слов, их звёзд и меток в игровом списке и архивном просмотре. Архивный декодер, загадка и условия победы не менялись.

Добавлен изолированный UI-сценарий: обычная кнопка «Продолжить», ввод «заморозка», проверка 1/1 и метки «Основное» в партии и архиве, затем сверка ID, доски, слов, очков и открытия миссии 34. Существующий `Word StarTests/Word_StarTests.swift` не менялся.

## Файлы

- `Word Star/Managers/GameProgressManager.swift`
- `Word Star/ViewModel/GameViewModel.swift`
- `Word Star/View/WordListOverlay.swift`
- `Word Star/View/GameScreenView.swift`
- `Word Star/View/AtlasDebugHarness.swift`
- `Word StarUITests/AtlasLegacyMission33UITests.swift`

## Проверки

- `swiftc -frontend -parse` для всех изменённых Swift-файлов — успешно.
- `git diff --check` — успешно.
- `xcodebuild build-for-testing` и обычная сборка iOS не завершились: CoreSimulator недоступен, а SwiftUI macro plugin отвечает `malformed response` на `StateMacro`. XCTest не запускался.

## Не подтверждено и риск

Не подтверждены на работающей тестовой установке жестовый ввод, экранное «Продолжить», метки архива и сохранность записи после окончания миссии. UI-тест добавлен, но требует среды с доступным CoreSimulator и корректным SwiftUI macro plugin. Не проверялись интеграция с A/B/C, реальное обновление, устройство и публикация.
