BUG 3 VOLUME CURVE ANALYSIS - generated 2026-12-20T18:32:35

> **Catatan publikasi:** Dokumen riset asli dari workspace lab; penyebutan path `work/...` merujuk arsip dump lokal yang tidak dipublikasikan. Biner OEM (`.apk`/`.so`) tidak didistribusikan.
Artifact folder: work/bug3_volume_curve

[1] INPUT FILE INVENTORY
Expected inputs present: 18/18; missing=none
Pulled XML files parsed: 13 (0 parse errors)

[2] STREAM VOLUME INDICES (dumpsys audio)
dumpsys_audio.txt lines=1276; target streams=4
STREAM_MUSIC: min=0 max=160 step_index=1 range_steps=160 levels=161 streamVolume=117 (73.12% of range)
  Current: 1 (earpiece): 160, 2 (speaker): 117, 40000000 (default): 100 | Devices: speaker(2) | Volume Group: AUDIO_STREAM_MUSIC
STREAM_RING: min=0 max=16 step_index=1 range_steps=16 levels=17 streamVolume=14 (87.50% of range)
  Current: 1 (earpiece): 14, 2 (speaker): 14, 40000000 (default): 14 | Devices: speaker(2) | Volume Group: AUDIO_STREAM_RING
STREAM_VOICE_CALL: min=1 max=9 step_index=1 range_steps=8 levels=9 streamVolume=6 (62.50% of range)
  Current: 1 (earpiece): 6, 2 (speaker): 6, 40000000 (default): 6 | Devices: earpiece(1) | Volume Group: AUDIO_STREAM_VOICE_CALL
STREAM_NOTIFICATION: min=0 max=16 step_index=1 range_steps=16 levels=17 streamVolume=11 (68.75% of range)
  Current: 1 (earpiece): 11, 2 (speaker): 11, 40000000 (default): 11 | Devices: speaker(2) | Volume Group: AUDIO_STREAM_NOTIFICATION

[3] OPLUS / FINE / STEPLESS VOLUME INFO (dumpsys audio)
Explicit Oplus/fine/stepless/volume-curve lines in dumpsys_audio.txt: NONE
  (Check key props and [10] root-cause evidence for ro.oplus.* stepless flags)

[4] ACTIVE VOLUME CURVES (dumpsys media.audio_policy, Policy Engine dump)
dumpsys_media_audio_policy.txt lines=964; streams=14
Device-category mapping: Speaker=SPEAKER; wired headset/headphone=HEADSET; BT A2DP & USB=EXT_MEDIA (dump has no separate BT A2DP/USB category); Earpiece=EARPIECE.
AUDIO_STREAM_MUSIC (id=5, min=0, max=160, can_be_muted=True, current: 0x1(EARPIECE)=160, 0x2(SPEAKER)=117, 0x8000(USB_HEADSET)=100, 0x40000000(DEFAULT)=100)
  DEVICE_CATEGORY_SPEAKER [Speaker]: points=(1,-5800), (20,-4000), (60,-1700), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-4.25 dB (-425 mB) | @80%=-8.50 dB (-850 mB) | @70%=-12.75 dB (-1275 mB) | @50%=-22.75 dB (-2275 mB) | @20%=-40.00 dB (-4000 mB)
  DEVICE_CATEGORY_HEADSET [Headset/Headphone (wired)]: points=(1,-5800), (20,-4000), (60,-1700), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-4.25 dB (-425 mB) | @80%=-8.50 dB (-850 mB) | @70%=-12.75 dB (-1275 mB) | @50%=-22.75 dB (-2275 mB) | @20%=-40.00 dB (-4000 mB)
  DEVICE_CATEGORY_EXT_MEDIA [BT A2DP / USB / EXT_MEDIA]: points=(1,-5800), (20,-4000), (60,-1700), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-4.25 dB (-425 mB) | @80%=-8.50 dB (-850 mB) | @70%=-12.75 dB (-1275 mB) | @50%=-22.75 dB (-2275 mB) | @20%=-40.00 dB (-4000 mB)
  DEVICE_CATEGORY_EARPIECE [Earpiece]: points=(1,-5800), (20,-4000), (60,-1700), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-4.25 dB (-425 mB) | @80%=-8.50 dB (-850 mB) | @70%=-12.75 dB (-1275 mB) | @50%=-22.75 dB (-2275 mB) | @20%=-40.00 dB (-4000 mB)
  DEVICE_CATEGORY_HEARING_AID [Hearing aid]: points=(1,-12700), (20,-8000), (60,-4000), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-10.00 dB (-1000 mB) | @80%=-20.00 dB (-2000 mB) | @70%=-30.00 dB (-3000 mB) | @50%=-50.00 dB (-5000 mB) | @20%=-80.00 dB (-8000 mB)
AUDIO_STREAM_RING (id=9, min=0, max=16, can_be_muted=True, current: 0x1(EARPIECE)=14, 0x2(SPEAKER)=14, 0x40000000(DEFAULT)=14)
  DEVICE_CATEGORY_SPEAKER [Speaker]: points=(1,-2970), (33,-2010), (66,-1020), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-3.00 dB (-300 mB) | @80%=-6.00 dB (-600 mB) | @70%=-9.00 dB (-900 mB) | @50%=-15.00 dB (-1500 mB) | @20%=-24.00 dB (-2400 mB)
  DEVICE_CATEGORY_HEADSET [Headset/Headphone (wired)]: points=(1,-4950), (33,-3350), (66,-1700), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-5.00 dB (-500 mB) | @80%=-10.00 dB (-1000 mB) | @70%=-15.00 dB (-1500 mB) | @50%=-25.00 dB (-2500 mB) | @20%=-40.00 dB (-4000 mB)
  DEVICE_CATEGORY_EXT_MEDIA [BT A2DP / USB / EXT_MEDIA]: points=(1,-5800), (20,-4000), (60,-2100), (100,-1000) mB
    @100%=-10.00 dB (-1000 mB) | @90%=-12.75 dB (-1275 mB) | @80%=-15.50 dB (-1550 mB) | @70%=-18.25 dB (-1825 mB) | @50%=-25.75 dB (-2575 mB) | @20%=-40.00 dB (-4000 mB)
  DEVICE_CATEGORY_EARPIECE [Earpiece]: points=(1,-4950), (33,-3350), (66,-1700), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-5.00 dB (-500 mB) | @80%=-10.00 dB (-1000 mB) | @70%=-15.00 dB (-1500 mB) | @50%=-25.00 dB (-2500 mB) | @20%=-40.00 dB (-4000 mB)
  DEVICE_CATEGORY_HEARING_AID [Hearing aid]: points=(1,-12700), (20,-8000), (60,-4000), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-10.00 dB (-1000 mB) | @80%=-20.00 dB (-2000 mB) | @70%=-30.00 dB (-3000 mB) | @50%=-50.00 dB (-5000 mB) | @20%=-80.00 dB (-8000 mB)
AUDIO_STREAM_VOICE_CALL (id=12, min=1, max=9, can_be_muted=True, current: 0x1(EARPIECE)=6, 0x40000000(DEFAULT)=6)
  DEVICE_CATEGORY_SPEAKER [Speaker]: points=(0,-2400), (33,-1600), (66,-800), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-2.35 dB (-235 mB) | @80%=-4.71 dB (-471 mB) | @70%=-7.06 dB (-706 mB) | @50%=-11.88 dB (-1188 mB) | @20%=-19.15 dB (-1915 mB)
  DEVICE_CATEGORY_HEADSET [Headset/Headphone (wired)]: points=(0,-4200), (33,-2800), (66,-1400), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-4.12 dB (-412 mB) | @80%=-8.24 dB (-824 mB) | @70%=-12.35 dB (-1235 mB) | @50%=-20.79 dB (-2079 mB) | @20%=-33.52 dB (-3352 mB)
  DEVICE_CATEGORY_EXT_MEDIA [BT A2DP / USB / EXT_MEDIA]: points=(1,-5800), (20,-4000), (60,-1700), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-4.25 dB (-425 mB) | @80%=-8.50 dB (-850 mB) | @70%=-12.75 dB (-1275 mB) | @50%=-22.75 dB (-2275 mB) | @20%=-40.00 dB (-4000 mB)
  DEVICE_CATEGORY_EARPIECE [Earpiece]: points=(0,-2400), (33,-1600), (66,-800), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-2.35 dB (-235 mB) | @80%=-4.71 dB (-471 mB) | @70%=-7.06 dB (-706 mB) | @50%=-11.88 dB (-1188 mB) | @20%=-19.15 dB (-1915 mB)
  DEVICE_CATEGORY_HEARING_AID [Hearing aid]: points=(0,-12700), (20,-8000), (60,-4000), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-10.00 dB (-1000 mB) | @80%=-20.00 dB (-2000 mB) | @70%=-30.00 dB (-3000 mB) | @50%=-50.00 dB (-5000 mB) | @20%=-80.00 dB (-8000 mB)
AUDIO_STREAM_NOTIFICATION (id=6, min=0, max=16, can_be_muted=True, current: 0x1(EARPIECE)=11, 0x2(SPEAKER)=11, 0x40000000(DEFAULT)=11)
  DEVICE_CATEGORY_SPEAKER [Speaker]: points=(1,-2970), (33,-2010), (66,-1020), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-3.00 dB (-300 mB) | @80%=-6.00 dB (-600 mB) | @70%=-9.00 dB (-900 mB) | @50%=-15.00 dB (-1500 mB) | @20%=-24.00 dB (-2400 mB)
  DEVICE_CATEGORY_HEADSET [Headset/Headphone (wired)]: points=(1,-4950), (33,-3350), (66,-1700), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-5.00 dB (-500 mB) | @80%=-10.00 dB (-1000 mB) | @70%=-15.00 dB (-1500 mB) | @50%=-25.00 dB (-2500 mB) | @20%=-40.00 dB (-4000 mB)
  DEVICE_CATEGORY_EXT_MEDIA [BT A2DP / USB / EXT_MEDIA]: points=(1,-5800), (20,-4000), (60,-2100), (100,-1000) mB
    @100%=-10.00 dB (-1000 mB) | @90%=-12.75 dB (-1275 mB) | @80%=-15.50 dB (-1550 mB) | @70%=-18.25 dB (-1825 mB) | @50%=-25.75 dB (-2575 mB) | @20%=-40.00 dB (-4000 mB)
  DEVICE_CATEGORY_EARPIECE [Earpiece]: points=(1,-4950), (33,-3350), (66,-1700), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-5.00 dB (-500 mB) | @80%=-10.00 dB (-1000 mB) | @70%=-15.00 dB (-1500 mB) | @50%=-25.00 dB (-2500 mB) | @20%=-40.00 dB (-4000 mB)
  DEVICE_CATEGORY_HEARING_AID [Hearing aid]: points=(1,-4950), (33,-3350), (66,-1700), (100,0) mB
    @100%=0.00 dB (0 mB) | @90%=-5.00 dB (-500 mB) | @80%=-10.00 dB (-1000 mB) | @70%=-15.00 dB (-1500 mB) | @50%=-25.00 dB (-2500 mB) | @20%=-40.00 dB (-4000 mB)

[5] XML CONFIG & XI:INCLUDE AUDIT
pull/vendor/etc/audio_policy_configuration.xml (root=audioPolicyConfiguration, size=9445B, includes=3)
  xi:include href=r_submix_audio_policy_configuration.xml exists_local=True
  xi:include href=audio_policy_volumes.xml exists_local=True
  xi:include href=default_volume_tables.xml exists_local=True
pull/vendor/etc/audio_policy_configuration_base.xml (root=audioPolicyConfiguration, size=18531B, includes=5)
  xi:include href=a2dpsink_audio_policy_configuration.xml exists_local=True
  xi:include href=usb_audio_policy_configuration.xml exists_local=True
  xi:include href=r_submix_audio_policy_configuration.xml exists_local=True
  xi:include href=bluetooth_audio_policy_configuration.xml exists_local=True
  xi:include href=playback_record_audio_policy_configuration.xml exists_local=True
pull/vendor/etc/sec_audio_volume_curve.xml (root=audioPolicyConfiguration, size=363B, includes=2)
  xi:include href=audio_policy_volumes.xml exists_local=True
  xi:include href=default_volume_tables.xml exists_local=True
Included-by map for volume-related basenames:
  audio_policy_volumes.xml: referenced_by=['pull/vendor/etc/audio_policy_configuration.xml', 'pull/vendor/etc/sec_audio_volume_curve.xml']
  default_volume_tables.xml: referenced_by=['pull/vendor/etc/audio_policy_configuration.xml', 'pull/vendor/etc/sec_audio_volume_curve.xml']
  sec_audio_volume_curve.xml: referenced_by=NONE
  situation_audio_policy_volumes_sec.xml: referenced_by=NONE

[6] XML VOLUME DEFINITIONS / REFERENCES
pull/vendor/etc/audio_policy_volumes.xml (root=volumes, size=12895B): volumes=65, references=0
  AUDIO_STREAM_VOICE_CALL / DEVICE_CATEGORY_HEADSET: (0,-4200), (33,-2800), (66,-1400), (100,0) mB [inline]
  AUDIO_STREAM_VOICE_CALL / DEVICE_CATEGORY_SPEAKER: (0,-2400), (33,-1600), (66,-800), (100,0) mB [inline]
  AUDIO_STREAM_VOICE_CALL / DEVICE_CATEGORY_EARPIECE: (0,-2400), (33,-1600), (66,-800), (100,0) mB [inline]
  AUDIO_STREAM_VOICE_CALL / DEVICE_CATEGORY_EXT_MEDIA: (1,-5800), (20,-4000), (60,-1700), (100,0) mB [ref=DEFAULT_MEDIA_VOLUME_CURVE]
  AUDIO_STREAM_VOICE_CALL / DEVICE_CATEGORY_HEARING_AID: (0,-12700), (20,-8000), (60,-4000), (100,0) mB [ref=DEFAULT_NON_MUTABLE_HEARING_AID_VOLUME_CURVE]
  AUDIO_STREAM_RING / DEVICE_CATEGORY_HEADSET: (1,-4950), (33,-3350), (66,-1700), (100,0) mB [ref=DEFAULT_DEVICE_CATEGORY_HEADSET_VOLUME_CURVE]
  AUDIO_STREAM_RING / DEVICE_CATEGORY_SPEAKER: (1,-2970), (33,-2010), (66,-1020), (100,0) mB [inline]
  AUDIO_STREAM_RING / DEVICE_CATEGORY_EARPIECE: (1,-4950), (33,-3350), (66,-1700), (100,0) mB [ref=DEFAULT_DEVICE_CATEGORY_EARPIECE_VOLUME_CURVE]
  AUDIO_STREAM_RING / DEVICE_CATEGORY_EXT_MEDIA: (1,-5800), (20,-4000), (60,-2100), (100,-1000) mB [ref=DEFAULT_DEVICE_CATEGORY_EXT_MEDIA_VOLUME_CURVE]
  AUDIO_STREAM_RING / DEVICE_CATEGORY_HEARING_AID: (1,-12700), (20,-8000), (60,-4000), (100,0) mB [ref=DEFAULT_HEARING_AID_VOLUME_CURVE]
  AUDIO_STREAM_MUSIC / DEVICE_CATEGORY_HEADSET: (1,-5800), (20,-4000), (60,-1700), (100,0) mB [ref=DEFAULT_MEDIA_VOLUME_CURVE]
  AUDIO_STREAM_MUSIC / DEVICE_CATEGORY_SPEAKER: (1,-5800), (20,-4000), (60,-1700), (100,0) mB [ref=DEFAULT_DEVICE_CATEGORY_SPEAKER_VOLUME_CURVE]
  AUDIO_STREAM_MUSIC / DEVICE_CATEGORY_EARPIECE: (1,-5800), (20,-4000), (60,-1700), (100,0) mB [ref=DEFAULT_MEDIA_VOLUME_CURVE]
  AUDIO_STREAM_MUSIC / DEVICE_CATEGORY_EXT_MEDIA: (1,-5800), (20,-4000), (60,-1700), (100,0) mB [ref=DEFAULT_MEDIA_VOLUME_CURVE]
  AUDIO_STREAM_MUSIC / DEVICE_CATEGORY_HEARING_AID: (1,-12700), (20,-8000), (60,-4000), (100,0) mB [ref=DEFAULT_HEARING_AID_VOLUME_CURVE]
  AUDIO_STREAM_NOTIFICATION / DEVICE_CATEGORY_HEADSET: (1,-4950), (33,-3350), (66,-1700), (100,0) mB [ref=DEFAULT_DEVICE_CATEGORY_HEADSET_VOLUME_CURVE]
  AUDIO_STREAM_NOTIFICATION / DEVICE_CATEGORY_SPEAKER: (1,-2970), (33,-2010), (66,-1020), (100,0) mB [inline]
  AUDIO_STREAM_NOTIFICATION / DEVICE_CATEGORY_EARPIECE: (1,-4950), (33,-3350), (66,-1700), (100,0) mB [ref=DEFAULT_DEVICE_CATEGORY_EARPIECE_VOLUME_CURVE]
  AUDIO_STREAM_NOTIFICATION / DEVICE_CATEGORY_EXT_MEDIA: (1,-5800), (20,-4000), (60,-2100), (100,-1000) mB [ref=DEFAULT_DEVICE_CATEGORY_EXT_MEDIA_VOLUME_CURVE]
  AUDIO_STREAM_NOTIFICATION / DEVICE_CATEGORY_HEARING_AID: (1,-4950), (33,-3350), (66,-1700), (100,0) mB [ref=DEFAULT_DEVICE_CATEGORY_HEADSET_VOLUME_CURVE]
pull/vendor/etc/default_volume_tables.xml (root=volumes, size=5133B): volumes=0, references=15
  ref FULL_SCALE_VOLUME_CURVE: (0,0), (100,0) mB
  ref SILENT_VOLUME_CURVE: (0,-9600), (100,-9600) mB
  ref DEFAULT_SYSTEM_VOLUME_CURVE: (1,-2400), (33,-1800), (66,-1200), (100,-600) mB
  ref DEFAULT_MEDIA_VOLUME_CURVE: (1,-5800), (20,-4000), (60,-1700), (100,0) mB
  ref DEFAULT_DEVICE_CATEGORY_HEADSET_VOLUME_CURVE: (1,-4950), (33,-3350), (66,-1700), (100,0) mB
  ref DEFAULT_DEVICE_CATEGORY_SPEAKER_VOLUME_CURVE: (1,-5800), (20,-4000), (60,-1700), (100,0) mB
  ref DEFAULT_DEVICE_CATEGORY_EARPIECE_VOLUME_CURVE: (1,-4950), (33,-3350), (66,-1700), (100,0) mB
  ref DEFAULT_DEVICE_CATEGORY_EXT_MEDIA_VOLUME_CURVE: (1,-5800), (20,-4000), (60,-2100), (100,-1000) mB
  ref DEFAULT_HEARING_AID_VOLUME_CURVE: (1,-12700), (20,-8000), (60,-4000), (100,0) mB
  ref DEFAULT_NON_MUTABLE_VOLUME_CURVE: (0,-5800), (20,-4000), (60,-1700), (100,0) mB
  ref DEFAULT_NON_MUTABLE_HEADSET_VOLUME_CURVE: (0,-4950), (33,-3350), (66,-1700), (100,0) mB
  ref DEFAULT_NON_MUTABLE_SPEAKER_VOLUME_CURVE: (0,-5800), (20,-4000), (60,-1700), (100,0) mB
  ref DEFAULT_NON_MUTABLE_EARPIECE_VOLUME_CURVE: (0,-4950), (33,-3350), (66,-1700), (100,0) mB
  ref DEFAULT_NON_MUTABLE_EXT_VOLUME_CURVE: (0,-5800), (20,-4000), (60,-2100), (100,-1000) mB
  ref DEFAULT_NON_MUTABLE_HEARING_AID_VOLUME_CURVE: (0,-12700), (20,-8000), (60,-4000), (100,0) mB
pull/vendor/etc/situation_audio_policy_volumes_sec.xml (root=audioPolicyConfiguration, size=12454B): situations=18, volume_entries=56, streams=3, devices=5
  example: stv_ringback/AUDIO_STREAM_VOICE_CALL/AUDIO_DEVICE_OUT_EARPIECE values=9 first=0,496,583,685,805,946,1112,1307,1536; raw non-standard value tables, not xi:included by active config
pull/system_ext/etc/Meta_Audio_Policy.xml (root=filter-conf, size=106917B): meta_audio_items=293, volume_curve_tags=0, filter_name=meta_audio_policy, version=20240812 -> NOT a volume curve config

[7] ACTIVE POLICY CURVES vs XML (resolved refs)
AUDIO_STREAM_MUSIC: matched=5/5 (DEVICE_CATEGORY_EARPIECE, DEVICE_CATEGORY_EXT_MEDIA, DEVICE_CATEGORY_HEADSET, DEVICE_CATEGORY_HEARING_AID, DEVICE_CATEGORY_SPEAKER); mismatches=none
AUDIO_STREAM_RING: matched=5/5 (DEVICE_CATEGORY_EARPIECE, DEVICE_CATEGORY_EXT_MEDIA, DEVICE_CATEGORY_HEADSET, DEVICE_CATEGORY_HEARING_AID, DEVICE_CATEGORY_SPEAKER); mismatches=none
AUDIO_STREAM_VOICE_CALL: matched=5/5 (DEVICE_CATEGORY_EARPIECE, DEVICE_CATEGORY_EXT_MEDIA, DEVICE_CATEGORY_HEADSET, DEVICE_CATEGORY_HEARING_AID, DEVICE_CATEGORY_SPEAKER); mismatches=none
AUDIO_STREAM_NOTIFICATION: matched=5/5 (DEVICE_CATEGORY_EARPIECE, DEVICE_CATEGORY_EXT_MEDIA, DEVICE_CATEGORY_HEADSET, DEVICE_CATEGORY_HEARING_AID, DEVICE_CATEGORY_SPEAKER); mismatches=none

[8] KEY PROPS (from getprop_audio.txt)
  persist.bluetooth.absvolume_support=true
  persist.oplus.a2dp_small_volume=true
  persist.oplus.audio.spllimit.support=true
  persist.oplus.software.audio.right_volume_key=true
  persist.sys.feature.dolby_vision=1
  persist.sys.feature.dolby_vision_app=1
  ro.oplus.audio.aidl_volume=true
  ro.oplus.audio.effect.type=audiox_merge
  ro.oplus.audio.product.para=Dodge
  ro.oplus.audio.support.stepless_volume=true

[9] MODULES & MOUNTINFO AUDIT (volume_files_list.txt)
Modules (3): coloros_camera_60fps_fix, coloros_camera_audio_fix, coloros_quickshare_fix
mountinfo filtered lines=10; coloros_camera_audio_fix binds=3
volume/audio_policy XML bind mounts: 0
  bind: /system_ext/lib/liboplusmediaplayerservice.so (source marker=/adb/modules/coloros_camera_audio_fix/liboplusmediaplayerservice.so)
  bind: /vendor/lib/hw/audio.primary.exynos2100.so (source marker=/adb/modules/coloros_camera_audio_fix/audio.primary.exynos2100.so)
  bind: /my_product/app/OplusCamera/OplusCamera.apk (source marker=/adb/modules/coloros_camera_audio_fix/OplusCamera_patched.apk)

[10] ROOT CAUSE EVIDENCE / LINEARITY CHECK
Active MUSIC speaker curve = (1,-5800), (20,-4000), (60,-1700), (100,0) mB
dB at 100%=0.00 dB, 90%=-4.25 dB, 80%=-8.50 dB, 70%=-12.75 dB, 50%=-22.75 dB, 20%=-40.00 dB
Piecewise slope dB per 1% index: 1->20%=0.947 dB/%; 20->60%=0.575 dB/%; 60->100%=0.425 dB/%
Slope non-uniformity: steepest/shallowest = 2.23x
MUSIC stream index 117 of 160 = 73.12% normalized -> -11.42 dB (-1142.2 mB) on speaker curve
At 160 steps, approx dB per step by segment: 0.592 dB/step, 0.359 dB/step, 0.266 dB/step
Include audit: active volume config chain = audio_policy_configuration.xml -> ['r_submix_audio_policy_configuration.xml', 'audio_policy_volumes.xml', 'default_volume_tables.xml']
Orphan check: sec_audio_volume_curve.xml referenced_by=NONE; situation_audio_policy_volumes_sec.xml referenced_by=NONE
Stepless evidence: STREAM_MUSIC max=160 (161 levels) and prop ro.oplus.audio.support.stepless_volume=true; ro.oplus.audio.aidl_volume=true
Module evidence: no volume XML bind mount; coloros_camera_audio_fix binds=3 (audio.primary.exynos2100.so, liboplusmediaplayerservice.so, OplusCamera_patched.apk only)
Conclusion: ColorOS exposes MUSIC as 161 stepless levels, but active speaker/headset/EXT_MEDIA curve is the sparse AOSP piecewise-linear dB curve (1,-5800),(20,-4000),(60,-1700),(100,0) with no Oplus/ColorOS custom volume curve override in the active config or KernelSU mounts. This produces non-uniform dB-per-step (steep near bottom, flatter near top).

