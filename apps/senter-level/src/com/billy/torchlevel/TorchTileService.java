package com.billy.torchlevel;

import android.app.ActivityOptions;
import android.app.PendingIntent;
import android.content.Intent;
import android.os.Build;
import android.service.quicksettings.Tile;
import android.service.quicksettings.TileService;
import android.util.Log;

public class TorchTileService extends TileService {

    private static final String TAG = "TorchTileService";

    @Override
    public void onStartListening() {
        super.onStartListening();
        updateTile(TorchController.getActiveLevel(this));
    }

    @Override
    public void onClick() {
        super.onClick();
        // ColorOS 17 renders NotificationShade (type=2040, baseLayer=171000) ABOVE
        // TYPE_QS_DIALOG (type=2035, baseLayer=31000), burying showDialog() behind QS blur.
        // Launching TorchControlActivity via startActivityAndCollapse(PendingIntent) collapses
        // QS cleanly so the liquid glass 5-segment pill is 100% visible on every single tap.
        Intent intent = new Intent(this, TorchControlActivity.class);
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_NO_ANIMATION);
        try {
            if (Build.VERSION.SDK_INT >= 34) {
                ActivityOptions opts = ActivityOptions.makeCustomAnimation(this, 0, 0);
                PendingIntent pi = PendingIntent.getActivity(
                        this,
                        0,
                        intent,
                        PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE,
                        opts.toBundle()
                );
                startActivityAndCollapse(pi);
            } else {
                startActivityAndCollapse(intent);
            }
        } catch (Throwable t) {
            Log.e(TAG, "startActivityAndCollapse failed", t);
            try {
                startActivity(intent);
            } catch (Throwable t2) {
                Log.e(TAG, "fallback startActivity failed", t2);
            }
        }
    }

    private void updateTile(int activeLevel) {
        Tile tile = getQsTile();
        if (tile == null) return;
        tile.setLabel("Senter Level");
        tile.setSubtitle(TorchController.formatSubtitle(activeLevel));
        tile.setState(activeLevel > 0 ? Tile.STATE_ACTIVE : Tile.STATE_INACTIVE);
        tile.updateTile();
    }
}
