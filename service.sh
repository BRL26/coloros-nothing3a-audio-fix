#!/system/bin/sh
# ColorOS 17 Nothing Phone 3a - Audio Fix watchdog
# Started by KernelSU/SukiSU at boot (service.sh stage).
#
# The vendor mixer file defaults "TFA Profile" to "speaker", so this is
# mainly a safety net. It also keeps media audio pinned to the phone speaker:
# the paired CMF Buds 2a briefly become the A2DP active device and steal the
# media stream, which made the speaker cut in and out.

LOG=/data/local/tmp/audio_fix_service.log
# Create this file on the device to allow Bluetooth media audio again.
ALLOW_BT=/data/local/tmp/audio_fix_allow_bt

log() {
    echo "[audio-fix $(date '+%H:%M:%S')] $*" >> "$LOG"
    # Keep the log from growing forever on long uptimes.
    if [ "$(wc -l < "$LOG" 2>/dev/null || echo 0)" -gt 500 ]; then
        tail -n 250 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
    fi
}

tfa_profile() {
    tinymix -D 0 'TFA Profile' 2>/dev/null | sed -n 's/.*>\([^ ]*\).*/\1/p'
}

preferred_output() {
    cmd audio get-preferred-output-device 2>/dev/null
}

apply_speaker() {
    tinymix -D 0 'TFA_CHIP_SELECTOR' 0 >/dev/null 2>&1
    tinymix -D 0 'TFA Profile' 'speaker' >/dev/null 2>&1
    log "TFA was '$(tfa_profile)': re-applied speaker profile"
}

force_speaker_route() {
    [ -f "$ALLOW_BT" ] && return 0
    RESULT=$(cmd audio set-preferred-output-device BUILTIN_SPEAKER 2>&1)
    case "$RESULT" in
        *successfully*|*already*) log "media output pinned to BUILTIN_SPEAKER" ;;
        *) log "set-preferred-output-device: $RESULT" ;;
    esac
}

# Give the audio HAL, TFA98xx driver and AudioService time to come up.
sleep 15
log "watchdog started (profile=$(tfa_profile), pref=$(preferred_output))"
force_speaker_route

while true; do
    case "$(tfa_profile)" in
        Powerdown_All|'') apply_speaker ;;
    esac

    if [ ! -f "$ALLOW_BT" ]; then
        case "$(preferred_output)" in
            BUILTIN_SPEAKER) ;;
            '') ;; # AudioService not ready / command unavailable
            *) log "preferred output was '$(preferred_output)': re-pinning speaker"
               force_speaker_route ;;
        esac
    fi

    sleep 5
done
