# Transactional outbox (backlog, not draining, publish failures)

Alerts: `OutboxBacklog` (warning), `OutboxNotDraining` (critical), `OutboxPublishFailures` (warning).
Dashboard: **Messaging / Outbox**. The `job` label names the service.

## What it means
Events are written to the `outbox_messages` table in the same transaction as the state change, and a relay
publishes them to Kafka (docs/04 section 6). Nothing is lost while the relay is behind, but consumers see stale
data until it catches up.

## 1. Scope
- "Publish failures" above zero: the relay runs but Kafka (or the topic) rejects or times out.
- Backlog without failures and without publishes: the relay is not running or is stuck on the database.
- Backlog with a healthy publish rate: it is slower than the write rate (burst, seeding, high publish latency).

## 2. Check
- Service logs: `docker logs stackshop-backend-identity-1` (local) or `kubectl -n stackshop logs deploy/identity`.
- Kafka, local: `docker compose -f local/compose.yml --profile messaging ps`. Kafka only runs with the
  `messaging` profile, so an outbox that fills up right after a default `up -d` usually means it is not started.
- Topics exist (auto-create is off): Kafka UI on :8085, or re-run
  `docker compose -f local/compose.yml --profile messaging run --rm kafka-init`.
- Config: `Kafka__BootstrapServers` (local containers `kafka:9092`, K8s see the service ConfigMap), and in K8s
  the NetworkPolicy must allow egress to the `data` namespace on 9092.
- Database (read only):
  `SELECT COUNT(*), MIN(occurred_at) FROM outbox_messages WHERE processed_at IS NULL;`

## 3. Fix
- Kafka down: restore the broker. The relay retries and the backlog drains on its own.
- Missing topic: add it to `local/init/kafka/create-topics.sh` (local) or the KafkaTopic CRs (K8s).
- One message always failing (same error repeating, backlog not moving): hand it to the backend owner with the
  message id and error. Do not delete outbox rows; that loses the event.
- Relay stuck: restart the service (`docker restart ...` locally, `kubectl rollout restart` by a human in K8s).
  Roll back through a GitOps revert if it started with a deploy.

## 4. Verify
"Pending messages" returns to 0, the failure rate to 0, and the alert resolves.
