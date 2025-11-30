# Развёртывание ClickHouse в Kubernetes

Проект разворачивает single-инсталляцию ClickHouse в Kubernetes на обычной Ubuntu и в WSL Ubuntu. Все настройки вынесены в `.env`, а генерация YAML выполняется скриптами без дополнительных зависимостей (только стандартные утилиты и Python из базовой поставки).

## Что понадобится
- Kubernetes‑кластер (подойдёт kind, minikube или существующий кластер).
- Доступный `kubectl` с рабочим `~/.kube/config`.
- `bash`, `python3`, `base64` (используются в скриптах рендеринга).

### Особенности WSL Ubuntu
1. Убедитесь, что kubeconfig виден в WSL: смонтируйте `C:` и экспортируйте `KUBECONFIG=/mnt/c/Users/<USER>/.kube/config` при необходимости.
2. Порт‑форвардинг делайте из WSL: `kubectl port-forward -n <namespace> service/clickhouse-single 9000:9000`, затем подключайтесь с Windows по `localhost`.

### Особенности обычной Ubuntu
1. Установите kubectl и создайте кластер. Пример для microk8s:
   ```bash
   sudo snap install microk8s --classic
   sudo usermod -aG microk8s $USER
   newgrp microk8s
   microk8s status --wait-ready
   microk8s kubectl get nodes
   ```
2. Проверьте, что `kubectl` управляет кластером без sudo (в microk8s можно экспортировать alias `alias kubectl='microk8s kubectl'`).

## Быстрый старт
1. Склонируйте репозиторий и перейдите в каталог проекта.
2. Скопируйте шаблон переменных: `cp config/values.example.env .env`.
3. Отредактируйте `.env` под себя:
   - `CLICKHOUSE_VERSION` — версия образа `clickhouse/clickhouse-server`.
   - `CLICKHOUSE_NAMESPACE` — namespace для всех ресурсов.
   - `CLICKHOUSE_USERS_JSON` — JSON‑массив пользователей. Минимальный пример:
     ```json
     [{"name":"admin","password":"s3cret","profile":"default","quota":"default","networks":["0.0.0.0/0"]}]
     ```
   - `CLICKHOUSE_STORAGE_CLASS` — имя StorageClass (оставьте пустым, чтобы использовать класс по умолчанию).
   - `CLICKHOUSE_STORAGE_SIZE`, `CLICKHOUSE_SERVICE_TYPE`, `CLICKHOUSE_TCP_PORT`, `CLICKHOUSE_HTTP_PORT` — параметры хранилища и сервисов.

## Генерация манифестов
Соберите YAML и конфигурацию пользователей в `dist/`:
```bash
./scripts/render_manifests.sh .env
ls dist/
```
Скрипт проверит обязательные переменные, сгенерирует Secret с пользователями, Service и StatefulSet и сообщит об ошибке, если JSON пользователей некорректен.

## Деплой и удаление
Примените готовые манифесты в кластер:
```bash
./scripts/deploy.sh .env
kubectl get pods -n <namespace>
```
Удаление ресурсов:
```bash
./scripts/destroy.sh
```

## Проверка работы
1. Найдите под: `kubectl get pods -n <namespace>`.
2. Подключитесь внутрь: `kubectl exec -n <namespace> -it <pod> -- clickhouse-client --user <имя> --password <пароль>`.
3. Для доступа с хоста пробросьте порт: `kubectl port-forward -n <namespace> service/clickhouse-single 9000:9000` и подключайтесь любым клиентом по `localhost:9000`.

## Что находится в репозитории
- `config/values.example.env` — пример переменных окружения.
- `manifests/*.tpl` — шаблоны Kubernetes‑ресурсов.
- `scripts/render_manifests.sh` — сборка YAML и XML пользователей в `dist/`.
- `scripts/deploy.sh` / `scripts/destroy.sh` — применение и удаление ресурсов.
- `dist/` — каталог с готовыми манифестами (создаётся после рендеринга).

## Диагностика
- Просмотр состояния: `kubectl describe pod clickhouse-single-0 -n <namespace>`.
- Логи ClickHouse: `kubectl logs clickhouse-single-0 -n <namespace>`.
- Ошибки пользователей: проверьте формат `CLICKHOUSE_USERS_JSON` (скрипт укажет строку ошибки при рендеринге).
