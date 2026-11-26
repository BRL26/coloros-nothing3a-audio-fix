#!/usr/bin/env bash
# Build and install the ColorOS 17 / Nothing Phone (3a) audio fix module.
# Run from a PC with the phone connected via ADB (root adbd / SukiSU).
set -euo pipefail

MODULE_DIR="$(cd "$(dirname "$0")" && pwd)"
MODULE_ID="coloros-nothing3a-audio-fix"
ZIP="/tmp/${MODULE_ID}.zip"

echo "========================================="
echo "ColorOS 17 Nothing Phone 3a - audio fix"
echo "========================================="

if ! adb get-state >/dev/null 2>&1; then
    echo "ERROR: no ADB device connected" >&2
    exit 1
fi
if ! adb shell "which ksud" >/dev/null 2>&1; then
    echo "ERROR: ksud not found on device (install SukiSU/KernelSU first)" >&2
    exit 1
fi

echo "[1/4] Building $ZIP"
rm -f "$ZIP"
python3 - "$MODULE_DIR" "$ZIP" <<'PY'
import os, sys, zipfile
root, out = sys.argv[1], sys.argv[2]
entries = ["module.prop", "sepolicy.rule", "post-fs-data.sh", "service.sh",
           "flash_dtbo.sh", "README.md", "dtbo", "scripts", "system"]
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as zf:
    for entry in entries:
        path = os.path.join(root, entry)
        if os.path.isdir(path):
            for base, _, files in os.walk(path):
                for name in files:
                    full = os.path.join(base, name)
                    zf.write(full, os.path.relpath(full, root))
        else:
            zf.write(path, entry)
PY

echo "[2/4] Pushing to device"
adb push "$ZIP" /data/local/tmp/audio-fix.zip >/dev/null

echo "[3/4] Installing with ksud"
adb shell "ksud module install /data/local/tmp/audio-fix.zip"

echo "[4/4] Done"
echo
echo "Reboot to activate the module:"
echo "  adb reboot"
echo
echo "The patched DTBO only needs flashing once (already done on this phone):"
echo "  fastboot flash dtbo $MODULE_DIR/dtbo/dtbo.img.patched"
echo
echo "Verify after reboot:"
echo "  adb shell \"tinymix -D 0 'TFA Profile'\""
echo "  adb shell cat /data/local/tmp/audio_fix_service.log"
