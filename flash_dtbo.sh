#!/system/bin/sh
# Flash patched DTBO to enable speakers and Bluetooth audio on Nothing Phone 3a
# Run from ADB root or KSU shell: sh /data/adb/modules/coloros-nothing3a-audio-fix/flash_dtbo.sh

MODDIR=${0%/*}
DTBO_PATCHED="$MODDIR/dtbo/dtbo.img.patched"

log() {
    echo "[FlashDTBO] $*" | tee -a /data/local/tmp/dtbo_flash.log
}

if [ ! -f "$DTBO_PATCHED" ]; then
    log "ERROR: Patched DTBO not found at $DTBO_PATCHED"
    exit 1
fi

log "Flashing patched DTBO (enables speakers + BT audio)..."
log "This requires unlocked bootloader and fastboot mode."

# Check if in fastboot mode
if [ -f /sys/firmware/devicetree/base/compatible ]; then
    # We're in Android, need to reboot to fastboot
    log "Rebooting to fastboot mode..."
    reboot bootloader
    exit 0
fi

# If we reach here, we might be in fastboot (run from PC via adb shell)
# But typically this is run from PC with: fastboot flash dtbo <file>

log "Run from PC with:"
log "  adb reboot bootloader"
log "  fastboot flash dtbo $DTBO_PATCHED"
log "  fastboot reboot"