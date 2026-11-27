#!/usr/bin/env bash
# Pretty status table for the given stacks: scripts/ps.sh immich caddy ...
set -u
# Colour only on a terminal (or when FORCE_COLOR=1); NO_COLOR disables it.
color=0
if [ -z "${NO_COLOR:-}" ] && { [ -t 1 ] || [ -n "${FORCE_COLOR:-}" ]; }; then color=1; fi
cd "$(dirname "$0")/.."

for s in "$@"; do
  docker compose --project-directory "$s" -f "$s/compose.yml" ps -a \
    --format '{{.Service}}|{{.State}}|{{.Health}}|{{.Status}}|{{.Ports}}' 2>/dev/null |
    sed "s|^|$s|;s|^$s|$s\||" 
done |
awk -F'|' -v tty="$color" '
function c(code, s) { return tty ? "\033[" code "m" s "\033[0m" : s }
{ n++; st[n]=$1; sv[n]=$2; state[n]=$3; h[n]=$4; up[n]=$5; p[n]=$6
  if (length($1)>w1) w1=length($1); if (length($2)>w2) w2=length($2)
  total++ }
END {
  if (!n) { print "No containers found."; exit }
  printf "%s\n", c("1;4", sprintf("%-*s  %-*s  %-9s  %-9s  %-26s  %s", w1,"STACK", w2,"SERVICE", "STATE","HEALTH","UPTIME","PORTS"))
  for (i=1;i<=n;i++) {
    col = (state[i]=="running") ? 32 : (state[i]=="restarting"||state[i]=="paused") ? 33 : 31
    if (state[i]=="running" && (h[i]=="unhealthy"||h[i]=="starting")) col = (h[i]=="starting") ? 33 : 31
    hc = (h[i]=="healthy") ? 32 : (h[i]=="starting") ? 33 : (h[i]=="unhealthy") ? 31 : 90
    ok += (col==32)
    sub(/ \((healthy|unhealthy|health: starting)\)/, "", up[i])
    printf "%s  %s  %s  %s  %-26s  %s\n", c(36, sprintf("%-*s", w1, st[i])), sprintf("%-*s", w2, sv[i]),
      c(col, sprintf("%-9s", state[i])), c(hc, sprintf("%-9s", h[i]==""?"-":h[i])), up[i], c(90, p[i])
  }
  printf "\n%s\n", c(ok==total?32:31, ok "/" total " containers healthy/running")
}'
