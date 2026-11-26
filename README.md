# ColorOS 17 / Nothing Phone (3a) — persistent audio fix

KernelSU/SukiSU module + patched DTBO for the ColorOS 17 port on the Nothing Phone (3a) (`A059`, Cliffs/SM7675 platform).

## Why audio kept dying

The first version of this fix set the TFA98xx amplifier to the `speaker` profile with `tinymix`. That worked immediately, but the vendor audio HAL re-applies its default mixer controls whenever an audio use case closes/restarts. The default in

`/vendor/etc/audio/sku_volcano/mixer_paths_volcano_qrd.xml`

is:

```xml
<ctl name="TFA Profile" value="Powerdown_All"/>
```

so the amplifier went back to `Powerdown_All` and sound disappeared again.

There was a second, separate cause of the "it works / it's gone" behaviour: the paired CMF Buds 2a briefly become the **A2DP active device** and steal the media stream. When they disconnect, Android routes media back to the speaker. The amplifier profile was already `speaker` the whole time — the stream was just going to the buds.

## What this version does

1. **Overlay** (`system/vendor/etc/audio/sku_volcano/mixer_paths_volcano_qrd.xml`) changes the `TFA Profile` default to `speaker`. This survives audio HAL restarts, standby and reboots.
2. **`post-fs-data.sh`** bind-mounts the patched mixer over `/vendor/...` before the audio HAL starts. The KSU magic mount alone was not enough on this ROM.
3. **`service.sh`** watchdog:
   - re-applies `speaker` if anything still forces `Powerdown_All` (with `TFA_CHIP_SELECTOR=0`); it does not override `receiver` during calls;
   - pins the media output to `BUILTIN_SPEAKER` with `cmd audio set-preferred-output-device BUILTIN_SPEAKER`, then re-checks every 5s so a reconnecting Bluetooth device cannot steal the stream.
4. **`sepolicy.rule`** keeps the ADSP firmware / audio HAL SELinux exceptions.
5. **`dtbo/dtbo.img.patched`** enables the speaker and Bluetooth paths in the ATP device tree (`wsa-max-devs=2`, `wcn-bt=1`). This must be flashed once via fastboot.

### Using Bluetooth media audio

The speaker pin is deliberate, since it fixes the random cut-outs. If you intentionally want music to go to Bluetooth again, create this flag file and reboot (or just wait up to 5s for the watchdog to notice):

```bash
adb shell touch /data/local/tmp/audio_fix_allow_bt
```

Delete it to pin the speaker again:

```bash
adb shell rm /data/local/tmp/audio_fix_allow_bt
```

Bluetooth **calls** (HFP) are unaffected.

## Install

Requires SukiSU Nova / KernelSU with ADB root and the phone connected.

```bash
cd /home/brl/Projects/ColorOS17-Nothing3a-v3/kernel_su_audio_fix
./install.sh
```

The installer builds a module zip and installs it with `ksud module install`. Then:

```bash
adb reboot bootloader
fastboot flash dtbo dtbo/dtbo.img.patched
fastboot reboot
```

After reboot, verify:

```bash
adb shell "tinymix -D 0 'TFA Profile'"
# expect: TFA Profile: speaker receiver MMI_Speaker >speaker
adb shell "cmd audio get-preferred-output-device"
# expect: BUILTIN_SPEAKER
adb shell "cmd audio get-current-output-device"
# expect: BUILTIN_SPEAKER
adb shell "ksud module list"
adb shell "cat /data/local/tmp/audio_fix_service.log"
```

To re-generate the patched DTBO from the ROM's original `dtbo.img`, see `scripts/fix_audio_dtbo.py`.

## Uninstall

```bash
adb shell "ksud module uninstall coloros-nothing3a-audio-fix"
adb reboot
```

To restore the original DTBO:

```bash
adb reboot bootloader
fastboot flash dtbo /home/brl/Projects/ColorOS17-Nothing3a-v3/images/dtbo.img.backup
fastboot reboot
```
