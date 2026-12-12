package com.flyos.tweaks;

/** One user-facing switch that controls one or more overlay packages. */
final class Tweak {
    final String title;
    final String subtitle;
    final String group;        // non-null: only one tweak of the group may be on (radio behaviour)
    final boolean defaultOn;
    final String[] overlays;

    Tweak(String title, String subtitle, String group, boolean defaultOn, String... overlays) {
        this.title = title;
        this.subtitle = subtitle;
        this.group = group;
        this.defaultOn = defaultOn;
        this.overlays = overlays;
    }

    static final Tweak[] ALL = new Tweak[] {
        new Tweak("Squircle tiles", "Squircle icon shape behind quick-settings tiles",
                null, true, "com.flyos.overlay.tiles"),
        new Tweak("Compact tiles", "4 small squircles per row",
                "layout", true, "com.flyos.overlay.cols4"),
        new Tweak("Wide tiles", "2 big squircles per row",
                "layout", false, "com.flyos.overlay.cols2"),
        new Tweak("Glass QS panel", "iOS 16-style opaque glass panel",
                null, true, "com.flyos.overlay.panel"),
        new Tweak("Big clock", "Larger lockscreen clock",
                "clock", false, "com.flyos.overlay.clockbig"),
        new Tweak("Heavy clock", "Largest, black-weight lockscreen clock",
                "clock", true, "com.flyos.overlay.clockheavy"),
        new Tweak("Fast animations", "Shorter system animation durations",
                null, true, "com.flyos.overlay.anim"),
    };
}
