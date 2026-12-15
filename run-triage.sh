#!/usr/bin/env bash
set -euo pipefail

# ---------------------------------------------------------------------------
# AGENT_CMD — команда CLI-агента, запускающая ОТДЕЛЬНУЮ СВЕЖУЮ сессию.
# Скрипт вызывает: $AGENT_CMD <agent_file> <task_file> <group_dir>
# Команда обязана прочитать agent/task и записать result.md в <group_dir>.
#
# Пример (замените на ваш CLI):
#   export AGENT_CMD='qwen-cli --new-session --run'
# или оберните в скрипт/функцию-обёртку. Заглушка только печатает инструкцию.
# ---------------------------------------------------------------------------
AGENT_CMD="${AGENT_CMD:-}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TRIAGE_DIR="$ROOT_DIR/ai/work/triage"
AGENT_FILE="$ROOT_DIR/ai/agents/failure-triager.md"
TASK_FILE="$ROOT_DIR/ai/tasks/triage-single-group.md"
SUMMARY_FILE="$TRIAGE_DIR/summary.md"

if [[ -z "$AGENT_CMD" ]]; then
  echo "ОШИБКА: задайте AGENT_CMD (команда запуска агента в свежей сессии)." >&2
  echo "Пример: AGENT_CMD='qwen-cli --new-session --run' bash ai/run-triage.sh" >&2
  echo "Ожидаемый вызов: \$AGENT_CMD <agent_file> <task_file> <group_dir>" >&2
  exit 1
fi

if [[ ! -d "$TRIAGE_DIR" ]]; then
  echo "ОШИБКА: нет директории $TRIAGE_DIR" >&2
  exit 1
fi

shopt -s nullglob
groups=("$TRIAGE_DIR"/group-*)
shopt -u nullglob

if [[ ${#groups[@]} -eq 0 ]]; then
  echo "Нет папок group-* в $TRIAGE_DIR"
  exit 0
fi

processed=0
skipped=0
failed=0

for group_dir in "${groups[@]}"; do
  [[ -d "$group_dir" ]] || continue
  group_name="$(basename "$group_dir")"
  result_file="$group_dir/result.md"

  if [[ -f "$result_file" ]]; then
    echo "[SKIP] $group_name: result.md уже существует"
    skipped=$((skipped + 1))
    continue
  fi

  echo "[RUN]  $group_name: запуск свежей сессии агента"
  if $AGENT_CMD "$AGENT_FILE" "$TASK_FILE" "$group_dir"; then
    if [[ -f "$result_file" ]]; then
      echo "[OK]   $group_name: result.md создан"
      processed=$((processed + 1))
    else
      echo "[WARN] $group_name: агент завершился, но result.md не найден" >&2
      failed=$((failed + 1))
    fi
  else
    echo "[ERR]  $group_name: команда агента вернула ошибку (можно перезапустить скрипт)" >&2
    failed=$((failed + 1))
  fi
done

# --- Сборка summary.md (все существующие result.md, сортировка по affected_tests desc) ---
tmp_rows="$(mktemp)"
trap 'rm -f "$tmp_rows"' EXIT

for result_file in "$TRIAGE_DIR"/group-*/result.md; do
  [[ -f "$result_file" ]] || continue
  group_name="$(basename "$(dirname "$result_file")")"
  affected="$(grep -E '^- affected_tests:' "$result_file" | head -n1 | sed -E 's/.*:[[:space:]]*([0-9]+).*/\1/' || true)"
  verdict="$(grep -E '^- verdict:' "$result_file" | head -n1 | sed -E 's/.*:[[:space:]]*([^[:space:]]+).*/\1/' || true)"
  confidence="$(grep -E '^- confidence:' "$result_file" | head -n1 | sed -E 's/.*:[[:space:]]*([^[:space:]]+).*/\1/' || true)"
  [[ "$affected" =~ ^[0-9]+$ ]] || affected=0
  [[ -n "$verdict" ]] || verdict="unknown"
  [[ -n "$confidence" ]] || confidence="unknown"
  printf '%s\t%s\t%s\t%s\t%s\n' "$affected" "$group_name" "$verdict" "$confidence" "$result_file" >> "$tmp_rows"
done

{
  echo "# Triage summary"
  echo
  echo "Сгенерировано: $(date -u '+%Y-%m-%d %H:%M:%S UTC')"
  echo
  echo "| affected_tests | group | verdict | confidence | result |"
  echo "|---:|---|---|---|---|"
  if [[ -s "$tmp_rows" ]]; then
    sort -t$'\t' -k1,1nr -k2,2 "$tmp_rows" | while IFS=$'\t' read -r affected group_name verdict confidence result_file; do
      rel="ai/work/triage/${group_name}/result.md"
      printf '| %s | %s | %s | %s | %s |\n' "$affected" "$group_name" "$verdict" "$confidence" "$rel"
    done
  else
    echo "| 0 | - | - | - | нет result.md |"
  fi
  echo
  echo "Итого: processed=$processed, skipped=$skipped, failed=$failed"
} > "$SUMMARY_FILE"

echo "[DONE] Summary: $SUMMARY_FILE (processed=$processed, skipped=$skipped, failed=$failed)"
[[ $failed -eq 0 ]] || exit 1
