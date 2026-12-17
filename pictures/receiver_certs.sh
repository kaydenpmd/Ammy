#!/bin/bash
# Makes the receiver's certificates in DIR: a certificate authority, which the simulator trusts as a root, and two certificates for HOST from it. server.pem is valid from yesterday for 30 days. demo.pem is valid around April 1, 2026, the date pictures/demo_clock.sh moves the clock to, and receiver.py answers with it while the clock is there, so a connection Ammy makes during a picture still verifies. One certificate can't cover both dates for long, because Apple's platforms take no server certificate valid for more than 825 days.
#
# Usage: receiver_certs.sh DIR HOST
set -euo pipefail
OPENSSL="$(brew --prefix openssl@3 2>/dev/null || true)/bin/openssl"
[ -x "$OPENSSL" ] || { brew install openssl@3 > /dev/null; OPENSSL="$(brew --prefix openssl@3)/bin/openssl"; }
# -not_before and -not_after came in OpenSSL 3.4.
"$OPENSSL" version
mkdir -p "$1"
cd "$1"
DAY=$((24 * 60 * 60))
stamp() { python3 -c "import time; print(time.strftime('%Y%m%d%H%M%SZ', time.gmtime($1)))"; }
NOW=$(date -u +%s)
"$OPENSSL" req -x509 -newkey rsa:2048 -nodes -sha256 -keyout ca.key -out ca.pem \
  -not_before 20260101000000Z -not_after "$(stamp $((NOW + 30 * DAY)))" \
  -subj "/CN=Ammy listing pictures CA" \
  -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign"
printf '%s\n' "basicConstraints=CA:FALSE" "keyUsage=critical,digitalSignature,keyEncipherment" "extendedKeyUsage=serverAuth" "subjectAltName=DNS:$2" > server.ext
leaf() {  # NAME NOT_BEFORE NOT_AFTER
  "$OPENSSL" req -newkey rsa:2048 -nodes -sha256 -keyout "$1.key" -out "$1.csr" -subj "/CN=$HOST_NAME"
  "$OPENSSL" x509 -req -in "$1.csr" -CA ca.pem -CAkey ca.key -CAcreateserial -sha256 -not_before "$2" -not_after "$3" -extfile server.ext -out "$1.pem"
  echo "$1.pem: $("$OPENSSL" x509 -in "$1.pem" -noout -startdate -enddate | tr '\n' ' ')"
}
HOST_NAME=$2
leaf server "$(stamp $((NOW - DAY)))" "$(stamp $((NOW + 30 * DAY)))"
leaf demo 20260331000000Z 20260403000000Z
