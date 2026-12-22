#!/system/bin/sh
set -e
MODDIR=/data/adb/modules/coloros_camera_60fps_fix
F="$MODDIR/files"
B="$MODDIR/backup"

# 1. Lepas semua live-mount eksperimen agar backup mengambil file asli bersih
for p in \
  /vendor/lib64/libexynoscamera3.so \
  /odm/etc/camera/config/camera_unit_config \
  /odm/etc/camera/config/camera_unit_feature_config.protobuf \
  /product/framework/coloros-camera-donor/etc/camera/config/camera_unit_config \
  /product/framework/coloros-camera-donor/etc/camera/config/camera_unit_feature_config.protobuf; do
  while grep -q " $p " /proc/self/mountinfo 2>/dev/null; do
    umount "$p" 2>/dev/null || break
  done
done
rm -rf /data/adb/tmp_4k60 /data/local/tmp/cfgpatch

# 2. Siapkan struktur modul & backup file asli
mkdir -p "$F" "$B"
[ -f "$B/libexynoscamera3.so.orig" ] || cp /vendor/lib64/libexynoscamera3.so "$B/libexynoscamera3.so.orig"
[ -f "$B/camera_unit_config.orig" ] || cp /odm/etc/camera/config/camera_unit_config "$B/camera_unit_config.orig"
[ -f "$B/camera_unit_feature_config.protobuf.orig" ] || cp /odm/etc/camera/config/camera_unit_feature_config.protobuf "$B/camera_unit_feature_config.protobuf.orig"

# 3. Pasang payload patch (pisahkan inode odm vs product agar label SELinux persis)
mv -f /data/local/tmp/mod60_libexynoscamera3.so "$F/libexynoscamera3.so"
cp -f /data/local/tmp/mod60_camera_unit_config "$F/odm_camera_unit_config"
mv -f /data/local/tmp/mod60_camera_unit_config "$F/prod_camera_unit_config"
cp -f /data/local/tmp/mod60_camera_unit_feature_config.protobuf "$F/odm_camera_unit_feature_config.protobuf"
mv -f /data/local/tmp/mod60_camera_unit_feature_config.protobuf "$F/prod_camera_unit_feature_config.protobuf"

cat <<'EOF' > "$MODDIR/module.prop"
id=coloros_camera_60fps_fix
name=ColorOS 17 Camera 60fps Unlock (4K60 + 1080p60)
version=v1.1
versionCode=2
author=billytandi
description=Unlocks 4K 60fps and 1080p 60fps on rear_main and rear_wide (SM-G996B / Exynos 2100) via patched libexynoscamera3.so and OplusCamera config/protobuf payloads. Reversible: disable module and reboot.
EOF

cat <<'EOF' > "$MODDIR/post-fs-data.sh"
#!/system/bin/sh
# ColorOS 17 Camera 60fps Unlock (4K60 + 1080p60) - post-fs-data stage
MODDIR=${0%/*}
F="$MODDIR/files"
LOG=/data/local/tmp/coloros_camera_60fps_fix.log
exec >> "$LOG" 2>&1
echo "[$(date)] post-fs-data start boot=$(getprop sys.boot_completed) pid=$$ moddir=$MODDIR"

chmod 644 "$F"/* 2>/dev/null
chown 0:0 "$F"/* 2>/dev/null
chcon u:object_r:vendor_file:s0 "$F/libexynoscamera3.so" 2>/dev/null
chcon u:object_r:vendor_configs_file:s0 "$F/odm_camera_unit_config" "$F/odm_camera_unit_feature_config.protobuf" 2>/dev/null
chcon u:object_r:system_file:s0 "$F/prod_camera_unit_config" "$F/prod_camera_unit_feature_config.protobuf" 2>/dev/null

bind_one() {
    src="$1"
    dst="$2"
    [ -f "$src" ] || return 1
    while grep -q " $dst " /proc/self/mountinfo 2>/dev/null; do
        umount "$dst" 2>/dev/null || break
    done
    mount -o bind "$src" "$dst"
    echo "[$(date)] bind $dst rc=$?"
}

bind_one "$F/libexynoscamera3.so" /vendor/lib64/libexynoscamera3.so
bind_one "$F/odm_camera_unit_config" /odm/etc/camera/config/camera_unit_config
bind_one "$F/odm_camera_unit_feature_config.protobuf" /odm/etc/camera/config/camera_unit_feature_config.protobuf
bind_one "$F/prod_camera_unit_config" /product/framework/coloros-camera-donor/etc/camera/config/camera_unit_config
bind_one "$F/prod_camera_unit_feature_config.protobuf" /product/framework/coloros-camera-donor/etc/camera/config/camera_unit_feature_config.protobuf

killall vendor.samsung.hardware.camera.provider@4.0-service_64 cameraserver 2>/dev/null
am force-stop com.oplus.camera 2>/dev/null
sleep 2
echo "[$(date)] camera provider pid=$(pidof vendor.samsung.hardware.camera.provider@4.0-service_64)"
exit 0
EOF

chmod 644 "$MODDIR/module.prop"
chmod 755 "$MODDIR/post-fs-data.sh"
chown -R 0:0 "$MODDIR"

# 4. Uji eksekusi langsung skrip boot-nya
rm -f /data/local/tmp/coloros_camera_60fps_fix.log
sh "$MODDIR/post-fs-data.sh"

echo "=== VERIFIKASI MODUL ==="
echo "mod60=$(grep -c coloros_camera_60fps_fix /proc/self/mountinfo) audiofix=$(grep -c coloros_camera_audio_fix /proc/self/mountinfo) leftover_tmp=$(grep -cE 'cfgpatch|tmp_4k60' /proc/self/mountinfo)"
ls -iZ "$F/libexynoscamera3.so" /vendor/lib64/libexynoscamera3.so
PID=$(pidof vendor.samsung.hardware.camera.provider@4.0-service_64)
echo "PROVIDER_PID=$PID"
grep libexynoscamera3 /proc/$PID/maps 2>/dev/null | head -n 2
cat /data/local/tmp/coloros_camera_60fps_fix.log