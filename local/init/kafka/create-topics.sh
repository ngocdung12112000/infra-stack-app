#!/bin/sh
# Idempotently creates the Kafka topics from docs/04-messaging-and-events.md section 3.2.
# Runs in the one-shot `kafka-init` container (profile: messaging). Safe to re-run: --if-not-exists.
# Replication factor is 1 locally (K8s/Strimzi uses 3 + min.insync.replicas=2).
set -eu

BOOTSTRAP="${KAFKA_BOOTSTRAP:-kafka:9092}"
KT=/opt/kafka/bin/kafka-topics.sh

create() { # name partitions [extra --config args...]
  name="$1"; parts="$2"; shift 2
  "$KT" --bootstrap-server "$BOOTSTRAP" --create --if-not-exists \
    --topic "$name" --partitions "$parts" --replication-factor 1 "$@"
}

# Event topic + retry + DLQ.
#  - retry topic: same partition count as the source (keeps per-key ordering on replay); only 1m tier for now.
#  - DLQ: 1 partition (docs 3.2), retained 14 days for ops/replay.
event_topic() { # name partitions
  create "$1" "$2" --config retention.ms=604800000
  create "$1.retry.1m" "$2" --config retention.ms=86400000
  create "$1.dlq" 1 --config retention.ms=1209600000
}

echo "Waiting for broker at $BOOTSTRAP ..."
i=0
until "$KT" --bootstrap-server "$BOOTSTRAP" --list >/dev/null 2>&1; do
  i=$((i+1)); [ "$i" -ge 30 ] && { echo "broker not reachable" >&2; exit 1; }
  sleep 2
done

# Phase 2 topics (identity + catalog + inventory). Add the rest with their services (see docs/04 3.2).
event_topic identity.user-events    3   # key = userId
event_topic catalog.product-events  6   # key = productId
event_topic inventory.stock-events 6   # key = sku

# Compacted snapshot for search bootstrap/rebuild (key = productId). Compaction => no time retention.
create catalog.product-snapshot 6 \
  --config cleanup.policy=compact --config min.cleanable.dirty.ratio=0.1 --config segment.ms=3600000

echo "Topics:"
"$KT" --bootstrap-server "$BOOTSTRAP" --list
