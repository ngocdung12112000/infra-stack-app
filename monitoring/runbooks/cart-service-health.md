# Cart service health

Alerts: `CartDown`, `CartHighErrorRate` (both critical). Dashboard: **Cart**.

## What users see
- The cart count stays at 0 and adding to the cart shows "The cart is not available".
- Browsing and search keep working. Carts are stored in Redis and come back with the service.

## Check
1. `docker logs stackshop-backend-cart-1` for Redis, Kafka or gRPC errors.
2. `docker exec stackshop-infra-redis-1 redis-cli ping` (Redis is the only store of carts).
3. `CART_CATALOG_UNAVAILABLE` (503) means catalog does not answer on gRPC (port 8081): check the
   catalog service. When inventory does not answer, the cart still works and skips the stock check.

## Redis data
Carts are the only copy. Redis must keep `--appendonly yes` (`local/compose.yml`); never remove the
Redis volume to "fix" a cart problem.
