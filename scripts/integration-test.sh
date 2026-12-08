#!/usr/bin/env bash
set -euo pipefail

image="${1:?usage: integration-test.sh <image>}"
name="ci-it-$$"
port=5055

cleanup() {
  docker logs "$name" 2>&1 | tail -n 20 || true
  docker rm -f "$name" > /dev/null 2>&1 || true
}
trap cleanup EXIT

docker run -d --name "$name" -p "$port:5000" \
  -e MARIADB_DATABASE=test -e MARIADB_USER=test -e MARIADB_PASSWORD=test \
  "$image" > /dev/null

status=000
for _ in $(seq 1 30); do
  status=$(curl -s -o /dev/null -w '%{http_code}' "http://localhost:$port/health" || true)
  if [ "$status" = "200" ]; then
    break
  fi
  sleep 1
done

echo "GET /health returned $status"
if [ "$status" != "200" ]; then
  echo "integration test FAILED"
  exit 1
fi
echo "integration test passed"
