#!/system/bin/sh
# ColorOS 17 Camera 60fps Unlock (4K60 + 1080p60) - post-fs-data stage
# Requires patched payloads in $MODDIR/files (not redistributed in this repository).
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
        umount "$dst" 2>/dev/null || umount -l "$dst" 2>/dev/null || break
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
