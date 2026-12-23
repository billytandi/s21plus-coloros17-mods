# Debloat CN — ColorOS 17.0.1 Port (SM-G996B / t2s)

Script-only, **reversible** package debloat for the ColorOS 17.0.1 port. No KernelSU module, no bind-mount, no OEM binaries.

## Result (22 Dec 2026)

- **Before:** 30 packages disabled (Tier-1 baseline, see `disabled_before.txt`).
- **CN target list:** 31 packages (`targets.txt`).
  - **29 OK** — disabled with `pm disable-user --user 0 <pkg>` (`results` in local work log).
  - `com.coloros.lockassistant` — **FAIL** (system kept it enabled).
  - `com.heytap.htms_sandboxed` — **NOT_FOUND** (not installed on this port).
- **After:** **59 packages disabled total** (30 → 59), verified with `pm list packages -d`. Full snapshot: `disabled_after.txt`.

## Files

| File | Purpose |
|---|---|
| `targets.txt` | 31 CN/Oplus/Heytap packages targeted by the CN debloat pass. |
| `debloat.sh` | Device-side applier; reads `/data/local/tmp/debloat_targets.txt` and disables each installed, enabled target with `pm disable-user --user 0`. |
| `disabled_before.txt` | Baseline `pm list packages -d` snapshot (30 packages). |
| `disabled_after.txt` | Final `pm list packages -d` snapshot (59 packages). |
| `rollback_debloat.sh` | Re-enables the **29 CN packages** added in this pass (`pm enable --user 0`). |
| `rollback_all_disabled.sh` | Re-enables **all 59 disabled packages** (30 baseline + 29 CN). |

## Apply (optional — already applied on the reference device)

```bash
adb push targets.txt /data/local/tmp/debloat_targets.txt
adb push debloat.sh /data/local/tmp/debloat.sh
adb shell "su -c 'sh /data/local/tmp/debloat.sh'"
adb shell "pm list packages -d | wc -l"   # expected: 59
```

## Rollback

Re-enable only the CN debloat pass (returns to the 30-package Tier-1 baseline):

```bash
adb push rollback_debloat.sh /data/local/tmp/rollback_debloat.sh
adb shell "su -c 'sh /data/local/tmp/rollback_debloat.sh'"
```

Re-enable every disabled package (returns to 0 disabled):

```bash
adb push rollback_all_disabled.sh /data/local/tmp/rollback_all_disabled.sh
adb shell "su -c 'sh /data/local/tmp/rollback_all_disabled.sh'"
```

Verify with `pm list packages -d`. Individual package rollback is simply `pm enable --user 0 <package>`.
