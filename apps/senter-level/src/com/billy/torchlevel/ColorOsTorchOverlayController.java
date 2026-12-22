package com.billy.torchlevel;

import android.animation.Animator;
import android.animation.AnimatorListenerAdapter;
import android.animation.ValueAnimator;
import android.content.Context;
import android.graphics.Color;
import android.graphics.PixelFormat;
import android.graphics.drawable.ColorDrawable;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowManager;
import android.view.animation.OvershootInterpolator;
import android.view.animation.PathInterpolator;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import java.util.function.Consumer;

public final class ColorOsTorchOverlayController {

    private static final int SCRIM_WITH_BLUR = 0x22000000;      // ~13% airy frosted veil
    private static final int SCRIM_NO_BLUR = 0x5C121418;        // ~36% translucent fallback
    private static final int TARGET_BLUR_RADIUS = 72;
    private static final long ENTER_DURATION_MS = 220L;
    private static final long EXIT_DURATION_MS = 190L;

    private final Context context;
    private final Window window;
    private final Runnable onDismissFinished;
    private final Handler mainHandler = new Handler(Looper.getMainLooper());

    private FrameLayout scrim;
    private LinearLayout contentColumn;
    private ImageView torchIcon;
    private ColorOsTorchSliderView sliderView;
    private TextView labelView;
    private TextView errorView;

    private boolean blurEnabled = false;
    private boolean isDismissing = false;
    private boolean dismissCallbackFired = false;
    private boolean released = false;
    private ValueAnimator transitionAnimator;
    private Consumer<Boolean> blurListener;

    private final PathInterpolator enterInterpolator = new PathInterpolator(0.2f, 0f, 0f, 1f);
    private final PathInterpolator exitInterpolator = new PathInterpolator(0.4f, 0f, 0.2f, 1f);
    private final OvershootInterpolator popInterpolator = new OvershootInterpolator(1.15f);

    private final Runnable dismissFallback = this::fireDismissFinishedOnce;

    public ColorOsTorchOverlayController(Context context, Window window, Runnable onDismissFinished) {
        this.context = context;
        this.window = window;
        this.onDismissFinished = onDismissFinished;
    }

    private int dp(int val) {
        return (int) TypedValue.applyDimension(
                TypedValue.COMPLEX_UNIT_DIP, val, context.getResources().getDisplayMetrics()
        );
    }

    public void configureWindow() {
        if (window == null) return;
        window.setLayout(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT);
        window.setFormat(PixelFormat.TRANSLUCENT);
        window.setBackgroundDrawable(new ColorDrawable(Color.TRANSPARENT));
        window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WALLPAPER
                | WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS);
        window.clearFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND);
        window.setDecorFitsSystemWindows(false);
        window.setStatusBarColor(Color.TRANSPARENT);
        window.setNavigationBarColor(Color.TRANSPARENT);
        if (Build.VERSION.SDK_INT >= 29) {
            window.setNavigationBarContrastEnforced(false);
            window.setStatusBarContrastEnforced(false);
        }
        WindowManager.LayoutParams lp = window.getAttributes();
        if (Build.VERSION.SDK_INT >= 30) {
            lp.layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS;
        } else if (Build.VERSION.SDK_INT >= 28) {
            lp.layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
        }
        lp.dimAmount = 0f;
        window.setAttributes(lp);

        if (Build.VERSION.SDK_INT >= 31) {
            try {
                WindowManager wm = (WindowManager) context.getSystemService(Context.WINDOW_SERVICE);
                if (wm != null) {
                    blurEnabled = wm.isCrossWindowBlurEnabled();
                    blurListener = enabled -> {
                        blurEnabled = enabled;
                        if (!isDismissing && !released) {
                            applyBlurFlag(enabled);
                            if (enabled) setBlurRadius(TARGET_BLUR_RADIUS);
                            if (scrim != null) {
                                scrim.setBackgroundColor(enabled ? SCRIM_WITH_BLUR : SCRIM_NO_BLUR);
                            }
                        }
                    };
                    wm.addCrossWindowBlurEnabledListener(blurListener);
                }
            } catch (Throwable ignored) {
                blurEnabled = false;
            }
        }

        if (blurEnabled) {
            applyBlurFlag(true);
            setBlurRadius(TARGET_BLUR_RADIUS);
        }
    }

    public View buildView() {
        scrim = new FrameLayout(context);
        scrim.setBackgroundColor(Color.TRANSPARENT);
        scrim.setOnClickListener(v -> dismissWithAnimation());

        contentColumn = new LinearLayout(context);
        contentColumn.setOrientation(LinearLayout.VERTICAL);
        contentColumn.setGravity(Gravity.CENTER_HORIZONTAL);
        contentColumn.setAlpha(0f);
        contentColumn.setScaleX(0.72f);
        contentColumn.setScaleY(0.72f);
        contentColumn.setTranslationY(-dp(70));

        FrameLayout.LayoutParams colLp = new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER
        );

        torchIcon = new ImageView(context);
        torchIcon.setImageResource(R.drawable.ic_torch_coloros);
        torchIcon.setContentDescription("Toggle Senter");
        torchIcon.setPadding(dp(8), dp(8), dp(8), dp(8));
        torchIcon.setOnClickListener(v -> {
            int next = (sliderView.getLevel() > 0) ? 0 : TorchController.getLastLevel(context);
            applyLevel(next, true);
        });
        LinearLayout.LayoutParams iconLp = new LinearLayout.LayoutParams(dp(58), dp(58));
        iconLp.bottomMargin = dp(44);
        contentColumn.addView(torchIcon, iconLp);

        sliderView = new ColorOsTorchSliderView(context);
        sliderView.setOnLevelChangeListener((lv, fromUser) -> {
            if (fromUser) {
                updateUiState(lv, true);
                TorchController.setLevel(context, lv, (success, appliedLevel, errorMessage) -> {
                    if (released) return;
                    if (!success) {
                        sliderView.setLevel(appliedLevel, false);
                        updateUiState(appliedLevel, false);
                        showError(errorMessage);
                    } else {
                        hideError();
                    }
                });
            }
        });
        LinearLayout.LayoutParams sliderLp = new LinearLayout.LayoutParams(dp(116), dp(330));
        contentColumn.addView(sliderView, sliderLp);

        labelView = new TextView(context);
        labelView.setTextColor(Color.parseColor("#C8FFFFFF"));
        labelView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 13);
        labelView.setGravity(Gravity.CENTER);
        LinearLayout.LayoutParams labelLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
        );
        labelLp.topMargin = dp(22);
        contentColumn.addView(labelView, labelLp);

        errorView = new TextView(context);
        errorView.setTextColor(Color.parseColor("#FFFFB74D"));
        errorView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 12);
        errorView.setGravity(Gravity.CENTER);
        errorView.setMaxWidth(dp(260));
        errorView.setVisibility(View.GONE);
        LinearLayout.LayoutParams errLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
        );
        errLp.topMargin = dp(10);
        contentColumn.addView(errorView, errLp);

        scrim.addView(contentColumn, colLp);
        refreshFromPrefs();
        return scrim;
    }

    public void startEnterAnimation() {
        if (scrim == null || contentColumn == null || released) return;
        isDismissing = false;
        dismissCallbackFired = false;
        mainHandler.removeCallbacks(dismissFallback);
        if (transitionAnimator != null) transitionAnimator.cancel();

        final int targetScrim = blurEnabled ? SCRIM_WITH_BLUR : SCRIM_NO_BLUR;
        final float startY = -dp(70); // emerges downward from QS tile area

        scrim.post(() -> {
            if (isDismissing || released) return;
            transitionAnimator = ValueAnimator.ofFloat(0f, 1f);
            transitionAnimator.setDuration(ENTER_DURATION_MS);
            transitionAnimator.setInterpolator(enterInterpolator);
            transitionAnimator.addUpdateListener(anim -> {
                if (isDismissing || released) return;
                float f = (float) anim.getAnimatedValue();
                contentColumn.setAlpha(Math.min(1f, f * 1.12f));
                float scale = 0.72f + 0.28f * f;
                contentColumn.setScaleX(scale);
                contentColumn.setScaleY(scale);
                contentColumn.setTranslationY(startY * (1f - f));
                scrim.setBackgroundColor(blendAlpha(targetScrim, f));
                if (blurEnabled) {
                    setBlurRadius(Math.round(TARGET_BLUR_RADIUS * f));
                }
            });
            transitionAnimator.start();
        });
    }

    public void dismissWithAnimation() {
        if (isDismissing) return;
        isDismissing = true;
        if (transitionAnimator != null) {
            transitionAnimator.cancel();
            transitionAnimator = null;
        }
        if (scrim == null || contentColumn == null || released || !scrim.isAttachedToWindow()) {
            fireDismissFinishedOnce();
            return;
        }

        final int targetScrim = blurEnabled ? SCRIM_WITH_BLUR : SCRIM_NO_BLUR;
        final float endY = -dp(150); // shrinks & flies back up toward QS tile

        // Safety fallback guarantees dialog.dismiss() even if animator is interrupted
        mainHandler.postDelayed(dismissFallback, EXIT_DURATION_MS + 120L);

        transitionAnimator = ValueAnimator.ofFloat(0f, 1f);
        transitionAnimator.setDuration(EXIT_DURATION_MS);
        transitionAnimator.setInterpolator(exitInterpolator);
        transitionAnimator.addUpdateListener(anim -> {
            if (dismissCallbackFired) return;
            float f = (float) anim.getAnimatedValue();
            float inv = 1f - f;
            contentColumn.setAlpha(inv);
            float scale = 1.0f - 0.48f * f; // 1.0 -> 0.52
            contentColumn.setScaleX(scale);
            contentColumn.setScaleY(scale);
            contentColumn.setTranslationY(endY * f); // 0 -> -150dp
            scrim.setBackgroundColor(blendAlpha(targetScrim, inv));
            if (blurEnabled) {
                setBlurRadius(Math.round(TARGET_BLUR_RADIUS * inv));
            }
        });
        transitionAnimator.addListener(new AnimatorListenerAdapter() {
            @Override
            public void onAnimationEnd(Animator animation) {
                fireDismissFinishedOnce();
            }

            @Override
            public void onAnimationCancel(Animator animation) {
                fireDismissFinishedOnce();
            }
        });
        transitionAnimator.start();
    }

    private void fireDismissFinishedOnce() {
        if (dismissCallbackFired) return;
        dismissCallbackFired = true;
        mainHandler.removeCallbacks(dismissFallback);
        if (onDismissFinished != null) {
            onDismissFinished.run();
        }
    }

    public boolean isDismissing() {
        return isDismissing;
    }

    public void refreshFromPrefs() {
        if (sliderView == null || released) return;
        int active = TorchController.getActiveLevel(context);
        sliderView.setLevel(active, false);
        updateUiState(active, false);
        String err = TorchController.getLastError(context);
        if (err != null && !err.isEmpty()) {
            showError(err);
        } else {
            hideError();
        }
    }

    public void release() {
        released = true;
        mainHandler.removeCallbacks(dismissFallback);
        if (transitionAnimator != null) {
            transitionAnimator.cancel();
            transitionAnimator = null;
        }
        if (Build.VERSION.SDK_INT >= 31 && blurListener != null) {
            try {
                WindowManager wm = (WindowManager) context.getSystemService(Context.WINDOW_SERVICE);
                if (wm != null) wm.removeCrossWindowBlurEnabledListener(blurListener);
            } catch (Throwable ignored) {}
            blurListener = null;
        }
    }

    private void applyLevel(int level, boolean bounceIcon) {
        sliderView.setLevel(level, true);
        updateUiState(level, bounceIcon);
        TorchController.setLevel(context, level, (success, appliedLevel, errorMessage) -> {
            if (released) return;
            if (!success) {
                sliderView.setLevel(appliedLevel, false);
                updateUiState(appliedLevel, false);
                showError(errorMessage);
            } else {
                hideError();
            }
        });
    }

    private void updateUiState(int level, boolean bounceIcon) {
        torchIcon.animate().cancel();
        float targetAlpha = level > 0 ? 1.0f : 0.45f;
        if (bounceIcon) {
            torchIcon.setScaleX(1.14f);
            torchIcon.setScaleY(1.14f);
            torchIcon.animate()
                    .scaleX(1.0f)
                    .scaleY(1.0f)
                    .alpha(targetAlpha)
                    .setDuration(240L)
                    .setInterpolator(popInterpolator)
                    .start();
        } else {
            torchIcon.setAlpha(targetAlpha);
            torchIcon.setScaleX(1.0f);
            torchIcon.setScaleY(1.0f);
        }
        labelView.setText(TorchController.formatOverlayLabel(level));
    }

    private void applyBlurFlag(boolean enable) {
        if (window == null) return;
        if (enable) {
            window.addFlags(WindowManager.LayoutParams.FLAG_BLUR_BEHIND);
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_BLUR_BEHIND);
        }
    }

    private void setBlurRadius(int radius) {
        if (Build.VERSION.SDK_INT < 31 || window == null) return;
        WindowManager.LayoutParams lp = window.getAttributes();
        if (lp.getBlurBehindRadius() != radius) {
            lp.setBlurBehindRadius(radius);
            window.setAttributes(lp);
        }
    }

    private int blendAlpha(int targetColor, float fraction) {
        int a = Math.round(Color.alpha(targetColor) * Math.max(0f, Math.min(1f, fraction)));
        return Color.argb(a, Color.red(targetColor), Color.green(targetColor), Color.blue(targetColor));
    }

    private void showError(String msg) {
        if (msg == null || msg.isEmpty()) {
            hideError();
            return;
        }
        errorView.setText(msg);
        errorView.setVisibility(View.VISIBLE);
    }

    private void hideError() {
        errorView.setVisibility(View.GONE);
    }
}
