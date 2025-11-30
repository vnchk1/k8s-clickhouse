#!/usr/bin/env bash
set -euo pipefail

# Скрипт удаляет ранее созданные ресурсы ClickHouse
# Определяем путь к директории скрипта
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# Определяем корень репозитория (папка уровнем выше)
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Проверяем, что kubectl установлен в системе
if ! command -v kubectl >/dev/null 2>&1; then
  echo "[ошибка] Требуется установленный kubectl" >&2
  exit 1
fi

# Проверяем, что каталог dist существует (в нем должны быть манифесты)
if [[ ! -d "$REPO_ROOT/dist" ]]; then
  echo "[ошибка] Каталог dist не найден, сначала выполните render_manifests.sh" >&2
  exit 1
fi

# Удаляем ресурсы из Kubernetes, указанные в каталоге dist
# --ignore-not-found позволяет избежать ошибки, если какие-то ресурсы уже отсутствуют
echo "[инфо] Удаление ресурсов..."
kubectl delete -f "$REPO_ROOT/dist" --ignore-not-found

# Сообщаем об успешном завершении
echo "[успех] Ресурсы ClickHouse удалены"
