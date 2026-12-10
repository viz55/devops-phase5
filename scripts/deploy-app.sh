#!/usr/bin/env bash
# Forced command for the deploy user. The SSH key chooses the environment (argument 1).
# The caller may only run: current | deploy <tag> | smoke | version | logs
set -euo pipefail

env_name="${1:-}"
case "$env_name" in
  staging | production) ;;
  *)
    echo "invalid environment" >&2
    exit 2
    ;;
esac

action=""
tag=""
extra=""
read -r action tag extra <<< "${SSH_ORIGINAL_COMMAND:-}" || true

base=/opt/app
envfile="$base/$env_name.env"
if [ ! -r "$envfile" ]; then
  echo "missing $envfile" >&2
  exit 2
fi

set -a
# shellcheck source=/dev/null
. "$envfile"
set +a
export APP_TAG="${tag:-unknown}"

compose() {
  docker compose -p "app-$env_name" --env-file "$envfile" -f "$base/compose.prod.yaml" "$@"
}

case "$action" in
  current)
    cid=$(compose ps -q app 2> /dev/null || true)
    if [ -z "$cid" ]; then
      echo none
      exit 0
    fi
    image=$(docker inspect --format '{{.Config.Image}}' "$cid")
    echo "${image##*:}"
    ;;
  deploy)
    if ! [[ "$tag" =~ ^[A-Za-z0-9][A-Za-z0-9_.-]{0,127}$ ]] || [ -n "$extra" ]; then
      echo "invalid tag" >&2
      exit 2
    fi
    echo "deploying $IMAGE_REPO:$tag to $env_name"
    compose pull
    compose up -d --remove-orphans
    compose ps
    ;;
  smoke)
    curl --fail --silent --show-error --retry 10 --retry-delay 3 --retry-all-errors \
      --retry-connrefused --max-time 5 "http://127.0.0.1:${APP_PORT}/health"
    echo
    ;;
  version)
    curl --fail --silent --show-error --max-time 5 "http://127.0.0.1:${APP_PORT}/version"
    echo
    ;;
  logs)
    compose logs --tail 30 app
    ;;
  *)
    echo "usage: current | deploy <tag> | smoke | version | logs" >&2
    exit 2
    ;;
esac
