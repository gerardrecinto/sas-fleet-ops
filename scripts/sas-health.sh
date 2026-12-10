#!/usr/bin/env bash
# Checks that the SAS server tiers answer on their ports, in start order.
#
#   SAS_SERVICES="metadata:8561 spawner:8581 workspace:8591" scripts/sas-health.sh
#
# List the services in start order and use the ports from your own deployment (the SAS
# configuration directory has them). SAS starts the metadata server first, then the servers that
# need it (object spawner, OLAP, SAS/SHARE, SAS/CONNECT spawner), then the web application server
# last. It stops in the reverse order, and stopping metadata stops the servers that depend on it.
# So when something is down this script names the first one that is, because that is usually the cause.
#
# Exit 0 all up, 1 something is down, 2 no services configured.
set -u

HOST="${SAS_HOST:-127.0.0.1}"
TIMEOUT="${SAS_HEALTH_TIMEOUT:-3}"

if [ -z "${SAS_SERVICES:-}" ]; then
  echo "Set SAS_SERVICES to a space-separated list of name:port, in start order." >&2
  exit 2
fi

up() { timeout "$TIMEOUT" bash -c "exec 3<>/dev/tcp/$HOST/$1" 2>/dev/null; }

first_down=""
for entry in $SAS_SERVICES; do
  name="${entry%%:*}"
  port="${entry##*:}"
  if up "$port"; then
    printf 'up    %-12s %s\n' "$name" "$port"
  else
    printf 'DOWN  %-12s %s\n' "$name" "$port"
    [ -n "$first_down" ] || first_down="$name"
  fi
done

if [ -n "$first_down" ]; then
  echo "First service down: $first_down. Start it before anything listed after it."
  exit 1
fi
