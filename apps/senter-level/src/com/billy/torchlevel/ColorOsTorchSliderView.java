package com.billy.torchlevel;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.LinearGradient;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.RectF;
import android.graphics.Shader;
import android.os.SystemClock;
import android.util.TypedValue;
import android.view.HapticFeedbackConstants;
import android.view.MotionEvent;
import android.view.View;

public class ColorOsTorchSliderView extends View {

    public interface OnLevelChangeListener {
        void onLevelChanged(int level, boolean fromUser);
    }

    private static final int SEGMENT_COUNT = 5;
    private static final float FILL_STIFFNESS = 380f;
    private static final float FILL_DAMPING = 22f;
    private static final float WOBBLE_STIFFNESS = 320f;
    private static final float WOBBLE_DAMPING = 15f;
    private static final float MAX_ROTATION_DEG = 1.8f;

    private final Paint basePaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint fillPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint sheenPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint glowPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint divDarkPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint divLightPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint rimPaint = new Paint(Paint.ANTI_ALIAS_FLAG);

    private final Path clipPath = new Path();
    private final RectF pillRect = new RectF();

    private final float cornerRadiusPx;
    private final float rimWidthPx;
    private final float divDarkPx;
    private final float divLightPx;
    private final float bounceOffsetPx;

    private int targetLevel = 0;
    private int touchStartLevel = 0;
    private int lastEdgeDir = 0;
    private float downY = 0f;
    private boolean didDrag = false;
    private OnLevelChangeListener listener;

    // Damped spring state (auto-stops when settled -> 0% idle CPU)
    private float animLevel = 0f;
    private float velLevel = 0f;

    private float wobblePos = 0f;   // signed impulse (+up / -down)
    private float wobbleVel = 0f;
    private float tiltPos = 0f;     // subtle rotation impulse (deg)
    private float tiltVel = 0f;

    private boolean springRunning = false;
    private long lastFrameMs = 0L;

    private final Runnable springTicker = new Runnable() {
        @Override
        public void run() {
            long now = SystemClock.uptimeMillis();
            float dt = (now - lastFrameMs) / 1000f;
            lastFrameMs = now;
            if (dt <= 0f) dt = 1f / 120f;
            if (dt > 0.033f) dt = 0.033f;

            // 1. Fluid fill spring
            float dispL = targetLevel - animLevel;
            float accL = dispL * FILL_STIFFNESS - velLevel * FILL_DAMPING;
            velLevel += accL * dt;
            animLevel += velLevel * dt;

            // 2. Squash/stretch + vertical bounce spring
            float accW = -wobblePos * WOBBLE_STIFFNESS - wobbleVel * WOBBLE_DAMPING;
            wobbleVel += accW * dt;
            wobblePos += wobbleVel * dt;

            // 3. Subtle organic tilt spring
            float accT = -tiltPos * WOBBLE_STIFFNESS - tiltVel * (WOBBLE_DAMPING + 2f);
            tiltVel += accT * dt;
            tiltPos += tiltVel * dt;

            // Apply capsule transform (squash & stretch + bounce + max ±1.8° tilt)
            float squash = Math.max(-0.07f, Math.min(0.07f, wobblePos * 0.045f));
            setScaleX(1f - squash * 0.55f);
            setScaleY(1f + squash);
            setTranslationY(-wobblePos * bounceOffsetPx);
            setRotation(Math.max(-MAX_ROTATION_DEG, Math.min(MAX_ROTATION_DEG, tiltPos)));

            invalidate();

            boolean fillSettled = Math.abs(dispL) < 0.004f && Math.abs(velLevel) < 0.01f;
            boolean wobbleSettled = Math.abs(wobblePos) < 0.003f && Math.abs(wobbleVel) < 0.01f;
            boolean tiltSettled = Math.abs(tiltPos) < 0.005f && Math.abs(tiltVel) < 0.01f;

            if (fillSettled && wobbleSettled && tiltSettled) {
                animLevel = targetLevel;
                velLevel = 0f;
                wobblePos = 0f;
                wobbleVel = 0f;
                tiltPos = 0f;
                tiltVel = 0f;
                setScaleX(1f);
                setScaleY(1f);
                setTranslationY(0f);
                setRotation(0f);
                springRunning = false;
                invalidate();
            } else {
                postOnAnimation(this);
            }
        }
    };

    public ColorOsTorchSliderView(Context context) {
        super(context);
        cornerRadiusPx = dp(38f);
        rimWidthPx = dp(1.2f);
        divDarkPx = dp(0.8f);
        divLightPx = dp(0.5f);
        bounceOffsetPx = dp(5.5f);

        basePaint.setStyle(Paint.Style.FILL);
        fillPaint.setStyle(Paint.Style.FILL);
        sheenPaint.setStyle(Paint.Style.FILL);
        glowPaint.setStyle(Paint.Style.FILL);

        divDarkPaint.setStyle(Paint.Style.STROKE);
        divDarkPaint.setColor(Color.parseColor("#2E000000"));
        divDarkPaint.setStrokeWidth(divDarkPx);

        divLightPaint.setStyle(Paint.Style.STROKE);
        divLightPaint.setColor(Color.parseColor("#18FFFFFF"));
        divLightPaint.setStrokeWidth(divLightPx);

        rimPaint.setStyle(Paint.Style.STROKE);
        rimPaint.setStrokeWidth(rimWidthPx);

        setClickable(true);
    }

    private float dp(float v) {
        return TypedValue.applyDimension(
                TypedValue.COMPLEX_UNIT_DIP, v, getResources().getDisplayMetrics()
        );
    }

    public void setOnLevelChangeListener(OnLevelChangeListener l) {
        this.listener = l;
    }

    public void setLevel(int newLevel, boolean notify) {
        int clamped = Math.max(0, Math.min(SEGMENT_COUNT, newLevel));
        if (clamped == targetLevel && Math.abs(animLevel - clamped) < 0.01f) {
            return;
        }
        int delta = clamped - targetLevel;
        targetLevel = clamped;
        if (notify) {
            impulse(delta >= 0 ? 1f : -1f, delta == 0 ? 0f : (delta > 0 ? 1.1f : -1.1f));
            ensureSpringRunning();
            if (listener != null) {
                listener.onLevelChanged(clamped, false);
            }
        } else {
            // Instant sync (e.g. initial open / error rollback)
            animLevel = clamped;
            velLevel = 0f;
            wobblePos = 0f;
            wobbleVel = 0f;
            tiltPos = 0f;
            tiltVel = 0f;
            setScaleX(1f);
            setScaleY(1f);
            setTranslationY(0f);
            setRotation(0f);
            invalidate();
        }
    }

    public int getLevel() {
        return targetLevel;
    }

    private void impulse(float dir, float tiltDir) {
        wobbleVel += dir * 8.5f;
        tiltVel += tiltDir * 14f;
        ensureSpringRunning();
    }

    private void ensureSpringRunning() {
        if (!springRunning) {
            springRunning = true;
            lastFrameMs = SystemClock.uptimeMillis();
            postOnAnimation(springTicker);
        }
    }

    @Override
    protected void onDetachedFromWindow() {
        removeCallbacks(springTicker);
        springRunning = false;
        super.onDetachedFromWindow();
    }

    @Override
    protected void onSizeChanged(int w, int h, int oldw, int oldh) {
        super.onSizeChanged(w, h, oldw, oldh);
        if (w <= 0 || h <= 0) return;

        float inset = rimWidthPx * 0.5f;
        pillRect.set(inset, inset, w - inset, h - inset);
        clipPath.reset();
        clipPath.addRoundRect(pillRect, cornerRadiusPx, cornerRadiusPx, Path.Direction.CW);

        // Set pivot at bottom-center for organic ColorOS-like lift & sway
        setPivotX(w * 0.5f);
        setPivotY(h * 0.65f);

        // 1. Dark frosted liquid glass base
        basePaint.setShader(new LinearGradient(
                0f, 0f, 0f, h,
                Color.parseColor("#8A2C3038"),
                Color.parseColor("#681D2026"),
                Shader.TileMode.CLAMP
        ));

        // 2. Frosted liquid white active fill
        fillPaint.setShader(new LinearGradient(
                0f, 0f, 0f, h,
                Color.parseColor("#F5FFFFFF"),
                Color.parseColor("#DCF0F5FF"),
                Shader.TileMode.CLAMP
        ));

        // 3. Diagonal top-left specular glass sheen
        sheenPaint.setShader(new LinearGradient(
                0f, 0f, w * 0.85f, h * 0.55f,
                new int[]{
                        Color.parseColor("#55FFFFFF"),
                        Color.parseColor("#18FFFFFF"),
                        Color.parseColor("#00FFFFFF")
                },
                new float[]{0f, 0.35f, 1f},
                Shader.TileMode.CLAMP
        ));

        // 4. Liquid glass refraction rim border
        rimPaint.setShader(new LinearGradient(
                0f, 0f, w, h,
                new int[]{
                        Color.parseColor("#70FFFFFF"),
                        Color.parseColor("#1AFFFFFF"),
                        Color.parseColor("#45FFFFFF")
                },
                new float[]{0f, 0.5f, 1f},
                Shader.TileMode.CLAMP
        ));
    }

    @Override
    protected void onDraw(Canvas canvas) {
        super.onDraw(canvas);
        float w = getWidth();
        float h = getHeight();
        if (w <= 0f || h <= 0f) return;

        float segH = h / SEGMENT_COUNT;

        int save = canvas.save();
        canvas.clipPath(clipPath);

        // Layer 1: Dark translucent glass body
        canvas.drawRect(0f, 0f, w, h, basePaint);

        // Layer 2: Spring-animated liquid fill from bottom
        float clampedVisual = Math.max(0f, Math.min(SEGMENT_COUNT + 0.14f, animLevel));
        if (clampedVisual > 0.004f) {
            float fillTop = h - (clampedVisual / SEGMENT_COUNT) * h;
            canvas.drawRect(0f, fillTop, w, h, fillPaint);

            // Soft inner glow crest along liquid top edge
            float glowH = dp(18f);
            glowPaint.setShader(new LinearGradient(
                    0f, fillTop, 0f, fillTop + glowH,
                    Color.parseColor("#66FFFFFF"),
                    Color.parseColor("#00FFFFFF"),
                    Shader.TileMode.CLAMP
            ));
            canvas.drawRect(0f, fillTop, w, fillTop + glowH, glowPaint);
        }

        // Layer 3: Subtle specular glass sheen (top-left reflection)
        canvas.drawRect(0f, 0f, w, h, sheenPaint);

        // Layer 4: 4 etched horizontal dividers (dark groove + thin white highlight)
        for (int i = 1; i < SEGMENT_COUNT; i++) {
            float y = i * segH;
            canvas.drawLine(0f, y, w, y, divDarkPaint);
            canvas.drawLine(0f, y + divDarkPx, w, y + divDarkPx, divLightPaint);
        }

        canvas.restoreToCount(save);

        // Layer 5: Diagonal refraction outer glass rim
        canvas.drawRoundRect(pillRect, cornerRadiusPx, cornerRadiusPx, rimPaint);
    }

    private int yToLevel(float y) {
        float h = getHeight();
        if (h <= 0f) return targetLevel;
        if (y >= h) return 0;
        if (y <= 0f) return SEGMENT_COUNT;
        float ratioFromBottom = 1f - (y / h);
        int lv = (int) Math.floor(ratioFromBottom * SEGMENT_COUNT) + 1;
        return Math.max(1, Math.min(SEGMENT_COUNT, lv));
    }

    private void applyUserLevel(int newLevel, float touchX) {
        int clamped = Math.max(0, Math.min(SEGMENT_COUNT, newLevel));
        if (clamped != targetLevel) {
            int delta = clamped - targetLevel;
            targetLevel = clamped;
            float horizBias = getWidth() > 0 ? ((touchX / getWidth()) - 0.5f) * 2f : 0f;
            impulse(delta > 0 ? 1.15f : -1.15f, (delta > 0 ? 1f : -1f) * (0.9f + Math.abs(horizBias) * 0.5f));
            performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK);
            if (listener != null) {
                listener.onLevelChanged(clamped, true);
            }
        }
    }

    @Override
    public boolean onTouchEvent(MotionEvent event) {
        float x = event.getX();
        float y = event.getY();
        switch (event.getActionMasked()) {
            case MotionEvent.ACTION_DOWN:
                if (getParent() != null) {
                    getParent().requestDisallowInterceptTouchEvent(true);
                }
                touchStartLevel = targetLevel;
                downY = y;
                didDrag = false;
                lastEdgeDir = 0;
                return true;

            case MotionEvent.ACTION_MOVE: {
                if (Math.abs(y - downY) > dp(6f)) {
                    didDrag = true;
                }
                if (didDrag) {
                    int next = yToLevel(y);
                    applyUserLevel(next, x);
                    // Elastic edge bounce when dragging past top (Lv 5) or bottom (OFF)
                    if (y < -dp(8f) && lastEdgeDir != 1) {
                        lastEdgeDir = 1;
                        impulse(0.95f, 0.8f);
                    } else if (y > getHeight() + dp(8f) && lastEdgeDir != -1) {
                        lastEdgeDir = -1;
                        impulse(-0.95f, -0.8f);
                    } else if (y >= 0f && y <= getHeight()) {
                        lastEdgeDir = 0;
                    }
                }
                return true;
            }

            case MotionEvent.ACTION_UP: {
                if (!didDrag) {
                    int tapped = yToLevel(y);
                    if (tapped == 1 && touchStartLevel == 1) {
                        applyUserLevel(0, x);
                    } else {
                        applyUserLevel(tapped, x);
                    }
                }
                performClick();
                return true;
            }

            case MotionEvent.ACTION_CANCEL:
                return true;

            default:
                return super.onTouchEvent(event);
        }
    }

    @Override
    public boolean performClick() {
        return super.performClick();
    }
}
