#!/usr/bin/env bash
set -euo pipefail

# Скрипт рендерит шаблоны в dist/ используя переменные окружения
# Определяем директории: путь к скрипту, корень репозитория, выходная директория и директория с шаблонами
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DIST_DIR="$REPO_ROOT/dist"
MANIFEST_DIR="$REPO_ROOT/manifests"
ENV_FILE="${1:-$REPO_ROOT/.env}"  # Файл окружения можно передать первым аргументом

# Проверяем, что файл окружения существует
if [[ ! -f "$ENV_FILE" ]]; then
  echo "[ошибка] Файл с переменными $ENV_FILE не найден" >&2
  exit 1
fi

# Загружаем переменные окружения из файла
set -a           # Автоматически экспортировать все переменные
# shellcheck disable=SC1090
source "$ENV_FILE"  # Подгружаем .env
set +a

# Функция для проверки, что обязательная переменная окружения определена
require_var() {
  local var_name=$1
  # Проверяем, что переменная задана и непустая
  if [[ -z "${!var_name:-}" ]]; then
    echo "[ошибка] Переменная $var_name должна быть задана в $ENV_FILE" >&2
    exit 1
  fi
}

# Проверяем наличие обязательных переменных для ClickHouse
require_var CLICKHOUSE_VERSION
require_var CLICKHOUSE_NAMESPACE
require_var CLICKHOUSE_USERS_JSON
require_var CLICKHOUSE_STORAGE_SIZE
require_var CLICKHOUSE_SERVICE_TYPE
require_var CLICKHOUSE_TCP_PORT
require_var CLICKHOUSE_HTTP_PORT

# Создаем директорию dist/, если она отсутствует
mkdir -p "$DIST_DIR"

# Функция генерации конечного файла из шаблона. Здесь заменяем {{VAR}} переменными окружения
render_template() {
  local template=$1
  local output=$2
  python3 - "$template" "$output" <<'PY'
import os
import re
import sys
from pathlib import Path

# Получаем входные параметры: путь к шаблону и куда писать результат
template_path, output_path = sys.argv[1:3]
content = Path(template_path).read_text()

# Функция замены {{VAR}} на соответствующие переменные окружения
def replace(match: re.Match) -> str:
    key = match.group(1)
    value = os.environ.get(key)
    if value is None:
        sys.stderr.write(f"[ошибка] В окружении отсутствует переменная {key}\n")
        sys.exit(1)
    return value

# Заменяем все шаблонные переменные
rendered = re.sub(r"\{\{([A-Z0-9_]+)\}\}", replace, content)
# Записываем результат в файл
Path(output_path).write_text(rendered)
PY
}

# Формируем секцию storageClass, если переменная задана
build_storage_class_section() {
  if [[ -n "${CLICKHOUSE_STORAGE_CLASS:-}" ]]; then
    export STORAGE_CLASS_SECTION="        storageClassName: ${CLICKHOUSE_STORAGE_CLASS}"
  else
    export STORAGE_CLASS_SECTION="        # storageClassName не задан, будет использован класс по умолчанию"
  fi
}

# Генерация users.xml из JSON (списка пользователей)
build_users_xml() {
  local json_input="$CLICKHOUSE_USERS_JSON"
  python3 - "$json_input" <<'PY'
import json, sys, html, re
raw = sys.argv[1]

# Парсим JSON и проверяем корректность
try:
    users = json.loads(raw)
except json.JSONDecodeError as exc:
    sys.stderr.write(f"[ошибка] Некорректный JSON пользователей: {exc}\n")
    sys.exit(1)

# Проверяем, что JSON — не пустой список
if not isinstance(users, list) or not users:
    sys.stderr.write("[ошибка] Список пользователей должен быть непустым массивом\n")
    sys.exit(1)

# Генерируем XML
print('<clickhouse>')
print('  <users>')
for entry in users:
    if not isinstance(entry, dict):
        sys.stderr.write("[ошибка] Пользователь описывается объектом JSON\n")
        sys.exit(1)

    name = entry.get('name')
    password = entry.get('password')
    if not name or not password:
        sys.stderr.write("[ошибка] Для каждого пользователя нужны name и password\n")
        sys.exit(1)

    # Проверяем валидность имени пользователя
    if not re.match(r'^[A-Za-z0-9_-]+$', name):
        sys.stderr.write(f"[ошибка] Недопустимое имя пользователя {name}\n")
        sys.exit(1)

    profile = entry.get('profile', 'default')
    quota = entry.get('quota', 'default')
    networks = entry.get('networks') or ['0.0.0.0/0']  # Если не задано — разрешаем всех

    print(f"    <{name}>")
    print(f"      <password>{html.escape(password)}</password>")
    print(f"      <profile>{html.escape(profile)}</profile>")
    print(f"      <quota>{html.escape(quota)}</quota>")
    print("      <networks>")
    for net in networks:
        print(f"        <ip>{html.escape(net)}</ip>")
    print("      </networks>")
    print(f"    </{name}>")

print('  </users>')
print('</clickhouse>')
PY
}

# Кодируется XML в base64 для секрета в Kubernetes
USERS_XML=$(build_users_xml)
export USERS_XML_B64=$(printf '%s' "$USERS_XML" | base64 | tr -d '\n')

# Формируем секцию storageClass
build_storage_class_section

# Экспортируем основные переменные окружения для шаблонов
export CLICKHOUSE_VERSION CLICKHOUSE_NAMESPACE CLICKHOUSE_STORAGE_SIZE
export CLICKHOUSE_SERVICE_TYPE CLICKHOUSE_TCP_PORT CLICKHOUSE_HTTP_PORT

# Рендерим файлы
render_template "$MANIFEST_DIR/clickhouse-users-secret.yaml.tpl" "$DIST_DIR/clickhouse-users-secret.yaml"
render_template "$MANIFEST_DIR/clickhouse-service.yaml.tpl" "$DIST_DIR/clickhouse-service.yaml"
render_template "$MANIFEST_DIR/clickhouse-statefulset.yaml.tpl" "$DIST_DIR/clickhouse-statefulset.yaml"

# Сообщаем об успешном завершении
echo "[успех] Манифесты собраны в $DIST_DIR"
