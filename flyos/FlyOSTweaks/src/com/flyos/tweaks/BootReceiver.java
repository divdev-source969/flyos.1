package com.flyos.tweaks;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.provider.Settings;

/**
 * First boot only: enable the FlyOS overlays (also done by overlay/config/config.xml, this is the
 * fallback) and set the default animation scales.
 */
public class BootReceiver extends BroadcastReceiver {
    static final float DEFAULT_ANIM_SCALE = 0.85f;
    static final String[] ANIM_KEYS = {
        "window_animation_scale", "transition_animation_scale", "animator_duration_scale"
    };

    @Override
    public void onReceive(Context context, Intent intent) {
        SharedPreferences prefs = context.getSharedPreferences("flyos", Context.MODE_PRIVATE);
        if (prefs.getBoolean("defaults_applied", false)) return;
        boolean ok = true;

        Overlays ov = new Overlays(context);
        if (ov.available()) {
            for (Tweak t : Tweak.ALL) {
                for (String pkg : t.overlays) {
                    if (ov.isInstalled(pkg) && ov.isEnabled(pkg) != t.defaultOn
                            && ov.setEnabled(pkg, t.defaultOn) != null) {
                        ok = false;
                    }
                }
            }
        }

        try {
            for (String k : ANIM_KEYS) {
                Settings.Global.putString(context.getContentResolver(), k,
                        String.format(java.util.Locale.US, "%.2f", DEFAULT_ANIM_SCALE));
            }
        } catch (SecurityException e) {
            ok = false;
        }

        if (ok) prefs.edit().putBoolean("defaults_applied", true).apply();
    }
}
