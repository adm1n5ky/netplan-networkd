#!/bin/bash
# ~/make-he-tunnel.sh — генератор ~/netplan-tunnelbroker.yaml
set -euo pipefail

OUT="$HOME/netplan-tunnelbroker.yaml"

DETECTED_IPV4="$(curl -4 -s --max-time 5 https://ifconfig.co 2>/dev/null || true)"
[ -z "$DETECTED_IPV4" ] && DETECTED_IPV4="$(curl -4 -s --max-time 5 https://api.ipify.org 2>/dev/null || true)"
[ -z "$DETECTED_IPV4" ] && DETECTED_IPV4="(не определено)"

strip_mask() { echo "${1%%/*}"; }

ensure_mask() {
    local addr="$1" mask="$2"
    [[ "$addr" == */* ]] && echo "$addr" || echo "${addr}/${mask}"
}

prefix_of() {
    local a
    a="$(strip_mask "$1")"
    while [[ "$a" == *: ]]; do a="${a%:}"; done
    if [[ "$a" == *:* ]]; then
        a="${a%:*}"
    fi
    while [[ "$a" == *: ]]; do a="${a%:}"; done
    echo "$a"
}

derive_client_ipv6() { echo "$(prefix_of "$1")::2"; }
derive_gateway()     { echo "$(prefix_of "$1")::1"; }

echo "=============================================="
echo "  Генератор конфига туннеля Hurricane Electric"
echo "=============================================="
echo

read -rp "1. Server IPv4 Address: " SERVER_IPV4
while [ -z "$SERVER_IPV4" ]; do
    read -rp "   Server IPv4 не может быть пустым. Введите: " SERVER_IPV4
done

read -rp "2. Server IPv6 Address: " SERVER_IPV6
while [ -z "$SERVER_IPV6" ]; do
    read -rp "   Server IPv6 не может быть пустым. Введите: " SERVER_IPV6
done
SERVER_IPV6="$(ensure_mask "$SERVER_IPV6" 64)"

echo "   Определён внешний IPv4: $DETECTED_IPV4"
read -rp "3. Client IPv4 Address [$DETECTED_IPV4]: " CLIENT_IPV4
CLIENT_IPV4="${CLIENT_IPV4:-$DETECTED_IPV4}"
while [ "$CLIENT_IPV4" = "(не определено)" ] || [ -z "$CLIENT_IPV4" ]; do
    read -rp "   Введите Client IPv4 вручную: " CLIENT_IPV4
done

DEFAULT_CLIENT_IPV6="$(derive_client_ipv6 "$SERVER_IPV6")"
echo "   Предлагаемый Client IPv6: ${DEFAULT_CLIENT_IPV6}/64"
read -rp "4. Client IPv6 Address [${DEFAULT_CLIENT_IPV6}/64]: " CLIENT_IPV6
CLIENT_IPV6="${CLIENT_IPV6:-$DEFAULT_CLIENT_IPV6}"
CLIENT_IPV6="$(ensure_mask "$CLIENT_IPV6" 64)"

echo
echo "Введите Routed-префиксы (можно пропустить, нажав Enter):"
read -rp "Routed /64: " ROUTED_64
read -rp "Routed /48: " ROUTED_48

TUN_NAME="he-ipv6"
TABLE_ID=41
GATEWAY="$(derive_gateway "$SERVER_IPV6")"

ADDRESSES="        - \"${CLIENT_IPV6}\""

CLIENT_IPV6_NOMASK="$(strip_mask "$CLIENT_IPV6")"
POLICY="        - from: \"${CLIENT_IPV6_NOMASK}\"
          table: ${TABLE_ID}"

if [ -n "$ROUTED_64" ]; then
    ROUTED_64="$(ensure_mask "$ROUTED_64" 64)"
    POLICY="${POLICY}
        - from: \"${ROUTED_64}\"
          table: ${TABLE_ID}"
fi
if [ -n "$ROUTED_48" ]; then
    ROUTED_48="$(ensure_mask "$ROUTED_48" 48)"
    POLICY="${POLICY}
        - from: \"${ROUTED_48}\"
          table: ${TABLE_ID}"
fi

cat > "$OUT" <<EOF
network:
  version: 2
  renderer: networkd
  tunnels:
    ${TUN_NAME}:
      mode: sit
      remote: ${SERVER_IPV4}
      local: ${CLIENT_IPV4}
      ttl: 255
      addresses:
${ADDRESSES}
      routes:
        - to: default
          via: "${GATEWAY}"
          table: ${TABLE_ID}
      routing-policy:
${POLICY}
EOF

chmod 600 "$OUT"

echo
echo "┌────────────────────────────────────────────────────────────┐"
echo "│  Файл создан: $OUT"
echo "├────────────────────────────────────────────────────────────┤"
printf "│  %-58s │\n" "Server IPv4 : $SERVER_IPV4"
printf "│  %-58s │\n" "Server IPv6 : $SERVER_IPV6"
printf "│  %-58s │\n" "Client IPv4 : $CLIENT_IPV4"
printf "│  %-58s │\n" "Client IPv6 : $CLIENT_IPV6"
[ -n "$ROUTED_64" ] && printf "│  %-58s │\n" "Routed /64  : $ROUTED_64"
[ -n "$ROUTED_48" ] && printf "│  %-58s │\n" "Routed /48  : $ROUTED_48"
printf "│  %-58s │\n" "Gateway     : $GATEWAY"
printf "│  %-58s │\n" "Table       : $TABLE_ID"
printf "│  %-58s │\n" "TTL         : 255"
echo "└────────────────────────────────────────────────────────────┘"
echo
echo "Содержимое файла:"
echo "------------------------------------------------------------"
cat "$OUT"
echo "------------------------------------------------------------"
echo
echo "Применить:  netplan try --timeout 60"
