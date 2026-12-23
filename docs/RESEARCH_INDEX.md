# Research & Final Documentation Index

Final closure documentation for the ColorOS 17.0.1 port on Galaxy S21+ 5G (`SM-G996B` / t2s, Exynos 2100, KernelSU Next).

## Final Reports

| Document | Content |
|---|---|
| [`HANDOVER_FINAL.md`](HANDOVER_FINAL.md) | Complete technical handover (20 Dec 2026 audit + 22 Dec 2026 update): all modules, checksums, reboot verification, Bug 1–5 details, Debloat CN, Screen Recorder Fix, restore guide, final archive details. Sanitized public copy (no ADB serial, no local paths). |
| [`STATUS_FINAL.md`](STATUS_FINAL.md) | Final status report: closure table, corrections of stale claims, honest limitations, restore/archive summary. |
| [`HISTORY_HANDOVER_2026-12-20_PRE_FIX.md`](HISTORY_HANDOVER_2026-12-20_PRE_FIX.md) | Historical handover snapshot before the final fixes (kept for provenance). |
| [`SCREEN_RECORDER_RESEARCH.md`](SCREEN_RECORDER_RESEARCH.md) | Screen Recorder root cause, metrics, module, HWC VDS limitation, App Drawer blur limitation (`backgroundBlurRadius=180`: 35.4% duplicate frames, 1.04 s peak stall), pending reboot verification. |
| [`backup-manifest/README.md`](../backup-manifest/README.md) | Final backup archive contents, verification checksums, manifests, restore procedure, and raw archive download from Release [`final-archive-2026-12-23`](https://github.com/billytandi/s21plus-coloros17-mods/releases/tag/final-archive-2026-12-23). |

## Original Bug Research Notes (`docs/research/`)

These are sanitized copies of the original lab research documents. Binary dumps and raw device artifacts are not published; local `work/...` paths refer to those private lab artifacts.

| Document | Topic |
|---|---|
| [`research/BUG1_USB_AUDIO.md`](research/BUG1_USB_AUDIO.md) | Type-C DAC/AUX USB audio policy missing declarations — root cause & XML patch. |
| [`research/BUG2_FLASH_BRIGHTNESS.md`](research/BUG2_FLASH_BRIGHTNESS.md) | QS flashlight brightness lock, sysfs LED current mapping, SenterLevel QS tile workaround. |
| [`research/BUG2_FLASH_BRIGHTNESS_BLUEPRINT.md`](research/BUG2_FLASH_BRIGHTNESS_BLUEPRINT.md) | Bug 2 phase-2 implementation blueprint. |
| [`research/BUG3_VOLUME_CURVE.md`](research/BUG3_VOLUME_CURVE.md) | Non-linear volume curve analysis; AOSP 4-point vs 5-point curve and CS35L41 speaker tuning. |
| [`research/BUG4_TELEPHOTO_EIS.md`](research/BUG4_TELEPHOTO_EIS.md) | Telephoto `S5KGW2` 64MP sensor/driver present but HAL/SDK lacks `rear_tele`; EIS/VDIS protocol mismatch. |
| [`research/BUG5_THERMAL_4K60.md`](research/BUG5_THERMAL_4K60.md) | `uclamp_min=1024` thermal/idle drain root cause and thermal protection findings. |
| [`research/CAMERA_4K60.md`](research/CAMERA_4K60.md) | 4K60 HAL/vendor/encoder capabilities and config gates. |
| [`research/SCREEN_RECORDER_INVESTIGATION.md`](research/SCREEN_RECORDER_INVESTIGATION.md) | Full Screen Recorder investigation report (Exynos VDS/repeater architecture, frame analysis, recommendations, addendum). |

## Related Companion Docs

- [Audio HAL Patching](AUDIO_HAL_PATCHING.md)
- [Camera 60fps & Protobuf](CAMERA_60FPS_PROTOBUF.md)
- [Field Bugs Research](FIELD_BUGS_RESEARCH.md)
