# SenterLevel — ColorOS 17 QS Torch Brightness Tile

**Package:** `com.billy.torchlevel` · **Version:** v1.7 (`versionCode=8`) · **Min SDK:** 30 · **Target SDK:** 35

A tiny native Android Quick Settings tile that restores multi-step flashlight brightness on the Galaxy S21+ 5G running ColorOS 17, where the stock HAL exposes only a single torch strength level (`torchStrengthMaxLevel=1`).

## How it works

The tile writes validated level commands to the Exynos/Samsung LED driver sysfs node `/sys/class/camera/flash/rear_flash` (`s2mpb02_store`), which the stock SystemUI slider never reaches because the camera HAL advertises only one strength step:

| Sysfs value | Driver state | LED current |
|---|---|---|
| `0` | OFF (`flash:0, torch:0`) | 0 mA |
| `1001` | `0 -> 3` | 60 mA |
| `1002` | `1 -> 5` | 100 mA |
| `1004` | `3 -> 6` | 120 mA |
| `1006` | `5 -> 8` | 160 mA |
| `1009` | `8 -> 10` | 200 mA |

Direct values such as `5`, `10`, or `15` are rejected by the driver (`Invalid value`).

## UI behavior

- Renders an edge-to-edge overlay slider with `FLAG_LAYOUT_NO_LIMITS`, `LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS`, `blurBehindRadius=72` from frame 0, and `ActivityOptions.makeCustomAnimation(0, 0)` to avoid the stock card-slide transition and black cutout strip.
- Verified 1080×2400 fullscreen toggle with 0 errors, 0 crashes, 0 ANRs, and 0% idle battery drain when off.

## Requirements

- Root via **KernelSU Next** — writing the sysfs node requires superuser access. Open **KernelSU Next Manager → Superuser** and enable the toggle for **Senter Level** (`com.billy.torchlevel`).
- Add the QS tile: `adb shell cmd statusbar add-tile com.billy.torchlevel/.TorchTileService`

## Build

No prebuilt APK is included in this repository. `build.ps1` compiles resources, Java sources, dex, aligns, signs, and verifies with the Android SDK:

- Android SDK build-tools `35.0.0`
- Android platform `android-35` (`android.jar`)
- `javac` (Java 11 target), `keytool`, `apksigner`

```powershell
pwsh ./build.ps1
```

The script generates a local debug keystore (`torchlevel.jks`) on first build. Replace it with your own release keystore before distributing builds. Do **not** commit `.jks`, `.apk`, or `.idsig` files.

## Removal

```bash
adb uninstall com.billy.torchlevel
adb shell su -c 'echo 0 > /sys/class/camera/flash/rear_flash'
```

Source is provided for research and interoperability. Use at your own risk.
