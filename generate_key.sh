#!/usr/bin/env bash
# Generate the RSA key pair used to sign (private) and verify (public) JWTs.
# Idempotent: existing keys are never overwritten.
#
# Usage:  ./generate_key.sh            # keys in secrets/jwt/
#         KEY_BITS=4096 ./generate_key.sh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KEY_DIR="${KEY_DIR:-$ROOT_DIR/secrets/jwt}"
PRIVATE_KEY="$KEY_DIR/private.pem"
PUBLIC_KEY="$KEY_DIR/public.pem"
KEY_BITS="${KEY_BITS:-2048}"

command -v openssl >/dev/null 2>&1 || { echo "error: openssl is not installed" >&2; exit 1; }

mkdir -p "$KEY_DIR"
chmod 700 "$KEY_DIR"

if [[ -f "$PRIVATE_KEY" && -f "$PUBLIC_KEY" ]]; then
    echo "JWT keys already exist in $KEY_DIR - nothing to do."
    exit 0
fi

if [[ -f "$PRIVATE_KEY" ]]; then
    # Private key is the source of truth, so the public key can be re-derived.
    echo "Public key missing - deriving it from the existing private key."
    openssl rsa -in "$PRIVATE_KEY" -pubout -out "$PUBLIC_KEY" 2>/dev/null
    chmod 644 "$PUBLIC_KEY"
    echo "Created $PUBLIC_KEY"
    exit 0
fi

if [[ -f "$PUBLIC_KEY" ]]; then
    # A public key alone cannot be turned back into a private key, and
    # generating a new pair would silently replace the key tokens were verified with.
    echo "error: $PUBLIC_KEY exists but $PRIVATE_KEY does not." >&2
    echo "       Restore the private key, or delete the public key to start fresh." >&2
    exit 1
fi

echo "Generating ${KEY_BITS}-bit RSA key pair in $KEY_DIR ..."
openssl genpkey -algorithm RSA -pkeyopt "rsa_keygen_bits:${KEY_BITS}" -out "$PRIVATE_KEY" 2>/dev/null
chmod 600 "$PRIVATE_KEY"
openssl rsa -in "$PRIVATE_KEY" -pubout -out "$PUBLIC_KEY" 2>/dev/null
chmod 644 "$PUBLIC_KEY"

echo "Created:"
echo "  $PRIVATE_KEY  (keep secret, never commit)"
echo "  $PUBLIC_KEY"
