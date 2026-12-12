package com.flyos.tweaks;

import android.content.Context;
import android.os.Process;
import android.os.UserHandle;

import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;

/** Thin reflection wrapper around the system OverlayManager (hidden/system API). */
final class Overlays {
    private final Object mOm;
    private final UserHandle mUser = Process.myUserHandle();

    Overlays(Context context) {
        Object om = null;
        try {
            om = context.getSystemService("overlay");
        } catch (Throwable ignored) {
        }
        mOm = om;
    }

    boolean available() {
        return mOm != null;
    }

    private Object info(String pkg) throws Exception {
        Method m = mOm.getClass().getMethod("getOverlayInfo", String.class, UserHandle.class);
        return m.invoke(mOm, pkg, mUser);
    }

    boolean isInstalled(String pkg) {
        if (mOm == null) return false;
        try {
            return info(pkg) != null;
        } catch (Throwable t) {
            return false;
        }
    }

    boolean isEnabled(String pkg) {
        if (mOm == null) return false;
        try {
            Object i = info(pkg);
            if (i == null) return false;
            Object r = i.getClass().getMethod("isEnabled").invoke(i);
            return r instanceof Boolean && (Boolean) r;
        } catch (Throwable t) {
            return false;
        }
    }

    /** Returns null on success, or an error message. */
    String setEnabled(String pkg, boolean enable) {
        if (mOm == null) return "Overlay service unavailable";
        try {
            Method m = mOm.getClass().getMethod("setEnabled", String.class, boolean.class,
                    UserHandle.class);
            Object r = m.invoke(mOm, pkg, enable, mUser);
            if (r instanceof Boolean && !((Boolean) r)) return "Refused: " + pkg;
            return null;
        } catch (InvocationTargetException e) {
            Throwable c = e.getCause() != null ? e.getCause() : e;
            return pkg + ": " + c.getMessage();
        } catch (Throwable t) {
            return pkg + ": " + t;
        }
    }
}
