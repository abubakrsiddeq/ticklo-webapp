#!/usr/bin/env bash
# Creates the Android upload key for Google Play (once) and app/android/key.properties.
#
#   cd app && ./scripts/create-upload-key.sh
#
# The keystore is created OUTSIDE the repo (~/keys/ticklo-upload.jks). key.properties is
# git-ignored. Keep a backup of BOTH files and the password somewhere safe (password manager +
# an offline copy). With Play App Signing, Google keeps the real app key; if this upload key is
# lost, Google can reset it, but it takes days. Never commit, email or share these files.
set -euo pipefail

KEY_DIR="${HOME}/keys"
KEYSTORE="${KEY_DIR}/ticklo-upload.jks"
PROPS="$(cd "$(dirname "$0")/.." && pwd)/android/key.properties"

if [[ -f "$KEYSTORE" ]]; then
  echo "A keystore already exists at $KEYSTORE. Not overwriting it."
  exit 1
fi
command -v keytool >/dev/null || { echo "keytool not found (it comes with Java / Android Studio)."; exit 1; }

mkdir -p "$KEY_DIR"
chmod 700 "$KEY_DIR"

read -r -s -p "Choose a keystore password (at least 8 characters): " PASS; echo
read -r -s -p "Type it again: " PASS2; echo
[[ "$PASS" == "$PASS2" ]] || { echo "The passwords do not match."; exit 1; }
[[ ${#PASS} -ge 8 ]] || { echo "Use at least 8 characters."; exit 1; }

# Same password for the store and the key (PKCS12 keystores use one password).
keytool -genkeypair -v \
  -keystore "$KEYSTORE" -storetype PKCS12 \
  -keyalg RSA -keysize 4096 -validity 10000 \
  -alias upload \
  -storepass "$PASS" -keypass "$PASS" \
  -dname "CN=BKR Tech Solutions, O=BKR Tech Solutions (SMC-Private) Limited, L=Islamabad, C=PK"
chmod 600 "$KEYSTORE"

umask 077
cat > "$PROPS" <<EOF
storePassword=$PASS
keyPassword=$PASS
keyAlias=upload
storeFile=$KEYSTORE
EOF

echo
echo "Done."
echo "  Keystore:       $KEYSTORE"
echo "  key.properties: $PROPS (git-ignored)"
echo "Back up both and the password now. Then build: see app/store/README.md."
