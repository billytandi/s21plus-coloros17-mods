package com.billy.torchlevel;

import android.app.Activity;
import android.graphics.Color;
import android.os.Build;
import android.os.Bundle;

public class TorchControlActivity extends Activity {

    private ColorOsTorchOverlayController overlayController;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        disableSystemTransitions();

        overlayController = new ColorOsTorchOverlayController(
                this,
                getWindow(),
                () -> {
                    TorchControlActivity.super.finish();
                    overridePendingTransition(0, 0);
                }
        );

        setContentView(overlayController.buildView());
        overlayController.configureWindow();
        overlayController.startEnterAnimation();
    }

    private void disableSystemTransitions() {
        if (Build.VERSION.SDK_INT >= 34) {
            try {
                overrideActivityTransition(OVERRIDE_TRANSITION_OPEN, 0, 0, Color.TRANSPARENT);
                overrideActivityTransition(OVERRIDE_TRANSITION_CLOSE, 0, 0, Color.TRANSPARENT);
                return;
            } catch (Throwable ignored) {}
        }
        overridePendingTransition(0, 0);
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (overlayController != null && !overlayController.isDismissing()) {
            overlayController.refreshFromPrefs();
        }
    }

    @Override
    public void onBackPressed() {
        if (overlayController != null) {
            overlayController.dismissWithAnimation();
        } else {
            super.onBackPressed();
        }
    }

    @Override
    public void finish() {
        if (overlayController != null) {
            overlayController.dismissWithAnimation();
        } else {
            super.finish();
        }
    }

    @Override
    protected void onDestroy() {
        if (overlayController != null) {
            overlayController.release();
            overlayController = null;
        }
        super.onDestroy();
    }
}
