# Service предоставляет доступ к ClickHouse из кластера и/или извне, в зависимости от типа
# Этот манифест использует селектор для сопоставления подов
apiVersion: v1
kind: Service
metadata:
  # Имя сервиса, по которому поды будут доступны внутри кластера
  name: clickhouse-single

  # Пространство имён подставляется из переменной окружения шаблона
  namespace: {{CLICKHOUSE_NAMESPACE}}

  labels:
    # Метка для идентификации и поиска ресурсов приложения
    app: clickhouse-single

spec:
  # Тип сервиса (ClusterIP, NodePort, LoadBalancer и т.д.) задаётся шаблоном
  # Определяет, как и откуда будет доступен ClickHouse.
  type: {{CLICKHOUSE_SERVICE_TYPE}}

  # Селектор связывает сервис с подами, у которых есть метка app: clickhouse-single
  selector:
    app: clickhouse-single

  # Порты, которые проксируются на целевые поды
  ports:
    - name: tcp
      # Порт сервиса (и клиента ClickHouse по TCP)
      port: {{CLICKHOUSE_TCP_PORT}}
      # Целевой порт контейнера в поде
      targetPort: {{CLICKHOUSE_TCP_PORT}}
    - name: http
      # HTTP-порт ClickHouse (например для веб-интерфейса или HTTP API)
      port: {{CLICKHOUSE_HTTP_PORT}}
      targetPort: {{CLICKHOUSE_HTTP_PORT}}