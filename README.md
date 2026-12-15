# Рабочий контур для QA-задач (ai/)

Папка содержит роли и артефакты поэтапного прогона задач (Qwen-подобные модели) по требованию и/или проверки кода. Все артефакты задачи хранить отдельно в `ai/work/<task-id>/`.

## Общие правила
- Рабочая папка задачи: `ai/work/<task-id>/` (создавать перед первым запуском; `<task-id>` — латиница/цифры/`-`/`_`, например `PROJ-123`).
- Каждый шаг — отдельный короткий запуск модели. На вход шагу передавать только файлы, перечисленные в поле `## Вход`. Результат писать только в файл(ы) из `## Выход`.
- Модель не должна лезть в проект и читать код. Доступ разрешён только к `ai/work/<task-id>/`.
- Если файл из `## Вход` отсутствует — шаг не запускается; зафиксировать причину в чате/логе запуска.
- Язык артефактов — русский. Ключи YAML и идентификаторы — латиницей в `snake_case`.

## Режим A: фича / требование (есть документ / описание / заметка из Jira)

Порядок шагов и передача файлов:

| Шаг | Роль (промпт) | Задача | Вход | Выход |
|---|---|---|---|---|
| A0 | `ai/agents/analyst.md` | `ai/tasks/00-normalize-inputs.md` | Исходные материалы (текст/файлы/Jira/OpenAPI), положенные в `ai/work/<task-id>/input/` | `ai/work/<task-id>/00-bundle.md` |
| A1 | `ai/agents/analyst.md` | `ai/tasks/01-audit-and-feedback.md` | `00-bundle.md` | `01-audit.md`, `01-questions.yaml` |
| — | Человек | Ответить на вопросы | `01-questions.yaml` | `01-questions.yaml` (заполнены поля `answer`) |
| A2 | `ai/agents/analyst.md` | `ai/tasks/02-extract-model.md` | `00-bundle.md`, `01-questions.yaml` | `02-model.yaml` |
| A3a | `ai/agents/analyst.md` | `ai/tasks/03a-design-api-checks.md` | `02-model.yaml` (+ OpenAPI из `input/`, если есть) | `03-api-cases.yaml` |
| A3b | `ai/agents/analyst.md` | `ai/tasks/03b-design-ui-checks.md` | `02-model.yaml` | `03-ui-cases.yaml` |
| A4 | `ai/agents/qa-designer.md` | `ai/tasks/04-design-test-cases.md` | `02-model.yaml` (обяз.), `03-api-cases.yaml` (опц.), `03-ui-cases.yaml` (опц.), `01-questions.yaml` (опц.), OpenAPI из `input/` (опц.), `ai/schemas/test-plan.schema.yaml` | `04-test-plan.yaml` |
| A5 | `ai/agents/qa-coder.md` | `ai/tasks/05-implement-autotests.md` | `04-test-plan.yaml` (обяз.), `02-model.yaml` (обяз.), существующие автотесты проекта (путь/каталог передаётся в запуске), конфиг тестового фреймворка проекта | файлы автотестов проекта + `05-autotest-report.md` |

Шаги A3a и A3b независимы друг от друга и запускаются только после успешного A2. Шаг A4 запускается после A2 (и после A3a/A3b, если они выполнялись — для сверки). Шаг A5 запускается после A4.

## Режим B: требование нет / свободная форма (есть только код или git diff)

Прогон в 2 шага: сначала фиксируем фактическое поведение кода, затем аудируем его как требование.

| Шаг | Роль (промпт) | Задача | Вход | Выход |
|---|---|---|---|---|
| B0 | `ai/agents/code-reader.md` | `ai/tasks/02-extract-model.md` (режим `code_only`) | Код/дифф в `ai/work/<task-id>/input/` (файлы или `diff.patch`) | `02-model.yaml`, `01-code-bugs.md` |
| B1 | `ai/agents/analyst.md` | `ai/tasks/01-audit-and-feedback.md` (режим `code_only`) | `02-model.yaml`, `01-code-bugs.md`, свободная заметка `input/note.md` (если есть) | `01-audit.md`, `01-questions.yaml` |
| — | Человек | Ответить на вопросы | `01-questions.yaml` | `01-questions.yaml` (заполнены `answer`) |
| B2 | `ai/agents/analyst.md` | `ai/tasks/02-extract-model.md` (уточнение) | `02-model.yaml`, `01-questions.yaml`, код из `input/` | `02-model.yaml` (обновлённый) |
| B3a/B3b | `ai/agents/analyst.md` | `ai/tasks/03a-*` / `03b-*` | `02-model.yaml` (+ OpenAPI при наличии) | `03-api-cases.yaml`, `03-ui-cases.yaml` |
| B4 | `ai/agents/qa-designer.md` | `ai/tasks/04-design-test-cases.md` | `02-model.yaml` (обяз.), `03-api-cases.yaml` (опц.), `03-ui-cases.yaml` (опц.), `01-questions.yaml` (опц.), OpenAPI из `input/` (опц.), `ai/schemas/test-plan.schema.yaml` | `04-test-plan.yaml` |
| B5 | `ai/agents/qa-coder.md` | `ai/tasks/05-implement-autotests.md` | `04-test-plan.yaml` (обяз.), `02-model.yaml` (обяз.), существующие автотесты проекта (путь/каталог передаётся в запуске), конфиг тестового фреймворка проекта | файлы автотестов проекта + `05-autotest-report.md` |

## Правила остановки (обязательно)
- После шагов A1 / B1 создать `ai/work/<task-id>/01-questions.yaml`.
- Если есть хотя бы один вопрос, где `severity: blocker` и поле `answer` пустое (`null`, `""` или отсутствует) — **дальнейшие шаги (A2/B2/A3/B3/A4/B4/A5/B5) не запускать**.
- Запуск продолжать только после того, как у `blocker` заполнен `answer` (любой осмысленный текст, в т. ч. «нет», «по умолчанию», «n/a», «запретить»).
- Вопросы `major`/`minor` без ответа не блокируют прогон, но в `02-model.yaml` спорные места отмечать `OPEN_QUESTION`/`TBD`.
- A4/B4 не запускать, если `02-model.yaml.status != READY` или есть blocker без ответа в `01-questions.yaml`.
- A5/B5 не запускать, если `04-test-plan.yaml` отсутствует или его `status: BLOCKED`.

## Как передавать файлы модели (шаблон промпта)
В каждом запуске передавать модели:
1. Текст роли: содержимое `ai/agents/<role>.md`.
2. Текст задачи: содержимое `ai/tasks/<task>.md`.
3. Содержимое файлов из `## Вход` (или явный путь к ним).
4. Строку: `task_id=<task-id>`. Все результаты писать только в указанную выходную папку внутри `ai/work/<task-id>/`.

## Примеры команд (PowerShell)

Перед первым запуском создать рабочую папку:

```powershell
$taskId = "PROJ-123"
New-Item -ItemType Directory -Force -Path "ai/work/$taskId/input" | Out-Null
```

Режим A (пример для A1, A4, A5):

```powershell
$taskId = "PROJ-123"

# A1: аудит требований
# В запуск модели передать:
# - ai/agents/analyst.md
# - ai/tasks/01-audit-and-feedback.md
# - ai/work/$taskId/00-bundle.md
# - строку: task_id=$taskId

# A4: проектирование тест-кейсов (QA Designer)
# В запуск модели передать:
# - ai/agents/qa-designer.md
# - ai/tasks/04-design-test-cases.md
# - ai/work/$taskId/02-model.yaml
# - ai/work/$taskId/03-api-cases.yaml        (если есть)
# - ai/work/$taskId/03-ui-cases.yaml         (если есть)
# - ai/work/$taskId/01-questions.yaml        (если есть)
# - OpenAPI из ai/work/$taskId/input/        (если есть)
# - ai/schemas/test-plan.schema.yaml
# - строку: task_id=$taskId

# A5: реализация автотестов (QA Coder)
# В запуск модели передать:
# - ai/agents/qa-coder.md
# - ai/tasks/05-implement-autotests.md
# - ai/work/$taskId/04-test-plan.yaml
# - ai/work/$taskId/02-model.yaml
# - путь/каталог существующих автотестов проекта (например tests/)
# - конфиг тестового фреймворка проекта
# - строку: task_id=$taskId
```

Режим B (пример для B4, B5):

```powershell
$taskId = "PROJ-123"

# B4: проектирование тест-кейсов (QA Designer)
# В запуск модели передать:
# - ai/agents/qa-designer.md
# - ai/tasks/04-design-test-cases.md
# - ai/work/$taskId/02-model.yaml
# - ai/work/$taskId/03-api-cases.yaml        (если есть)
# - ai/work/$taskId/03-ui-cases.yaml         (если есть)
# - ai/work/$taskId/01-questions.yaml        (если есть)
# - OpenAPI из ai/work/$taskId/input/        (если есть)
# - ai/schemas/test-plan.schema.yaml
# - строку: task_id=$taskId

# B5: реализация автотестов (QA Coder)
# В запуск модели передать:
# - ai/agents/qa-coder.md
# - ai/tasks/05-implement-autotests.md
# - ai/work/$taskId/04-test-plan.yaml
# - ai/work/$taskId/02-model.yaml
# - путь/каталог существующих автотестов проекта (например tests/)
# - конфиг тестового фреймворка проекта
# - строку: task_id=$taskId
```
