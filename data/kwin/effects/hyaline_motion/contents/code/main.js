// SPDX-License-Identifier: GPL-3.0-or-later
"use strict";

// Transform and opacity only, so every frame is composited without repainting the window.
// animationTime() is asked every time, so the system animation speed (or "off") applies at once.
const OPEN = 280;
const CLOSE = 150;

let style; // "spring", "soft" or "none"
let hideLevels; // the island shows volume and brightness, so Plasma's popup for them must not
function readStyle() {
    style = effect.readConfig("Style", "spring");
    hideLevels = String(effect.readConfig("HideLevels", false)) === "true";
}
readStyle();
effect.configChanged.connect(readStyle);

function wanted(w) {
    if (style === "none" || effects.hasActiveFullScreenEffect || !w.visible || w.lockScreen || w.outline || w.popupWindow) {
        return false;
    }
    if (/^(ksmserver|ksplashqml|spectacle)/.test(w.windowClass)) {
        return false;
    }
    // Panels and applet popups animate themselves; only plasmashell's real windows have a titlebar.
    if (w.windowClass.startsWith("plasmashell")) {
        return w.hasDecoration;
    }
    return w.hasDecoration || (w.managed && (w.normalWindow || w.dialog));
}

function release(w) {
    w.setData(Effect.WindowForceBlurRole, null);
}

effect.animationEnded.connect(release);

// KWin puts a fullscreen window over the panels while it is active, or while the active window is on another screen.
function barCovered() {
    const active = effects.activeWindow;
    return Boolean(active) && effects.stackingOrder.some(w => w.fullScreen && w.onCurrentDesktop && !w.minimized && (w === active || w.screen !== active.screen));
}

effects.windowAdded.connect(w => {
    // Where the bar with the island may be out of sight the popup stays.
    if (hideLevels && w.onScreenDisplay && w.windowClass.startsWith("plasmashell") && !barCovered()) {
        // keepAlive: otherwise KWin holds on to every popup that closes, with its picture, and after a few plasmashell waits forever for a free one.
        set({ window: w, duration: 1, keepAlive: false, type: Effect.Opacity, from: 0, to: 0 });
        return;
    }
    if (!wanted(w) || effect.isGrabbed(w, Effect.WindowAddedGrabRole)) {
        return;
    }
    w.setData(Effect.WindowForceBlurRole, true);
    // One duration for both: the first animation to end takes the blur away.
    w.hyalineOpen = animate({ window: w, duration: animationTime(OPEN), animations: [
        { type: Effect.Scale, curve: style === "soft" ? QEasingCurve.OutCubic : QEasingCurve.OutBack, from: style === "soft" ? 0.98 : 0.94 },
        { type: Effect.Opacity, curve: QEasingCurve.OutQuint, from: 0 }
    ] });
});

effects.windowClosed.connect(w => {
    if (!wanted(w) || w.skipsCloseAnimation || effect.isGrabbed(w, Effect.WindowClosedGrabRole)) {
        return;
    }
    if (w.hyalineOpen) {
        cancel(w.hyalineOpen);
        delete w.hyalineOpen;
    }
    w.setData(Effect.WindowForceBlurRole, true);
    w.hyalineClose = animate({
        window: w, duration: animationTime(CLOSE), curve: QEasingCurve.InCubic,
        animations: [{ type: Effect.Scale, to: 0.96 }, { type: Effect.Opacity, to: 0 }]
    });
});

// Another effect took the window over: let go of it.
effects.windowDataChanged.connect((w, role) => {
    if (role === Effect.WindowAddedGrabRole && w.hyalineOpen && effect.isGrabbed(w, role)) {
        cancel(w.hyalineOpen);
        delete w.hyalineOpen;
        release(w);
    } else if (role === Effect.WindowClosedGrabRole && w.hyalineClose && effect.isGrabbed(w, role)) {
        cancel(w.hyalineClose);
        delete w.hyalineClose;
        release(w);
    }
});
