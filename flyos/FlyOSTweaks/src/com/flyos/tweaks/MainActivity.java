package com.flyos.tweaks;

import android.app.Activity;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.provider.Settings;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import java.util.Locale;

public class MainActivity extends Activity {
    private static final int BG = 0xFF0B0C10;
    private static final int CARD = 0xFF15171E;
    private static final int PILL_OFF = 0xFF2A2D38;
    private static final int ACCENT = 0xFF5B8CFF;
    private static final int GOOD = 0xFF2BD9A0;
    private static final int TEXT = 0xFFF2F4FA;
    private static final int SUBTEXT = 0xFF8D93A5;

    private static final String[] ANIM_KEYS = {
        "window_animation_scale", "transition_animation_scale", "animator_duration_scale"
    };
    private static final String[] ANIM_LABELS = {
        "Window animations", "Transitions", "Animator duration"
    };

    private Overlays mOverlays;
    private LinearLayout mRoot;
    private TextView mStatus;
    private float mDensity;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        mDensity = getResources().getDisplayMetrics().density;
        mOverlays = new Overlays(this);
        getWindow().setStatusBarColor(BG);
        getWindow().setNavigationBarColor(BG);
        build();
    }

    @Override
    protected void onResume() {
        super.onResume();
        build();
    }

    private int dp(int v) {
        return Math.round(v * mDensity);
    }

    private GradientDrawable round(int color, int radiusDp) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(color);
        d.setCornerRadius(dp(radiusDp));
        return d;
    }

    private TextView text(String s, int sp, int color, boolean bold) {
        TextView t = new TextView(this);
        t.setText(s);
        t.setTextSize(sp);
        t.setTextColor(color);
        if (bold) t.setTypeface(Typeface.DEFAULT_BOLD);
        return t;
    }

    /** Opaque rounded pill button. */
    private TextView pill(String label, int fill, int textColor, View.OnClickListener l) {
        TextView t = text(label, 14, textColor, true);
        t.setGravity(Gravity.CENTER);
        t.setPadding(dp(18), dp(10), dp(18), dp(10));
        t.setBackground(round(fill, 40));
        t.setClickable(true);
        t.setOnClickListener(l);
        return t;
    }

    private LinearLayout card() {
        LinearLayout c = new LinearLayout(this);
        c.setOrientation(LinearLayout.VERTICAL);
        c.setBackground(round(CARD, 28));
        c.setPadding(dp(18), dp(16), dp(18), dp(16));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.setMargins(0, 0, 0, dp(14));
        c.setLayoutParams(lp);
        return c;
    }

    private void build() {
        ScrollView sv = new ScrollView(this);
        sv.setBackgroundColor(BG);
        sv.setFillViewport(true);
        mRoot = new LinearLayout(this);
        mRoot.setOrientation(LinearLayout.VERTICAL);
        mRoot.setPadding(dp(18), dp(40), dp(18), dp(28));
        sv.addView(mRoot, new ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));

        TextView title = text("FlyOS Tweaks", 30, TEXT, true);
        mRoot.addView(title);
        TextView sub = text("Manage the FlyOS look and feel", 14, SUBTEXT, false);
        sub.setPadding(0, dp(2), 0, dp(18));
        mRoot.addView(sub);

        // ---- Interface switches ----
        mRoot.addView(sectionTitle("Interface"));
        LinearLayout ui = card();
        for (int i = 0; i < Tweak.ALL.length; i++) {
            ui.addView(tweakRow(Tweak.ALL[i]));
            if (i < Tweak.ALL.length - 1) ui.addView(spacer(12));
        }
        mRoot.addView(ui);

        // ---- Animation speed ----
        mRoot.addView(sectionTitle("Animation speed"));
        LinearLayout an = card();
        for (int i = 0; i < ANIM_KEYS.length; i++) {
            an.addView(animRow(ANIM_LABELS[i], ANIM_KEYS[i]));
            an.addView(spacer(10));
        }
        LinearLayout presets = new LinearLayout(this);
        presets.setOrientation(LinearLayout.HORIZONTAL);
        addPreset(presets, "Off", 0f);
        addPreset(presets, "0.5x", 0.5f);
        addPreset(presets, "0.85x", 0.85f);
        addPreset(presets, "1x", 1f);
        an.addView(presets);
        mRoot.addView(an);

        // ---- Actions ----
        LinearLayout actions = new LinearLayout(this);
        actions.setOrientation(LinearLayout.HORIZONTAL);
        TextView apply = pill("Apply FlyOS defaults", ACCENT, Color.WHITE, v -> applyDefaults());
        TextView reset = pill("Reset all", PILL_OFF, TEXT, v -> resetAll());
        LinearLayout.LayoutParams lpa = new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lpa.setMargins(0, 0, dp(8), 0);
        LinearLayout.LayoutParams lpb = new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        actions.addView(apply, lpa);
        actions.addView(reset, lpb);
        mRoot.addView(actions);

        mStatus = text(mOverlays.available()
                ? "Overlay service ready. SystemUI restarts when you change a look switch."
                : "Overlay service unavailable on this build.", 12, SUBTEXT, false);
        mStatus.setPadding(dp(4), dp(14), dp(4), 0);
        mRoot.addView(mStatus);

        setContentView(sv);
    }

    private View sectionTitle(String s) {
        TextView t = text(s.toUpperCase(Locale.ROOT), 12, SUBTEXT, true);
        t.setLetterSpacing(0.12f);
        t.setPadding(dp(6), dp(4), 0, dp(8));
        return t;
    }

    private View spacer(int h) {
        View v = new View(this);
        v.setLayoutParams(new LinearLayout.LayoutParams(1, dp(h)));
        return v;
    }

    private View tweakRow(final Tweak tweak) {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);

        LinearLayout labels = new LinearLayout(this);
        labels.setOrientation(LinearLayout.VERTICAL);
        labels.addView(text(tweak.title, 16, TEXT, true));
        labels.addView(text(tweak.subtitle, 12, SUBTEXT, false));
        row.addView(labels, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        boolean installed = mOverlays.isInstalled(tweak.overlays[0]);
        boolean on = installed && mOverlays.isEnabled(tweak.overlays[0]);
        String label = !installed ? "N/A" : (on ? "ON" : "OFF");
        TextView pill = pill(label, on ? GOOD : PILL_OFF, on ? 0xFF06251C : TEXT, null);
        pill.setMinWidth(dp(72));
        if (installed) {
            pill.setOnClickListener(v -> toggle(tweak, !isOn(tweak)));
        }
        row.addView(pill);
        return row;
    }

    private boolean isOn(Tweak t) {
        return mOverlays.isEnabled(t.overlays[0]);
    }

    private void toggle(final Tweak t, final boolean enable) {
        new Thread(() -> {
            StringBuilder err = new StringBuilder();
            if (enable && t.group != null) {
                for (Tweak o : Tweak.ALL) {
                    if (o != t && t.group.equals(o.group)) {
                        for (String pkg : o.overlays) {
                            if (mOverlays.isEnabled(pkg)) mOverlays.setEnabled(pkg, false);
                        }
                    }
                }
            }
            for (String pkg : t.overlays) {
                String e = mOverlays.setEnabled(pkg, enable);
                if (e != null) err.append(e).append('\n');
            }
            final String msg = err.toString().trim();
            runOnUiThread(() -> {
                if (!msg.isEmpty()) Toast.makeText(this, msg, Toast.LENGTH_LONG).show();
                build();
            });
        }).start();
    }

    private float getScale(String key) {
        return Settings.Global.getFloat(getContentResolver(), key, 1f);
    }

    private boolean setScale(String key, float v) {
        try {
            Settings.Global.putString(getContentResolver(), key,
                    String.format(Locale.US, "%.2f", v));
            return true;
        } catch (SecurityException e) {
            Toast.makeText(this, "No permission to write settings", Toast.LENGTH_LONG).show();
            return false;
        }
    }

    private View animRow(String label, final String key) {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.addView(text(label, 15, TEXT, false), new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        final TextView value = text(String.format(Locale.US, "%.2fx", getScale(key)), 15, TEXT, true);
        value.setMinWidth(dp(56));
        value.setGravity(Gravity.CENTER);

        row.addView(pill("-", PILL_OFF, TEXT, v -> {
            float n = Math.max(0f, getScale(key) - 0.25f);
            if (setScale(key, n)) value.setText(String.format(Locale.US, "%.2fx", n));
        }));
        row.addView(value);
        row.addView(pill("+", PILL_OFF, TEXT, v -> {
            float n = Math.min(3f, getScale(key) + 0.25f);
            if (setScale(key, n)) value.setText(String.format(Locale.US, "%.2fx", n));
        }));
        return row;
    }

    private void addPreset(LinearLayout parent, String label, final float scale) {
        TextView p = pill(label, PILL_OFF, TEXT, v -> {
            for (String k : ANIM_KEYS) setScale(k, scale);
            build();
        });
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp.setMargins(0, 0, dp(6), 0);
        parent.addView(p, lp);
    }

    private void applyDefaults() {
        new Thread(() -> {
            for (Tweak t : Tweak.ALL)
                for (String pkg : t.overlays) mOverlays.setEnabled(pkg, t.defaultOn);
            for (String k : ANIM_KEYS) setScale(k, 0.85f);
            runOnUiThread(this::build);
        }).start();
    }

    private void resetAll() {
        new Thread(() -> {
            for (Tweak t : Tweak.ALL)
                for (String pkg : t.overlays) mOverlays.setEnabled(pkg, false);
            for (String k : ANIM_KEYS) setScale(k, 1f);
            runOnUiThread(this::build);
        }).start();
    }
}
