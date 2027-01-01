# CLAUDE.md (stackshop-infra)

Local third-party infra: MySQL, MongoDB, Redis, Mailpit, Prometheus, Grafana (default), plus Kafka + Kafka UI behind the `messaging` profile (Phase 2), and Elasticsearch + Kibana behind the `search` profile (Phase 2). RabbitMQ and LocalStack come in later phases. `k8s/apps/identity` is the first service (Kustomize base + dev/staging/prod overlays); ArgoCD Applications are in `argocd/apps/`.

```bash
docker compose -f local/compose.yml up -d     # creates network "stackshop"
docker compose -f local/compose.yml config    # validate
```

Ports: mysql 3306, mongo 27017, redis 6379, mailpit 8025 (UI) / 1025 (SMTP), prometheus 9090, grafana 3030 (admin/admin), kafka 9092 and kafka-ui 8085 (profile `messaging`), elasticsearch 9200 and kibana 5601 (profile `search`).

Kafka (profile `messaging`, not started by the default `up -d`):

```bash
docker compose -f local/compose.yml --profile messaging up -d    # kafka + kafka-ui + kafka-init (creates topics, then exits)
docker compose -f local/compose.yml --profile messaging run --rm kafka-init   # re-run topic creation (idempotent)
```

- containers on the `stackshop` network: `kafka:9092`
- host tools (IDE `dotnet run`, kcat): `localhost:9092`
- Topics are created by `local/init/kafka/create-topics.sh` (auto-create is off): `identity.user-events` (3), `catalog.product-events` (6), `catalog.product-snapshot` (6, compacted), each event topic with `.retry.1m` (same partitions) and `.dlq` (1). Replication factor 1. Add topics to that script as services arrive (docs/04 section 3.2).
- Broker heap is capped at 512m, Kafka UI at 384m. No Prometheus scrape job yet (no kafka exporter).

Elasticsearch (profile `search`, not started by the default `up -d`):

```bash
docker compose -f local/compose.yml --profile search up -d elasticsearch kibana
curl "localhost:9200/_cluster/health?pretty"
docker compose -f local/compose.yml --profile search stop elasticsearch kibana
```

- containers on the `stackshop` network: `http://elasticsearch:9200`
- host tools (IDE `dotnet run`, curl): `http://localhost:9200`; Kibana: `http://localhost:5601`
- Single node, security disabled (local only). ES heap 1g (container limit 2g), Kibana limit 1g. Data is in the `es-data` volume. Keep both image tags identical.
- A single node cannot place replica shards, so an index with replicas shows `yellow`. That is expected locally.
- No index init script: the search service creates its index template and alias (`products` -> `products-v1`) at startup (docs/03 section 5). No Prometheus scrape job yet (no elasticsearch-exporter).

MongoDB runs as a single-node replica set `rs0` (needed for transactions). Connection strings:
- containers on the `stackshop` network: `mongodb://mongo:27017/?replicaSet=rs0`
- host tools (mongosh, Compass, `dotnet run` from the IDE): `mongodb://localhost:27017/?directConnection=true`

Monitoring: `monitoring/dashboards/*.json` are provisioned into local Grafana (folder StackShop). Alert rules are authored as PrometheusRule CRs in `monitoring/rules/`; the local Prometheus reads the generated copies in `monitoring/prometheus/rules/`:

```bash
python monitoring/scripts/render-local-rules.py   # regenerate after editing monitoring/rules/*.rules.yaml (CI runs --check)
curl -X POST localhost:9090/-/reload               # reload Prometheus (lifecycle API enabled)
```

K8s checks: `kubectl kustomize k8s/apps/<svc>/overlays/<env> | kubeconform -strict -ignore-missing-schemas -`, plus `kube-linter lint`.
Scrape targets for backend services (gateway, catalog, identity, search, inventory, cart on :8080) are DOWN until those containers run.

