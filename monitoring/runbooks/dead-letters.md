# Dead-lettered messages

Alert: `ConsumerDeadLetters` (warning). Dashboard: **Messaging** or **Inventory**.

1. Find the cause in the consumer's logs (label `job`).
2. Read the message and its error headers in `<topic>.dlq` with Kafka UI (http://localhost:8085).
3. Fix the cause. For the search service, run a reindex to rebuild what was missed. There is no automatic replay.
