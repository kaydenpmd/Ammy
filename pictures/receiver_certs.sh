#!/bin/bash
# Makes the receiver's certificates in DIR: a certificate authority, which the simulator trusts as a root, and server.pem for HOST from it. Both are valid from the start of 2026 until 30 days from now, so server.pem holds today and on April 1, 2026, the date pictures/demo_clock.sh moves the clock to while an iPad's picture is taken. Apple's platforms take no server certificate valid for more than 825 days, which this one reaches in March 2028, and then the script stops with an error.
#
# Usage: receiver_certs.sh DIR HOST
set -euo pipefail
OPENSSL="$(brew --prefix openssl@3 2>/dev/null || true)/bin/openssl"
[ -x "$OPENSSL" ] || { brew install openssl@3 > /dev/null; OPENSSL="$(brew --prefix openssl@3)/bin/openssl"; }
# -not_before and -not_after came in OpenSSL 3.4.
"$OPENSSL" version
mkdir -p "$1"
cd "$1"
FROM=20260101000000Z
END=$(date -u -v+30d +%s)
UNTIL=$(date -u -r "$END" +%Y%m%d%H%M%SZ)
DAYS=$(( (END - $(date -u -j -f %Y%m%d%H%M%SZ "$FROM" +%s)) / 86400 ))
if [ "$DAYS" -gt 825 ]; then
  echo "::error::A certificate from $FROM to $UNTIL would be valid for $DAYS days, and Apple's platforms take no more than 825. The receiver needs a certificate for today and another for April 1, 2026."
  exit 1
fi
"$OPENSSL" req -x509 -newkey rsa:2048 -nodes -sha256 -keyout ca.key -out ca.pem \
  -not_before "$FROM" -not_after "$UNTIL" \
  -subj "/CN=Ammy listing pictures CA" \
  -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign"
printf '%s\n' "basicConstraints=CA:FALSE" "keyUsage=critical,digitalSignature,keyEncipherment" "extendedKeyUsage=serverAuth" "subjectAltName=DNS:$2" > server.ext
"$OPENSSL" req -newkey rsa:2048 -nodes -sha256 -keyout server.key -out server.csr -subj "/CN=$2"
"$OPENSSL" x509 -req -in server.csr -CA ca.pem -CAkey ca.key -CAcreateserial -sha256 -not_before "$FROM" -not_after "$UNTIL" -extfile server.ext -out server.pem
echo "server.pem: $("$OPENSSL" x509 -in server.pem -noout -startdate -enddate | tr '\n' ' ')"
