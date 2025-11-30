# Secret, содержащий XML-конфигурацию пользователей ClickHouse.
# Используется для загрузки custom-users.xml
# в каталог конфигурации и добавления пользовательских аккаунтов.
apiVersion: v1
kind: Secret
metadata:
  # Имя секрета. StatefulSet будет монтировать его как файл.
  name: clickhouse-users

  # Пространство имён подставляется из переменной окружения.
  namespace: {{CLICKHOUSE_NAMESPACE}}

  labels:
    # Метка, чтобы можно было группировать ресурсы одного приложения.
    app: clickhouse-single

type: Opaque  # Обычный секрет без специальных типов

data:
  # Содержимое XML-файла custom-users.xml в base64.
  # Генерируется скриптом render_manifests.sh
  custom-users.xml: {{USERS_XML_B64}}
