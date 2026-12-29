#!/usr/bin/env bash
# Logs in through the frontend container and checks that Sidekiq fills a queued order.
set -euo pipefail
base=http://localhost:8080/api/v1
for _ in $(seq 60); do curl -sf http://localhost:8080/health >/dev/null && break; sleep 2; done
curl -sf http://localhost:8080/health; echo
curl -sf http://localhost:8080/ | grep -q '<div id="root">'
json='Content-Type: application/json'
token=$(curl -sf -H "$json" -d '{"email":"demo@meridian.local","password":"DemoPass123!"}' $base/auth/login | jq -re '.token // .data.token')
auth="Authorization: Bearer $token"
account=$(curl -sf -H "$auth" $base/accounts | jq -re '.data[0].id')
order=$(curl -sf -H "$auth" -H "$json" -H "Idempotency-Key: smoke-$RANDOM-$RANDOM" \
  -d '{"symbol":"AAPL","side":"BUY","order_type":"MARKET","quantity":1}' $base/accounts/$account/orders | jq -re '.data.id')
for _ in $(seq 20); do
  status=$(curl -sf -H "$auth" $base/accounts/$account/orders/$order | jq -r '.data.status')
  [ "$status" = filled ] && break
  sleep 1
done
echo "queued order: $status"
[ "$status" = filled ]
curl -sf -X POST -H "$auth" $base/accounts/$account/reconciliations | jq -e '.data.status == "passed"'
