#!/bin/sh
# Run by gluetun when Proton VPN assigns a port: tell Transmission to listen on it.
# gluetun is up before Transmission is, so keep trying in the background. If a newer port
# arrives meanwhile, the older attempt stops.
port=$1
rpc=${RPC_URL:-http://127.0.0.1:9091/transmission/rpc}
want=${STATE_FILE:-/tmp/transmission-port}
tries=${TRIES:-120}

case $port in ''|*[!0-9]*) echo "transmission-port: bad port '$port'"; exit 1;; esac
echo "$port" > "$want"

set_port() {
  # Transmission answers the first request with 409 and the session id to use.
  sid=$(wget -S -q -O /dev/null "$rpc" 2>&1 | tr -d '\r' | sed -n 's/.*X-Transmission-Session-Id: *//p' | head -n 1)
  [ -n "$sid" ] || return 1
  wget -q -O - --header "X-Transmission-Session-Id: $sid" --post-data \
    "{\"method\":\"session-set\",\"arguments\":{\"peer-port\":$port,\"peer-port-random-on-start\":false,\"port-forwarding-enabled\":false}}" \
    "$rpc" 2>/dev/null | grep -q '"result": *"success"'
}

(
  while [ "$tries" -gt 0 ] && [ "$(cat "$want")" = "$port" ]; do
    if set_port; then echo "transmission-port: Transmission now listens on $port"; exit 0; fi
    tries=$((tries - 1)); sleep "${DELAY:-5}"
  done
  [ "$(cat "$want")" = "$port" ] && echo "transmission-port: gave up setting port $port"
) > "${LOG:-/proc/1/fd/1}" 2>&1 &
