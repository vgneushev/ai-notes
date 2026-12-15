# Задача: 03a — Проектирование API-проверок

## Вход
- `ai/work/<task-id>/02-model.yaml` (обязателен, читать полностью).
- `ai/work/<task-id>/input/*.yaml|*.yml|*.json` (OpenAPI/Swagger) — опционально, если указан/присутствует.
- `task_id`.

Если `02-model.yaml` отсутствует или его `status: NEEDS_CLARIFICATION` — остановиться (не генерировать кейсы).

## Правила
- Читать только `02-model.yaml` и (при наличии) OpenAPI. Не читать `00-bundle.md` и не придумывать новые правила.
- Не выдумывать поля, роли, лимиты, коды ошибок. Брать только из модели/OpenAPI.
- Для каждого неоднозначного/отсутствующего ожидания указывать `TBD (OPEN_QUESTION-N)` и ссылку на `open_questions.id` из модели. Не угадывать.
- Каждый кейс привязывать к источнику из модели (`source` элемента модели) и к `model_ref` (id поля/перехода/сценария).
- Не менять код проекта. Писать результат только в `ai/work/<task-id>/03-api-cases.yaml`.

## Шаги
1. Прочитать `02-model.yaml`. Убедиться, что `status: READY`. Перечислить сущности, поля, переходы, роли, сценарии слоя API/API+UI.
2. Для каждого поля построить классы эквивалентности и граничные значения (где применимо): `min-1`, `min`, `max`, `max+1`, пустое (`""`), `null`, пробелы (`"   "`), невалидный тип, невалидный формат, дубликат/уже существует (если уникальность следует из модели).
3. Для переходов статусов построить позитивные и негативные проверки: допустимый переход, запрещённый переход, неверный исходный статус.
4. Построить матрицу ролей: для каждого защищённого действия — роль с доступом (ожидаемый успех) и роль/anonymous без доступа (ожидаемый отказ, `denied_status` из модели или `TBD (OPEN_QUESTION-N)`).
5. Для ошибок зафиксировать ожидаемый HTTP-статус и (если есть в модели/OpenAPI) код/признак ошибки; иначе `TBD (OPEN_QUESTION-N)`.
6. Сгруппировать кейсы по эндпоинту/операции/сущности. Присвоить id `API-001`...

## Выход
- `ai/work/<task-id>/03-api-cases.yaml`:

```yaml
task_id: "<task-id>"
source_model: "ai/work/<task-id>/02-model.yaml"
openapi_used: null # путь или null
cases:
  - id: "API-001"
    priority: "P0" # P0|P1|P2
    kind: "boundary" # boundary|equivalence|negative|authz|state_transition|contract
    model_ref: "field:user.email" # field:<entity.name> | transition:<entity.action> | scenario:<id>
    endpoint: "POST /users"
    role: "admin"
    precondition: "..."
    input:
      field: "email"
      value: "" # пример значения
    expected:
      http_status: 400
      error_code: "TBD (OPEN_QUESTION-1)" # значение или TBD (OPEN_QUESTION-N)
      body_checks: ["поле email обязательно"]
    source: "00-bundle.md#api-users"
```

- Покрыть все поля с ограничениями и все transitions из модели. Не создавать кейсы без `model_ref`.
