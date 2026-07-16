#!/bin/bash
set -euo pipefail

IDENTITY_NAME="MacWake Local Code Signing"
KEYCHAIN="$(security default-keychain -d user | tr -d ' \"')"

identity_line="$({ security find-identity -v -p codesigning "$KEYCHAIN" | grep -F "$IDENTITY_NAME" | head -1; } || true)"
if [[ -n "$identity_line" ]]; then
    identity_hash="$(awk '{print $2}' <<<"$identity_line")"
    printf '%s|%s\n' "$identity_hash" "$IDENTITY_NAME"
    exit 0
fi

tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/macwake-signing.XXXXXX")"
cleanup() { rm -rf "$tmpdir"; }
trap cleanup EXIT
chmod 700 "$tmpdir"

passphrase="$(openssl rand -hex 32)"
cat > "$tmpdir/openssl.cnf" <<EOF
[req]
prompt = no
distinguished_name = subject
x509_extensions = extensions

[subject]
CN = $IDENTITY_NAME
O = MacWake Local

[extensions]
basicConstraints = critical,CA:TRUE
keyUsage = critical,digitalSignature,keyCertSign
extendedKeyUsage = codeSigning
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid:always
EOF

openssl req -x509 -newkey rsa:2048 -sha256 -days 3650 -nodes \
    -config "$tmpdir/openssl.cnf" \
    -keyout "$tmpdir/private-key.pem" \
    -out "$tmpdir/certificate.pem" >/dev/null 2>&1
chmod 600 "$tmpdir/private-key.pem"
openssl pkcs12 -export \
    -inkey "$tmpdir/private-key.pem" \
    -in "$tmpdir/certificate.pem" \
    -name "$IDENTITY_NAME" \
    -passout "pass:$passphrase" \
    -out "$tmpdir/identity.p12"

security import "$tmpdir/identity.p12" -k "$KEYCHAIN" -f pkcs12 \
    -P "$passphrase" -x -T /usr/bin/codesign -T /usr/bin/security >/dev/null
security add-trusted-cert -r trustRoot -p codeSign -k "$KEYCHAIN" \
    "$tmpdir/certificate.pem"

identity_line="$({ security find-identity -v -p codesigning "$KEYCHAIN" | grep -F "$IDENTITY_NAME" | head -1; } || true)"
if [[ -z "$identity_line" ]]; then
    echo "The local certificate was created, but macOS does not accept it for code signing." >&2
    exit 1
fi
identity_hash="$(awk '{print $2}' <<<"$identity_line")"
printf '%s|%s\n' "$identity_hash" "$IDENTITY_NAME"
