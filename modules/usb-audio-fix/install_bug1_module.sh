#!/system/bin/sh
set -e
MOD=/data/adb/modules/coloros_usb_audio_fix
BK_MOD="$MOD/backup"
BK_SD=/sdcard/Documents/backup/coloros_usb_audio_fix
STAGE=/data/local/tmp/bug1_stage

mkdir -p "$MOD/files" "$BK_MOD" "$BK_SD"

echo "=== 1. BACKUP ORIGINAL /vendor XMLS (via private unshare -m) ==="
if command -v unshare >/dev/null 2>&1; then
    unshare -m sh -c '
        mount --make-rprivate / 2>/dev/null || mount -o remount,rprivate / 2>/dev/null || true
        umount -l /vendor/etc/audio_policy_configuration.xml 2>/dev/null || true
        umount -l /vendor/etc/usb_audio_policy_configuration.xml 2>/dev/null || true
        cp -f /vendor/etc/audio_policy_configuration.xml "'"$BK_MOD"'/audio_policy_configuration.xml.orig"
        cp -f /vendor/etc/usb_audio_policy_configuration.xml "'"$BK_MOD"'/usb_audio_policy_configuration.xml.orig"
    '
else
    echo "UNSHARE_MISSING"
    exit 1
fi

cp -f "$BK_MOD/audio_policy_configuration.xml.orig" "$BK_SD/audio_policy_configuration.xml.orig"
cp -f "$BK_MOD/usb_audio_policy_configuration.xml.orig" "$BK_SD/usb_audio_policy_configuration.xml.orig"

echo "=== 2. INSTALL MODULE METADATA & SCRIPTS ==="
cp -f "$STAGE/module.prop" "$MOD/module.prop"
cp -f "$STAGE/post-fs-data.sh" "$MOD/post-fs-data.sh"
cp -f "$STAGE/rollback_usb_audio_fix.sh" "$MOD/rollback_usb_audio_fix.sh"
rm -f "$MOD/disable"
rm -rf "$STAGE"

chown 0:0 "$MOD/module.prop" "$MOD/post-fs-data.sh" "$MOD/rollback_usb_audio_fix.sh"
chmod 644 "$MOD/module.prop"
chmod 755 "$MOD/post-fs-data.sh" "$MOD/rollback_usb_audio_fix.sh"
chown 0:0 "$MOD/files/"*.xml
chmod 644 "$MOD/files/"*.xml
chcon u:object_r:vendor_configs_file:s0 "$MOD/files/"*.xml

# Generate SHA256SUMS for backups on both module & sdcard
(cd "$BK_MOD" && sha256sum audio_policy_configuration.xml.orig usb_audio_policy_configuration.xml.orig > SHA256SUMS.txt)
cp -f "$BK_MOD/SHA256SUMS.txt" "$BK_SD/SHA256SUMS.txt"
cp -f "$MOD/files/audio_policy_configuration.xml" "$BK_SD/audio_policy_configuration.xml.patched"
cp -f "$MOD/files/usb_audio_policy_configuration.xml" "$BK_SD/usb_audio_policy_configuration.xml.patched"
cp -f "$MOD/rollback_usb_audio_fix.sh" "$BK_SD/rollback_usb_audio_fix.sh"

echo "=== 3. VERIFY BACKUP SHA256 ==="
(cd "$BK_SD" && sha256sum -c SHA256SUMS.txt)
echo "PATCHED_SHA256:"
(cd "$MOD/files" && sha256sum audio_policy_configuration.xml usb_audio_policy_configuration.xml)

echo "=== 4. TEST RUN post-fs-data.sh ==="
sh "$MOD/post-fs-data.sh"

echo "=== 5. VERIFY BASELINE & NO MOUNT-STACK ==="
MOD60=$(grep -c coloros_camera_60fps_fix /proc/self/mountinfo)
AUDIO=$(grep -c coloros_camera_audio_fix /proc/self/mountinfo)
USB_M=$(grep -c coloros_usb_audio_fix /proc/self/mountinfo)
CNT_MAIN=$(grep -c " /vendor/etc/audio_policy_configuration.xml " /proc/self/mountinfo)
CNT_USB=$(grep -c " /vendor/etc/usb_audio_policy_configuration.xml " /proc/self/mountinfo)
echo "MOD60=$MOD60 AUDIO=$AUDIO USB_M=$USB_M CNT_MAIN=$CNT_MAIN CNT_USB=$CNT_USB"

PID1=$(pidof audioserver)
sleep 3
PID2=$(pidof audioserver)
HAL_PID=$(pidof android.hardware.audio.service)
echo "PID1=$PID1 PID2=$PID2 HAL_PID=$HAL_PID"

echo "=== 6. VERIFY dumpsys media.audio_policy (USB) ==="
dumpsys media.audio_policy | grep -iE 'USB_DEVICE|USB_HEADSET|USB Host Out' | head -n 12
echo "=== LOG TAIL ==="
tail -n 6 /data/local/tmp/coloros_usb_audio_fix.log
echo "ALL_DONE_OK"
