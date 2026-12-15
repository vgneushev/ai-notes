# AI QA Workflow (`ai/`)

Папка содержит роли (агентов), задачи и схемы для поэтапного прогона QA-работы с помощью LLM (Qwen-подобные модели): аудит требований, извлечение модели поведения, проектирование проверок/тест-кейсов, генерация автотестов и разбор падений.

Все рабочие артефакты задачи хранятся отдельно в `ai/work/<task-id>/` (или `ai/work/triage/<group-id>/` для триажа).

## Структура

```text
ai/
  agents/                 # Роли (системные промпты агентов)
  tasks/                  # Шаги/задачи для агентов
  schemas/                # Схемы артефактов (model, test-plan)
  work/                   # Рабочие артефакты по задачам (не шаблон)
  run-triage.sh           # Скрипт пакетного запуска триажа падений
  README.md
```

## Агенты

| Агент | Промпт | Назначение | Используется в задачах |
|---|---|---|---|
| Analyst | `ai/agents/analyst.md` | Аудит требований/фактов, выявление пробелов и противоречий, извлечение модели поведения, проектирование API/UI проверок. Не придумывает бизнес-правила. | `00-normalize-inputs`, `01-audit-and-feedback`, `02-extract-model` (режимы A/B), `03a-design-api-checks`, `03b-design-ui-checks` |
| Code Reader | `ai/agents/code-reader.md` | Извлекает фактическое поведение из кода/диффа (режим code-only) и отдельно фиксирует объективные баги. Не трактует код как эталон требований. | `02-extract-model` (режим B, первичный проход) |
| QA Designer | `ai/agents/qa-designer.md` | Проектирует тест-кейсы (API/UI/E2E) на основе `02-model.yaml` и артефактов проверок. Формирует `04-test-plan.yaml` по схеме. | `04-design-test-cases` |
| QA Coder | `ai/agents/qa-coder.md` | Реализует/обновляет автотесты в тестовом проекте по `04-test-plan.yaml`, запускает релевантные тесты и фиксирует отчёт. | `05-implement-autotests` |
| Failure Triager | `ai/agents/failure-triager.md` | Разбирает группу упавших автотестов (Allure/логи/снапшот окружения), определяет вероятную причину и следующий шаг. Только чтение артефактов. | `triage-single-group` |

## Общие правила

- Рабочая папка задачи: `ai/work/<task-id>/` (`<task-id>` — латиница/цифры/`-`/`_`, например `PROJ-123`).
- Каждый шаг — отдельный короткий запуск модели. На вход передавать только файлы из секции `## Вход` задачи.
- Модель пишет результат только в файл(ы) из `## Выход` внутри `ai/work/<task-id>/`.
- Агент не читает проект и не ходит в сеть, если задача этого явно не разрешает (исключение не предусмотрено текущими задачами; triager читает только переданные артефакты).
- Если обязательный вход отсутствует — шаг не запускается; причина фиксируется в логе запуска.
- Язык артефактов — русский. Ключи YAML/идентификаторы — латиницей в `snake_case`.
- Неизвестное не угадывать: использовать `OPEN_QUESTION-N` / `TBD (OPEN_QUESTION-N)` / `ASSUMPTION:` по правилам роли.

## Режим A: фича / требование (есть документ / описание / Jira)

| Шаг | Агент | Задача | Вход | Выход |
|---|---|---|---|---|
| A0 | Analyst | `ai/tasks/00-normalize-inputs.md` | Исходные материалы в `ai/work/<task-id>/input/` | `00-bundle.md` |
| A1 | Analyst | `ai/tasks/01-audit-and-feedback.md` | `00-bundle.md` | `01-audit.md`, `01-questions.yaml` |
| — | Человек | Ответить на вопросы | `01-questions.yaml` | `01-questions.yaml` (заполнены `answer`) |
| A2 | Analyst | `ai/tasks/02-extract-model.md` | `00-bundle.md`, `01-questions.yaml` | `02-model.yaml` |
| A3a | Analyst | `ai/tasks/03a-design-api-checks.md` | `02-model.yaml` (+ OpenAPI из `input/`, если есть) | `03-api-cases.yaml` |
| A3b | Analyst | `ai/tasks/03b-design-ui-checks.md` | `02-model.yaml` | `03-ui-cases.yaml` |
| A4 | QA Designer | `ai/tasks/04-design-test-cases.md` | `02-model.yaml`, опц. `03-api-cases.yaml`, `03-ui-cases.yaml`, `01-questions.yaml`, OpenAPI, `ai/schemas/test-plan.schema.yaml` | `04-test-plan.yaml` |
| A5 | QA Coder | `ai/tasks/05-implement-autotests.md` | `04-test-plan.yaml`, `02-model.yaml`, существующие тесты/конфиг тестового фреймворка проекта | файлы автотестов + `05-autotest-report.md` |

Примечания:
- A3a и A3b независимы, запускаются после A2.
- A4 запускается после A2 (и после A3a/A3b, если они выполнялись).
- A5 запускается после A4.

## Режим B: код / diff без требований

| Шаг | Агент | Задача | Вход | Выход |
|---|---|---|---|---|
| B0 | Code Reader | `ai/tasks/02-extract-model.md` (режим `code_only`) | Код/дифф в `ai/work/<task-id>/input/` (`*.patch`/файлы) | `02-model.yaml`, `01-code-bugs.md` |
| B1 | Analyst | `ai/tasks/01-audit-and-feedback.md` (режим `code_only`) | `02-model.yaml`, `01-code-bugs.md`, опц. `input/note.md` | `01-audit.md`, `01-questions.yaml` |
| — | Человек | Ответить на вопросы | `01-questions.yaml` | `01-questions.yaml` (заполнены `answer`) |
| B2 | Analyst | `ai/tasks/02-extract-model.md` (уточнение) | `02-model.yaml`, `01-questions.yaml`, код из `input/` | `02-model.yaml` (обновлённый) |
| B3a/B3b | Analyst | `ai/tasks/03a-*` / `03b-*` | `02-model.yaml` (+ OpenAPI при наличии) | `03-api-cases.yaml`, `03-ui-cases.yaml` |
| B4 | QA Designer | `ai/tasks/04-design-test-cases.md` | как в A4 | `04-test-plan.yaml` |
| B5 | QA Coder | `ai/tasks/05-implement-autotests.md` | как в A5 | файлы автотестов + `05-autotest-report.md` |

## Режим C: триаж падений автотестов

Используется, когда есть группы упавших тестов (например, выгрузка из Allure) и нужно быстро классифицировать причину.

| Шаг | Агент | Задача | Вход | Выход |
|---|---|---|---|---|
| C1 (на группу) | Failure Triager | `ai/tasks/triage-single-group.md` | `ai/work/triage/<group-id>/error.json`, `test_snippet.txt`, `code_hits.txt`, `env_snapshot.txt` (что есть) | `ai/work/triage/<group-id>/result.md` |
| C2 | Скрипт | `ai/run-triage.sh` | папки `ai/work/triage/group-*` | `result.md` по группам + `ai/work/triage/summary.md` |

Классификация verdict: `env_config` / `outdated_test` / `product_bug` / `needs_question`.

## Правила остановки

- После A1/B1 должен существовать `ai/work/<task-id>/01-questions.yaml`.
- Если есть вопрос с `severity: blocker` и пустым `answer` (`null`/`""`/отсутствует) — не запускать A2/B2/A3/B3/A4/B4/A5/B5.
- Вопросы `major`/`minor` без ответа не блокируют прогон, но неопределённости помечаются `OPEN_QUESTION`/`TBD`.
- A4/B4 не запускать, если `02-model.yaml.status != READY` или есть blocker без ответа.
- A5/B5 не запускать, если `04-test-plan.yaml` отсутствует или имеет `status: BLOCKED`.

## Формат запуска агента

В каждом запуске модели передавать:
1. Роль: `ai/agents/<role>.md`.
2. Задачу: `ai/tasks/<task>.md`.
3. Содержимое/пути входных файлов из `## Вход`.
4. Строку контекста: `task_id=<task-id>` (или id группы для триажа).

Конкретная CLI-команда зависит от используемого инструмента (Qwen CLI / opencode / другой раннер). Ниже — примеры.

## Примеры команд (PowerShell)

### Подготовка рабочей папки

```powershell
$taskId = "PROJ-123"
New-Item -ItemType Directory -Force -Path "ai/work/$taskId/input" | Out-Null
# Положите исходные материалы в ai/work/$taskId/input/
```

### Универсальный шаблон вызова (псевдо-CLI)

```powershell
# Замените Invoke-Agent на вашу команду/обёртку.
# Важно: передайте агенту роль, задачу, входные файлы и task_id.
$taskId = "PROJ-123"

Invoke-Agent `
  --role "ai/agents/analyst.md" `
  --task "ai/tasks/01-audit-and-feedback.md" `
  --input "ai/work/$taskId/00-bundle.md" `
  --context "task_id=$taskId"
```

### Режим A: примеры по шагам

```powershell
$taskId = "PROJ-123"

# A0: нормализация входов (Analyst)
Invoke-Agent --role ai/agents/analyst.md --task ai/tasks/00-normalize-inputs.md `
  --input "ai/work/$taskId/input/" --context "task_id=$taskId"

# A1: аудит требований (Analyst)
Invoke-Agent --role ai/agents/analyst.md --task ai/tasks/01-audit-and-feedback.md `
  --input "ai/work/$taskId/00-bundle.md" --context "task_id=$taskId"

# A2: извлечение модели (Analyst) — только после ответов на blocker-вопросы
Invoke-Agent --role ai/agents/analyst.md --task ai/tasks/02-extract-model.md `
  --input "ai/work/$taskId/00-bundle.md" `
  --input "ai/work/$taskId/01-questions.yaml" `
  --context "task_id=$taskId"

# A3a: API-проверки (Analyst)
Invoke-Agent --role ai/agents/analyst.md --task ai/tasks/03a-design-api-checks.md `
  --input "ai/work/$taskId/02-model.yaml" `
  --input "ai/work/$taskId/input/openapi.yaml" `
  --context "task_id=$taskId"

# A3b: UI-проверки (Analyst)
Invoke-Agent --role ai/agents/analyst.md --task ai/tasks/03b-design-ui-checks.md `
  --input "ai/work/$taskId/02-model.yaml" `
  --context "task_id=$taskId"

# A4: тест-кейсы (QA Designer)
Invoke-Agent --role ai/agents/qa-designer.md --task ai/tasks/04-design-test-cases.md `
  --input "ai/work/$taskId/02-model.yaml" `
  --input "ai/work/$taskId/03-api-cases.yaml" `
  --input "ai/work/$taskId/03-ui-cases.yaml" `
  --input "ai/work/$taskId/01-questions.yaml" `
  --input "ai/schemas/test-plan.schema.yaml" `
  --context "task_id=$taskId"

# A5: автотесты (QA Coder) — запускать в окружении тестового проекта
Invoke-Agent --role ai/agents/qa-coder.md --task ai/tasks/05-implement-autotests.md `
  --input "ai/work/$taskId/04-test-plan.yaml" `
  --input "ai/work/$taskId/02-model.yaml" `
  --input "tests/" `
  --input "playwright.config.ts" `
  --context "task_id=$taskId"
```

### Режим B: примеры по шагам

```powershell
$taskId = "PROJ-123"

# B0: фактическая модель по коду/диффу (Code Reader)
Invoke-Agent --role ai/agents/code-reader.md --task ai/tasks/02-extract-model.md `
  --input "ai/work/$taskId/input/" `
  --context "task_id=$taskId mode=code_only"

# B1: аудит фактической модели (Analyst)
Invoke-Agent --role ai/agents/analyst.md --task ai/tasks/01-audit-and-feedback.md `
  --input "ai/work/$taskId/02-model.yaml" `
  --input "ai/work/$taskId/01-code-bugs.md" `
  --input "ai/work/$taskId/input/note.md" `
  --context "task_id=$taskId mode=code_only"

# B2: уточнение модели после ответов (Analyst)
Invoke-Agent --role ai/agents/analyst.md --task ai/tasks/02-extract-model.md `
  --input "ai/work/$taskId/02-model.yaml" `
  --input "ai/work/$taskId/01-questions.yaml" `
  --input "ai/work/$taskId/input/" `
  --context "task_id=$taskId mode=code_only"

# B4/B5 — аналогично A4/A5
```

### Режим C: триаж падений

Подготовьте папки групп:

```text
ai/work/triage/
  group-01/
    error.json
    test_snippet.txt      (опц.)
    code_hits.txt         (опц.)
    env_snapshot.txt      (опц.)
  group-02/
    ...
```

Запуск одной группы (псевдо-CLI):

```powershell
Invoke-Agent --role ai/agents/failure-triager.md --task ai/tasks/triage-single-group.md `
  --input "ai/work/triage/group-01/" `
  --context "group_id=group-01"
```

Пакетный запуск всех групп (bash, реальный скрипт из репозитория):

```bash
# AGENT_CMD должен принимать 3 аргумента: <agent_file> <task_file> <group_dir>
# и записать результат в <group_dir>/result.md
export AGENT_CMD='qwen-cli --new-session --run'
bash ai/run-triage.sh
```

Что делает `ai/run-triage.sh`:
- перебирает `ai/work/triage/group-*`;
- пропускает группы, где уже есть `result.md`;
- вызывает `$AGENT_CMD` для каждой группы;
- собирает `ai/work/triage/summary.md` (сортировка по `affected_tests`).

## Артефакты (ожидаемые)

- `00-bundle.md` — нормализованный входной пакет.
- `01-audit.md` — аудит полноты/противоречий/рисков.
- `01-questions.yaml` — вопросы к человеку (`blocker/major/minor`, `answer`).
- `01-code-bugs.md` — объективные баги, найденные Code Reader (режим B).
- `02-model.yaml` — формализованная модель поведения (по `ai/schemas/model.schema.yaml`).
- `03-api-cases.yaml` / `03-ui-cases.yaml` — проектные проверки.
- `04-test-plan.yaml` — тест-план/тест-кейсы (по `ai/schemas/test-plan.schema.yaml`).
- `05-autotest-report.md` — отчёт о реализации/прогоне автотестов.
- `ai/work/triage/<group-id>/result.md` — вердикт по группе падений.
- `ai/work/triage/summary.md` — сводка по триажу.
