# WS-016 B · Release-пакет

Задача: `WS-016 B` · ветка: `task/ws-016-release-package` · база: `4b5240521723a3c72617f4b68dda1a231d792157`.

## Изменения

- У приложения в Debug и Release задан `CURRENT_PROJECT_VERSION = 19`; `MARKETING_VERSION = 1.5` и `CorlasnbIe.Word-Star` сохранены.
- `scripts/verify_release_app.py` проверяет фактические `CFBundleShortVersionString`, `CFBundleVersion`, `CFBundleIdentifier`, имя `CFBundleExecutable`, наличие исполняемого файла внутри `.app` и SHA-256 `dictionary.json`. По умолчанию ожидается `e4e42698ed56f3a2c601fa487d26c07c8aa6958774d02878f400bf72dd545dc5`.
- `scripts/test_verify_release_app.py` проверяет положительный сценарий, отсутствие словаря, подмену содержимого и отказ для частичной `.app` без исполняемого файла на маленьких тестовых файлах.

Словарь в репозитории игнорируется Git и в задачу не коммитится.

## Воспроизводимая проверка

Из корня репозитория выполните:

```sh
xcodebuild \
  -project 'Word Star.xcodeproj' \
  -scheme 'Word Star' \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /tmp/ws016-b-release-derived-unsandboxed \
  CODE_SIGNING_ALLOWED=NO build

python3 scripts/verify_release_app.py \
  '/tmp/ws016-b-release-derived-unsandboxed/Build/Products/Release-iphoneos/Word Star.app'
```

Проверка проходит только при наличии исполняемого файла по имени из `CFBundleExecutable`, точном совпадении версии `1.5 (19)`, bundle ID и байтов словаря. Отсутствующий исполняемый файл или словарь и любое изменение словаря приводят к ненулевому коду возврата.

## Результат на базовой среде

- SHA игнорируемого `Word Star/dictionary.json` перед сборкой: `e4e42698ed56f3a2c601fa487d26c07c8aa6958774d02878f400bf72dd545dc5`.
- Тесты `python3 -m unittest scripts.test_verify_release_app -v`: 4 пройдены, включая отсутствие и подмену словаря и отказ для частичной `.app` без исполняемого файла.
- Тесты `python3 -m unittest scripts.test_prepare_release_dictionary -v`: 4 пройдены.
- Unsigned Release-сборка командой выше завершилась `BUILD SUCCEEDED` при несандбоксированном запуске. Исполняемый файл — Mach-O arm64, он присутствует и имеет право на запуск.
- Валидатор проверил полный `.app`: `version=1.5 (19)`, `bundle_id=CorlasnbIe.Word-Star`, `executable=Word Star`, `dictionary_sha256=e4e42698ed56f3a2c601fa487d26c07c8aa6958774d02878f400bf72dd545dc5`.
- Два ранних запуска в sandbox завершились ошибкой SwiftUI macro-плагина `SwiftUIMacros.StateMacro ... produced malformed response` и оставляли частичный `.app`. Валидатор отклоняет этот пакет из-за отсутствующего исполняемого файла; отказ покрыт отдельным тестом.
- Логи: `/tmp/ws016-b-release-build-unsandboxed.log` (успешная сборка), `/tmp/ws016-b-release-build.log` и `/tmp/ws016-b-release-build-noexplicit.log` (неуспешные sandbox-запуски).

Полный unsigned Release `.app` и его содержимое подтверждены. Обновление с подлинной 1.5 (18), запуск на устройстве, подписание и публикация не проверялись и не входят в B.
