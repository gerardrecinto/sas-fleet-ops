#!/usr/bin/env bash
# Checks a host before a SAS install. Exits 1 if anything fails, so a pipeline stops.
# Thresholds come from the environment. Confirm them against the SAS requirements for your release.
#   PREFLIGHT_MODE=image   skip checks that only make sense on a running instance
set -u

MODE="${PREFLIGHT_MODE:-host}"
MIN_MEM_GB="${MIN_MEM_GB:-16}"
MIN_DATA_GB="${MIN_DATA_GB:-100}"
MIN_NOFILE="${MIN_NOFILE:-32768}"
SAS_USER="${SAS_USER:-sas}"
SAS_DATA_DIR="${SAS_DATA_DIR:-/sasdata}"
LIMITS_FILE=/etc/security/limits.d/90-sas.conf

fail=0
# expect "what" cmd args...   prints ok or FAIL and remembers a failure
expect() {
  local what="$1"; shift
  if "$@" >/dev/null 2>&1; then
    printf 'ok    %s\n' "$what"
  else
    printf 'FAIL  %s\n' "$what"
    fail=1
  fi
}

# Called indirectly through expect.
# shellcheck disable=SC2329
ge() { [ "${1:-0}" -ge "$2" ]; }
# shellcheck disable=SC2329
fqdn() { case "$(hostname -f 2>/dev/null)" in *.*) return 0 ;; *) return 1 ;; esac; }

expect "user $SAS_USER exists" id "$SAS_USER"
for d in /opt/sas "$SAS_DATA_DIR" /saswork; do
  expect "$d exists" test -d "$d"
done

nofile=$(awk -v u="$SAS_USER" '$1==u && $2=="hard" && $3=="nofile" {print $4}' "$LIMITS_FILE" 2>/dev/null | tail -1)
expect "nofile ${nofile:-unset} >= $MIN_NOFILE" ge "${nofile:-0}" "$MIN_NOFILE"

if [ "$MODE" = "host" ]; then
  mem_gb=$(awk '/MemTotal/ {printf "%d", $2/1024/1024}' /proc/meminfo)
  expect "memory ${mem_gb} GB >= $MIN_MEM_GB" ge "$mem_gb" "$MIN_MEM_GB"

  data_gb=$(df -BG --output=size "$SAS_DATA_DIR" 2>/dev/null | tail -1 | tr -dc '0-9')
  expect "$SAS_DATA_DIR ${data_gb:-0} GB >= $MIN_DATA_GB" ge "${data_gb:-0}" "$MIN_DATA_GB"

  expect "hostname is fully qualified" fqdn
fi

exit "$fail"
