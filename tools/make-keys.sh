#!/bin/sh
# Make the release keys for signing a build: the LineageOS APK set and one key per APEX in the build.
#   tools/make-keys.sh TARGET_FILES.zip OUTDIR
# Writes OUTDIR/release (NAME.pk8 + NAME.x509.pem, RSA-2048) and OUTDIR/apex (NAME.pk8 + NAME.x509.pem + NAME.pem,
# RSA-4096; the .pem signs the APEX payload). Needs openssl and unzip.
# Certificates end up in every signed APK and in the ROM: keep SUBJECT free of names, places and projects.
# Keep OUTDIR safe and backed up: every later update must be signed with the same keys, or the device needs a wipe.
set -eu
TF=$1; OUT=$2; SUBJECT=${SUBJECT:-/CN=Android release}
[ -e "$OUT" ] && { echo "$OUT exists; refusing to overwrite keys" >&2; exit 1; }
umask 077
mkdir -p "$OUT/release" "$OUT/apex"
for n in bluetooth cyngn-app media networkstack nfc platform releasekey sdk_sandbox shared testcert testkey verity; do
  openssl genrsa -f4 -out "$OUT/release/$n.tmp" 2048 2>/dev/null
  openssl req -new -x509 -sha256 -key "$OUT/release/$n.tmp" -out "$OUT/release/$n.x509.pem" -days 10000 -subj "$SUBJECT"
  openssl pkcs8 -in "$OUT/release/$n.tmp" -topk8 -outform DER -out "$OUT/release/$n.pk8" -nocrypt
  rm -f "$OUT/release/$n.tmp"
done
# APEX names from the build itself; pre-signed ones keep their signature.
unzip -p "$TF" META/apexkeys.txt | grep -v PRESIGNED | sed -n 's/^name="\([^"]*\)\.apex".*/\1/p' | while read -r n; do
  openssl genrsa -f4 -out "$OUT/apex/$n.pem" 4096 2>/dev/null
  openssl req -new -x509 -sha256 -key "$OUT/apex/$n.pem" -out "$OUT/apex/$n.x509.pem" -days 10000 -subj "/CN=$n"
  openssl pkcs8 -in "$OUT/apex/$n.pem" -topk8 -outform DER -out "$OUT/apex/$n.pk8" -nocrypt
done
echo "$(ls "$OUT/release"/*.pk8 | wc -l) release keys, $(ls "$OUT/apex"/*.pk8 | wc -l) APEX keys in $OUT"
for c in "$OUT"/release/releasekey.x509.pem "$OUT"/release/platform.x509.pem; do
  printf '%-12s %s\n' "$(basename "$c" .x509.pem)" "$(openssl x509 -in "$c" -noout -fingerprint -sha256 | cut -d= -f2)"
done
