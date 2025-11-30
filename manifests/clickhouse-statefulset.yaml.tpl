# StatefulSet разворачивает ClickHouse как единичный экземпляр.
# Использует постоянное хранилище, пробрасывает порты и подключает конфигурацию пользователей.
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: clickhouse-single

  # Пространство имён подставляется из переменной окружения
  namespace: {{CLICKHOUSE_NAMESPACE}}

  labels:
    # Метка для группировки ресурсов одного приложения
    app: clickhouse-single

spec:
  # Имя сервиса, который будет создан
  serviceName: clickhouse-single

  # Разворачиваем один экземпляр
  replicas: 1

  # Метки, по которым StatefulSet находит свои поды
  selector:
    matchLabels:
      app: clickhouse-single

  template:
    metadata:
      labels:
        app: clickhouse-single

    spec:
      containers:
        - name: clickhouse
          # Используем сервер ClickHouse, версия подставляется из переменных окружения
          image: clickhouse/clickhouse-server:{{CLICKHOUSE_VERSION}}
          imagePullPolicy: IfNotPresent

          # Пробрасываем основные порты ClickHouse
          ports:
            - name: tcp
              containerPort: {{CLICKHOUSE_TCP_PORT}}
            - name: http
              containerPort: {{CLICKHOUSE_HTTP_PORT}}

          # Монтируем постоянные данные и файл конфигурации пользователей
          volumeMounts:
            - name: clickhouse-data
              mountPath: /var/lib/clickhouse
            - name: clickhouse-config
              mountPath: /etc/clickhouse-server/users.d/custom-users.xml
              subPath: custom-users.xml

          # База по умолчанию
          env:
            - name: CLICKHOUSE_DB
              value: default

          # Проверка TCP-порта
          readinessProbe:
            tcpSocket:
              port: tcp
            initialDelaySeconds: 10
            periodSeconds: 5

          # Проверка TCP-порта
          livenessProbe:
            tcpSocket:
              port: tcp
            initialDelaySeconds: 30
            periodSeconds: 10

      volumes:
        # Том с файлом custom-users.xml
        - name: clickhouse-config
          secret:
            secretName: clickhouse-users

  # Создаёт PVC для хранения данных ClickHouse
  volumeClaimTemplates:
    - metadata:
        name: clickhouse-data
      spec:
        # Если указан storageClass, вставляется секция STORAGE_CLASS_SECTION
{{STORAGE_CLASS_SECTION}}
        accessModes:
          - ReadWriteOnce
        resources:
          requests:
            storage: {{CLICKHOUSE_STORAGE_SIZE}}