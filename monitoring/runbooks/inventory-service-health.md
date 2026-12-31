# Inventory service health

Alerts: `InventoryDown`, `InventoryHighErrorRate` (both critical). Dashboard: **Inventory**.

## What users see
- The stock badge disappears from product pages; the admin inventory pages show a load error.
- Search retries product events and then dead-letters them, and a reindex fails and keeps the old index.

## Check
1. `docker logs stackshop-backend-inventory-1` for MySQL, Redis or Kafka errors.
2. `curl http://localhost:5004/health/ready`.
3. On the dashboard, see whether one route or all of them fail.

## After recovery
Dead-lettered product events are not replayed automatically: run a search reindex.
