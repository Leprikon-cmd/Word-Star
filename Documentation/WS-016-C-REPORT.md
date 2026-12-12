# WS-016 C · Защита архива побед

- Ветка: `task/ws-016-archive-recovery`
- База: `3fbd3439e691d0e717e1b469cdacfae4eb9555e6`
- Результат: итоговый коммит этой ветки; SHA указан Атласу в отчёте задачи.

## Изменения

- `Word Star/Managers/GameProgressManager.swift`: отдельное чтение записей архива, состояния отсутствующего, пустого, читаемого, частично и полностью нечитаемого архива; резервирование исходных байтов с проверкой до замены; запрет обновления при невозможности подтвердить резерв.
- `Word StarTests/Word_StarTests.swift`: сценарии повреждённой второй победы с исправной активной копией, миграции, повторного запуска и новой победы; полностью нечитаемый архив, обычный архив с дублирующимся ID, отсутствие и пустой архив.

## Проверки

- `xcodebuild build-for-testing` для iOS Simulator: успешно.
- Два целевых теста `damagedWonArchiveKeepsReadableWinsAcrossMigrationAndNewVictory` и `unreadableWonArchiveIsProtectedAndOrdinaryDuplicatesAreDeduplicated`: оба пройдены на iPhone 17 Pro, iOS 26.5 Simulator.
- `git diff --check`: без замечаний.
- Полный unit-test target запускался: целевой код архива прошёл; отдельно упал существующий `thirtyFiveMissionBankIsFixedPlayableAndAllowsReusingLetters` на проверке миссии `.arch` в строке 1794 тестового файла.

## Не проверено

- Обычный пользовательский запуск через интерфейс приложения и резервирование при искусственно недоступной записи UserDefaults. Симуляторные проверки вызывали штатный API `GameProgressManager`; установку на iPhone, публикацию и выкладку не выполнял.
