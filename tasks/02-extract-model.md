# Задача: 02 — Извлечение единой модели

## Вход
- Режим A (после требований): `ai/work/<task-id>/00-bundle.md`, `ai/work/<task-id>/01-questions.yaml`.
- Режим B (из кода, первичный): код/дифф в `ai/work/<task-id>/input/` (файлы или `diff.patch`); `01-questions.yaml` может отсутствовать.
- Режим B (уточнение после ответов): текущий `ai/work/<task-id>/02-model.yaml`, `ai/work/<task-id>/01-questions.yaml`, код из `input/`.
- Схема: `ai/schemas/model.schema.yaml`.
- `task_id`.

Если обязательный вход отсутствует — остановиться и указать, какой файл нужен.

## Правила
- Работать только с входными файлами. Не выдумывать бизнес-правила, поля, роли, лимиты, коды ошибок.
- Строго соблюдать структуру `ai/schemas/model.schema.yaml` (ключи, типы, enum-значения). Лишние ключи не добавлять.
- Каждый элемент (`roles`, `fields`, `transitions`, `scenarios`) обязан иметь `source`.
- Сценарии: `UC-*` — пользовательские (type: `user`), `EC-*` — граничные/ошибочные (type: `edge`). Приоритеты: `P0` критичный путь, `P1` важный, `P2` второстепенный.
- Неизвестное/спорное: не заполнять догадкой. Ставить `null`/`"unknown"`/`TBD` и фиксировать `OPEN_QUESTION-N` (в `open_questions` и в тексте поля/expected при необходимости).
- Режим A: перед извлечением проверить `01-questions.yaml`. Если есть `severity: blocker` с пустым `answer` (`null`/`""`/отсутствует) — выставить `status: NEEDS_CLARIFICATION`, заполнить `open_questions`, **не заполнять спорные поля догадками**, остановиться.
- Режим B (code-reader): `source_type: code_only`; фиксировать фактическое поведение кода; намерения не угадывать (спорное -> `OPEN_QUESTION`). Объективные тех. баги — в `01-code-bugs.md` (по правилам роли code-reader), не в `scenarios` как требования.
- Не менять код проекта. Писать результат только в указанные выходные файлы.

## Шаги
1. Прочитать входы и схему. Определить режим (A / B-первичный / B-уточнение) и `source_type`.
2. Проверить блокеры в `01-questions.yaml` (если файл есть). Зафиксировать `open_questions`.
3. Извлечь роли (`roles`) и сущности/поля (`fields`) с типами, required, min/max, правилами. Источник — якорь/путь:строка.
4. Извлечь переходы статусов (`transitions`): from/action/to/allowed_roles/denied_status.
5. Сформировать сценарии `scenarios`: покрыть основные потоки (UC) и границы/ошибки/отказы доступа (EC). Для каждого — роль, предусловие, ожидание, приоритет, слой.
6. Проверить согласованность: роли в scenarios/transitions существуют в `roles`; поля в правилах/ожиданиях есть в `fields` (или помечены OPEN_QUESTION).
7. Выставить `status`: `READY` если блокеров без ответа нет; иначе `NEEDS_CLARIFICATION`. Записать YAML.

## Выход
- `ai/work/<task-id>/02-model.yaml` — валидный по структуре `ai/schemas/model.schema.yaml`.

Минимальный каркас (пример):
```yaml
schema_version: 1
task_id: "<task-id>"
status: "READY" # или NEEDS_CLARIFICATION
source_type: "requirements" # requirements | code_only | mixed
open_questions: []
roles: []
fields: []
transitions: []
scenarios: []
```

- В режиме B-первичный дополнительно: `ai/work/<task-id>/01-code-bugs.md` (создаёт роль code-reader; если багов нет — файл с «не обнаружено»).
- Никаких других файлов.
