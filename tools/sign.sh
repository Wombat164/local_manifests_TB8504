#!/bin/sh
# Sign a TB-8504F target-files zip with your own keys and make a flashable OTA package.
#   tools/sign.sh TARGET_FILES.zip OTATOOLS.zip KEYDIR OUTDIR
# KEYDIR as made by tools/make-keys.sh (KEYDIR/release, KEYDIR/apex). Needs Java 17, Python 3.11 (the otatools
# zipapps carry Python 3.11 bytecode), zip and unzip: Debian 12 works, see docs/BUILD.md for a container.
# Writes OUTDIR/signed-target_files.zip and OUTDIR/lineage-21.0-TB8504-signed.zip, and prints their SHA-256.
set -eu
TF=$(realpath "$1"); OTA=$(realpath "$2"); KEYS=$(realpath "$3"); OUT=$(realpath "$4")
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
mkdir -p "$OUT"
(cd "$W" && mkdir ota && cd ota && unzip -q "$OTA")
export PATH="$W/ota/bin:$PATH"

# 1. Key copies the tools may chmod while zipping them.
cp -r "$KEYS" "$W/k"; chmod -R go-rwx "$W/k"

# 2. A copy of the target files with two META/misc_info.txt changes:
#    - avb_avbtool: this device predates AVB, so the build records no avbtool, but APEX re-signing needs it.
#    - extra_recovery_keys removed: it names a LineageOS key by source path only; recovery should accept only
#      packages signed with your release key.
cp "$TF" "$W/in.zip"
(cd "$W" && unzip -q -o in.zip META/misc_info.txt \
  && { grep -q '^avb_avbtool=' META/misc_info.txt || echo 'avb_avbtool=avbtool' >> META/misc_info.txt; } \
  && sed -i '/^extra_recovery_keys=/d' META/misc_info.txt && zip -q in.zip META/misc_info.txt)

# 3. Extra key mappings:
#    - every APEX to its own key (container) and .pem (payload);
#    - APKs certified with a source-tree key (most sit inside APEXes) to the release key, as LineageOS documents.
EXTRA=""
for k in "$W"/k/apex/*.pk8; do
  n=$(basename "$k" .pk8)
  EXTRA="$EXTRA --extra_apks $n.apex=$W/k/apex/$n --extra_apex_payload_key $n.apex=$W/k/apex/$n.pem"
done
for a in $(unzip -p "$TF" META/apkcerts.txt | grep -v -e 'partition="data"' -e 'certificate="build/make/target/product/security/' \
             -e 'certificate="vendor/lineage/' -e 'PRESIGNED' -e 'EXTERNAL' | sed -n 's/^name="\([^"]*\.apk\)".*/\1/p' | sort -u); do
  EXTRA="$EXTRA --extra_apks $a=$W/k/release/releasekey"
done

# 4. Some prebuilt APKs declare no minSdkVersion (Android then assumes 1); the stock tool stops on them. Run the
#    shipped zipapp with that fallback applied at runtime.
cat > "$W/sign_wrap.py" <<PY
import runpy, sys
sys.path.insert(0, "$W/ota/bin/sign_target_files_apks")
import common
_orig = common.GetMinSdkVersion
def _min_sdk(apk_name):
    try:
        return _orig(apk_name)
    except common.ExternalError as e:
        if "No minSdkVersion" not in str(e):
            raise
        print("  %s declares no minSdkVersion; using 1" % apk_name)
        return "1"
common.GetMinSdkVersion = _min_sdk
sys.argv[0] = "sign_target_files_apks"
runpy.run_module("sign_target_files_apks", run_name="__main__", alter_sys=True)
PY
# shellcheck disable=SC2086
python3 "$W/sign_wrap.py" -p "$W/ota" -o -d "$W/k/release" $EXTRA "$W/in.zip" "$OUT/signed-target_files.zip"

# 5. The OTA package, signed with the release key.
ota_from_target_files -p "$W/ota" -k "$W/k/release/releasekey" --block "$OUT/signed-target_files.zip" "$OUT/lineage-21.0-TB8504-signed.zip"
sha256sum "$OUT/lineage-21.0-TB8504-signed.zip" "$OUT/signed-target_files.zip"
