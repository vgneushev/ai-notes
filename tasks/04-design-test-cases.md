# Задача: 04 — Проектирование тест-кейсов (QA Designer)

## Вход
- `ai/work/<task-id>/02-model.yaml` (обязателен).
- `ai/work/<task-id>/03-api-cases.yaml` (опц., для переиспользования/сверки).
- `ai/work/<task-id>/03-ui-cases.yaml` (опц., для переиспользования/сверки).
- `ai/work/<task-id>/01-questions.yaml` (опц., источник `OPEN_QUESTION-N`).
- OpenAPI/Swagger из `ai/work/<task-id>/input/*.yaml|*.yml|*.json` (опц.).
- `ai/schemas/test-plan.schema.yaml` (эталон структуры).
- `task_id`.

## Правила
- Читать только перечисленные входы и `ai/schemas/test-plan.schema.yaml`. Не искать данные вне `ai/work/<task-id>/`.
- Стоп: если `02-model.yaml` отсутствует или его `status != READY` — не генерировать кейсы, не создавать/не обновлять `04-test-plan.yaml`, сообщить причину.
- Не выдумывать требования, поля, роли, статусы, переходы, коды ошибок, сообщения. Источник истины: `02-model.yaml`; API-контракт — только из OpenAPI во `input/`, если он есть.
- Каждый кейс обязан содержать `model_ref` и `source`. `model_ref`: `field:<entity.name>` | `transition:<entity.action>` | `scenario:<id>`.
- Неизвестное ожидание: `TBD (OPEN_QUESTION-N)` со ссылкой на id из `open_questions`. Не угадывать.
- Покрыть категории API: `functional`, `integration`, `validation` (позитив/негатив/границы), `role` (allow/deny по ролям).
- Покрыть категории UI: `functional`, `integration`, `validation` (позитив/негатив/границы), `role` (видимость/доступность/запрет действий).
- Границы для полей из `fields` (где применимо): `min-1`, `min`, `max`, `max+1`, пусто `""`, `null`, пробелы `"   "`, невалидный тип/формат.
- Ролевая модель: матрица allow/deny по ролям и переходам (`roles`, `transitions.allowed_roles/denied_status`).
- `e2e` — только для сквозных P0/P1 потоков, где ценность выше стоимости; иначе не создавать. E2E-кейс: `type: e2e`, `id: E2E-TC-*`, `model_ref` на `scenario:<id>`.
- Язык — русский; ключи YAML/идентификаторы — латиницей `snake_case`.

## Шаги
1. Прочитать `02-model.yaml`, `01-questions.yaml` (если есть), `03-api-cases.yaml`/`03-ui-cases.yaml` (если есть), OpenAPI из `input/` (если есть). Зафиксировать `task_id`, `status`, `open_questions`.
2. Проверить стоп-условие: `02-model.yaml` отсутствует или `status != READY` — остановиться без генерации.
3. Построить `api_cases` по категориям: functional/integration/validation/role. Для validation покрыть позитив, негатив и граничные значения из `fields`. Для role покрыть allow/deny по ролям и переходам. Для API указать `method`, `endpoint`, `role`, `request` (headers/params/body), `expected_status`, `expected_body`.
4. Построить `ui_cases` по категориям: functional/integration/validation/role (+ `e2e` при необходимости). Для role проверить видимость/доступность/запрет действий. Для UI/E2E указать `screen`/`flow`, `role`, `setup_via_api`, `setup_note`.
5. Проверить трассируемость: у каждого кейса есть `model_ref` и `source`; нет домыслов; неизвестные ожидания = `TBD (OPEN_QUESTION-N)`; дубликаты объединены.
6. Записать `ai/work/<task-id>/04-test-plan.yaml` строго по `ai/schemas/test-plan.schema.yaml`.

## Выход
- `ai/work/<task-id>/04-test-plan.yaml`.
- Итог в ответе: `task_id`, `status`, кол-во `api_cases`/`ui_cases` (в т.ч. `e2e`), список `TBD (OPEN_QUESTION-N)`.
