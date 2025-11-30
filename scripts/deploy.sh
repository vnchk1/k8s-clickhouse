#!/usr/bin/env bash
set -euo pipefail

# Скрипт собирает манифесты и применяет их в кластере Kubernetes
# Определяем путь к директории скрипта
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# Определяем корень репозитория
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# Путь к файлу окружения, можно передать первым аргументом, иначе используется .env
ENV_FILE="${1:-$REPO_ROOT/.env}"

# Проверяем, что kubectl установлен
if ! command -v kubectl >/dev/null 2>&1; then
  echo "[ошибка] Требуется установленный kubectl" >&2
  exit 1
fi

# Вызываем скрипт генерации манифестов. Передем ему  файл окружения
"$SCRIPT_DIR/render_manifests.sh" "$ENV_FILE"

# Применяем сгенерированные YAML-манифесты в кластер
echo "[инфо] Применение ресурсов..."
kubectl apply -f "$REPO_ROOT/dist"

# Уведомляем об успешном развёртывании
echo "[успех] ClickHouse развернут согласно манифестам"