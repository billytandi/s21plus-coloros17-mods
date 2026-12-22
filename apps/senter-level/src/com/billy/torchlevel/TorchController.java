package com.billy.torchlevel;

import android.content.ComponentName;
import android.content.Context;
import android.content.SharedPreferences;
import android.os.Handler;
import android.os.Looper;
import android.service.quicksettings.TileService;

import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;

public final class TorchController {
    private static final String PREFS_NAME = "torch_level_prefs";
    private static final String KEY_IS_ON = "is_on";
    private static final String KEY_LEVEL = "level";
    private static final String KEY_LAST_TAP_MS = "last_tap_ms";
    private static final String KEY_LAST_ERROR = "last_error";

    private static final String[] SYS_VALUES = {"0", "1001", "1002", "1004", "1006", "1009"};
    private static final int[] MA_VALUES = {0, 60, 100, 120, 160, 200};
    private static final String SYSFS_REAR_FLASH = "/sys/class/camera/flash/rear_flash";
    private static final int NO_PENDING = -1;

    public static final int DEFAULT_LEVEL = 3;
    public static final long CYCLE_WINDOW_MS = 4000L;
    public static final String ROOT_HELP_MSG =
            "Izin root belum aktif \u2014 buka KernelSU Next Manager \u2192 Superuser \u2192 aktifkan Senter Level";

    private static final ExecutorService EXECUTOR = Executors.newSingleThreadExecutor();
    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    // Coalescing queue: rapid drags collapse into a single latest write (no queued su lag)
    private static final AtomicInteger PENDING_LEVEL = new AtomicInteger(NO_PENDING);
    private static final AtomicBoolean WORKER_RUNNING = new AtomicBoolean(false);
    private static volatile Callback LATEST_CALLBACK = null;

    public interface Callback {
        void onResult(boolean success, int appliedLevel, String errorMessage);
    }

    private TorchController() {}

    private static SharedPreferences prefs(Context ctx) {
        return ctx.getApplicationContext().getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
    }

    public static boolean isOn(Context ctx) {
        return prefs(ctx).getBoolean(KEY_IS_ON, false);
    }

    public static int getLastLevel(Context ctx) {
        int lv = prefs(ctx).getInt(KEY_LEVEL, DEFAULT_LEVEL);
        if (lv < 1 || lv > 5) return DEFAULT_LEVEL;
        return lv;
    }

    public static int getActiveLevel(Context ctx) {
        return isOn(ctx) ? getLastLevel(ctx) : 0;
    }

    public static long getLastTapMs(Context ctx) {
        return prefs(ctx).getLong(KEY_LAST_TAP_MS, 0L);
    }

    public static String getLastError(Context ctx) {
        return prefs(ctx).getString(KEY_LAST_ERROR, "");
    }

    public static int getMa(int level) {
        if (level < 0 || level >= MA_VALUES.length) return 0;
        return MA_VALUES[level];
    }

    public static String getSysValue(int level) {
        if (level < 0 || level >= SYS_VALUES.length) return "0";
        return SYS_VALUES[level];
    }

    public static String formatSubtitle(int activeLevel) {
        if (activeLevel <= 0) return "Off";
        return "Lv " + activeLevel + " \u00B7 " + getMa(activeLevel) + "mA";
    }

    public static String formatOverlayLabel(int activeLevel) {
        if (activeLevel <= 0) return "Off";
        return "Level " + activeLevel + " \u00B7 " + getMa(activeLevel) + " mA";
    }

    public static void setLevel(final Context ctx, int level, final Callback cb) {
        final int clamped = Math.max(0, Math.min(5, level));
        final Context appCtx = ctx.getApplicationContext();

        LATEST_CALLBACK = cb;
        PENDING_LEVEL.set(clamped);

        if (!WORKER_RUNNING.compareAndSet(false, true)) {
            return;
        }

        EXECUTOR.execute(() -> {
            try {
                while (true) {
                    int target = PENDING_LEVEL.getAndSet(NO_PENDING);
                    if (target == NO_PENDING) {
                        break;
                    }

                    String sysVal = getSysValue(target);
                    int exitCode = -1;
                    try {
                        Process p = Runtime.getRuntime().exec(
                                new String[]{"su", "-c", "echo " + sysVal + " > " + SYSFS_REAR_FLASH}
                        );
                        exitCode = p.waitFor();
                    } catch (Throwable t) {
                        exitCode = -1;
                    }

                    final boolean ok = (exitCode == 0);
                    SharedPreferences.Editor ed = prefs(appCtx).edit();
                    ed.putLong(KEY_LAST_TAP_MS, System.currentTimeMillis());
                    if (ok) {
                        if (target == 0) {
                            ed.putBoolean(KEY_IS_ON, false);
                        } else {
                            ed.putBoolean(KEY_IS_ON, true);
                            ed.putInt(KEY_LEVEL, target);
                        }
                        ed.putString(KEY_LAST_ERROR, "");
                    } else {
                        ed.putString(KEY_LAST_ERROR, ROOT_HELP_MSG);
                    }
                    ed.apply();

                    try {
                        TileService.requestListeningState(appCtx, new ComponentName(appCtx, TorchTileService.class));
                    } catch (Throwable ignored) {}

                    // Notify UI only when caught up (no newer pending drag target)
                    if (PENDING_LEVEL.get() == NO_PENDING) {
                        final Callback callback = LATEST_CALLBACK;
                        if (callback != null) {
                            final String err = ok ? "" : ROOT_HELP_MSG;
                            final int resultLevel = ok ? target : getActiveLevel(appCtx);
                            MAIN.post(() -> callback.onResult(ok, resultLevel, err));
                        }
                    }
                }
            } finally {
                WORKER_RUNNING.set(false);
                // Guard against race where a new target arrived right before WORKER_RUNNING flipped false
                if (PENDING_LEVEL.get() != NO_PENDING) {
                    setLevel(appCtx, PENDING_LEVEL.get(), LATEST_CALLBACK);
                }
            }
        });
    }
}
