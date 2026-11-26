#!/system/bin/sh
# Bind-mount the patched vendor mixer over the ROM's Powerdown_All default.
# Runs in the KernelSU post-fs-data stage, before the audio HAL starts.

MODDIR=${0%/*}
TARGET=/vendor/etc/audio/sku_volcano/mixer_paths_volcano_qrd.xml
LOG=/data/local/tmp/audio_fix_postfs.log

log() {
    echo "[audio-fix-postfs] $*" >> "$LOG"
}

# After ksud installs the module the overlay may live at either path.
for SOURCE in \
    "$MODDIR/vendor/etc/audio/sku_volcano/mixer_paths_volcano_qrd.xml" \
    "$MODDIR/system/vendor/etc/audio/sku_volcano/mixer_paths_volcano_qrd.xml"
do
    [ -f "$SOURCE" ] || continue
    chcon u:object_r:vendor_configs_file:s0 "$SOURCE" 2>/dev/null
    if mount -o bind "$SOURCE" "$TARGET" 2>/dev/null; then
        log "mounted $SOURCE -> $TARGET"
        exit 0
    fi
done

log "FAILED to bind-mount patched mixer for $TARGET"
