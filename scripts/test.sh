#!/usr/bin/env bash
# Needs Docker. Applies the Ansible role to a Rocky Linux 9 container twice and checks the second run
# changes nothing, runs the preflight (pass and fail cases), then does the same with Puppet and
# diffs the resulting host state.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

echo "== ansible: converge twice =="
docker build -q -f tests/Dockerfile.ansible -t sas-fleet-ansible . >/dev/null
docker run --rm -e PREFLIGHT_MODE=image -e ANSIBLE_CONFIG=/repo/ansible/ansible.cfg \
  sas-fleet-ansible bash -c '
    set -e
    cd /repo/ansible
    ansible-playbook playbooks/site.yml -i localhost, -c local > /tmp/first.log 2>&1 || { cat /tmp/first.log; exit 1; }
    out=$(ansible-playbook playbooks/site.yml -i localhost, -c local 2>&1)
    echo "$out" | grep -E "ok=[0-9]+" 
    echo "$out" | grep -Eq "changed=0 .*failed=0" || { echo "FAIL: second run changed something"; exit 1; }
    echo "== preflight passes on the built host =="
    /repo/scripts/sas-preflight.sh
    echo "== preflight fails when a limit is too low =="
    if MIN_NOFILE=999999 /repo/scripts/sas-preflight.sh >/dev/null; then echo "FAIL: expected a failure"; exit 1; fi
    echo "failed as expected"
    echo "== sas-health: three listeners up, then one stopped =="
    for p in 18561 18581 18591; do python3 -m http.server "$p" --bind 127.0.0.1 >/dev/null 2>&1 & echo $! > /tmp/pid.$p; done
    sleep 1
    SAS_SERVICES="metadata:18561 spawner:18581 workspace:18591" /repo/scripts/sas-health.sh
    kill "$(cat /tmp/pid.18561)" 2>/dev/null; sleep 1
    if SAS_SERVICES="metadata:18561 spawner:18581 workspace:18591" /repo/scripts/sas-health.sh; then echo "FAIL: expected a failure"; exit 1; fi
    if /repo/scripts/sas-health.sh 2>/dev/null; then echo "FAIL: expected exit 2"; exit 1; else [ $? = 2 ] || { echo "FAIL: wrong exit code"; exit 1; }; fi
    kill "$(cat /tmp/pid.18581)" "$(cat /tmp/pid.18591)"
    echo "@@STATE"
    /repo/scripts/parity.sh dump
  ' > "$tmp/ansible.out"
sed '/^@@STATE$/,$d' "$tmp/ansible.out"
sed '1,/^@@STATE$/d' "$tmp/ansible.out" > "$tmp/ansible.state"
echo "== puppet: apply twice =="
docker build -q -f tests/Dockerfile.puppet -t sas-fleet-puppet . >/dev/null
docker run --rm --entrypoint bash sas-fleet-puppet -c '
  set -u
  cd /repo
  run() { puppet apply --modulepath puppet/modules -e "include sas_host_prep" --detailed-exitcodes >/dev/null 2>&1; echo $?; }
  first=$(run); second=$(run)
  echo "first run exit $first (2 = changes), second run exit $second (0 = no changes)" > /dev/stderr
  [ "$second" = 0 ] || { echo "FAIL: second puppet run changed something" > /dev/stderr; exit 1; }
  scripts/parity.sh dump
' > "$tmp/puppet.state" 
echo "== parity: ansible vs puppet =="
[ -s "$tmp/ansible.state" ] && [ -s "$tmp/puppet.state" ] || { echo "FAIL: empty state dump"; exit 1; }
diff "$tmp/ansible.state" "$tmp/puppet.state" && echo "same state"
