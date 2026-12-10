#!/usr/bin/env bash
# Prints the state the host prep is supposed to produce, in a form two tools can be diffed on.
#   parity.sh dump
set -eu
SAS_USER="${SAS_USER:-sas}"

getent group "$SAS_USER"  | cut -d: -f1,3
getent passwd "$SAS_USER" | cut -d: -f1,3,4,6,7
for d in /opt/sas /sasdata /saswork; do
  stat -c '%n %U:%G %a %F' "$d"
done
stat -c '%n %U:%G %a' /etc/security/limits.d/90-sas.conf
grep -v '^#' /etc/security/limits.d/90-sas.conf
