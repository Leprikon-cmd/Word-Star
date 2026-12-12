# WS-017 · Фактические цели на экране и в архиве

## Контракт

- Целевая ветка: `task/ws-017-goal-display`
- База: `8e3f062625e37e963e2a831245ee63adc277a553`
- SHA-256 `Word Star/dictionary.json`: `e4e42698ed56f3a2c601fa487d26c07c8aa6958774d02878f400bf72dd545dc5`
- Рабочий checkout: `/tmp/atlas-ws017-goals`; основной checkout не менялся.

## Изменения

- Один режимно-зависимый расчёт подписи цели используется текущим экраном, VoiceOver и архивным снимком.
- Зачтённая миссия подписывается «Миссия пройдена». Незачтённые кампании показывают её загадку, минимум слов и звёзды; сохранено восстановление ответа старой миссии №33.
- В свободных партиях на 7/9 букв показаны требуемые слова отдельно от общего размера набора, вместе с прогрессом очков. Победа не называется полным сбором. Для недостижимой старой цели не выводится «из 0».
- Формулы победы, очки, бонусы, достижения и архивное доигрывание не менялись.
- Добавлены unit-сценарии для всех 35 миссий, контрольных №1/4/6/16/33, обоих порядков целей на 7/9 буквах, недостижимого старого сохранения и короткой свободной партии. Обновлены ожидания UI-тестов для VoiceOver.

## Проверки

- `git diff --check` — пройдено.
- `swiftc -frontend -parse` для пяти изменённых Swift-файлов — пройдено.
- `xcodebuild build-for-testing` для iOS Simulator и iOS device — не завершено: `swift-plugin-server` вернул `SwiftUIMacros.StateMacro ... produced malformed response` на стандартных `@State` в разных, не изменявшихся файлах.
- CoreSimulator недоступен: сервис соединения отклоняет запросы, Simulator.app и установленный iOS runtime отсутствуют. Unit/UI tests и ручная проверка экрана не запускались.

## Состав diff

- `Word Star/Managers/GameProgressManager.swift`
- `Word Star/ViewModel/GameViewModel.swift`
- `Word Star/View/GameScreenView.swift`
- `Word StarTests/WS016ScorePresentationTests.swift`
- `Word StarUITests/AtlasRedesignUITests.swift`
- `Documentation/WS-017-GOAL-DISPLAY-REPORT.md`
