/*
    KWin - the KDE window manager
    This file is part of the KDE project.

    SPDX-FileCopyrightText: 2018, 2021 Vlad Zahorodnii <vlad.zahorodnii@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Copy of KWin's stock "scale" effect, changed in December 2026 to use Material 3 Expressive motion.

"use strict";

const blacklist = {
    // The logout screen has to be animated only by the logout effect.
    "ksmserver ksmserver": [],
    "ksmserver-logout-greeter ksmserver-logout-greeter": [],

    // KDE Plasma splash screen has to be animated only by the login effect.
    "ksplashqml ksplashqml": [],

    "spectacle org.kde.spectacle": ["region-editor"],
};

// Google's expressive motion tokens: damping ratio and stiffness, for a mass of 1.
const DEFAULT_SPATIAL = [0.8, 380];
const DEFAULT_EFFECTS = [1, 1600];
const SEGMENTS = 12;

// Position of a spring released at 0 and settling on 1, after t seconds.
function springAt([damping, stiffness], t) {
    const w = Math.sqrt(stiffness);
    if (damping >= 1) {
        return 1 - (1 + w * t) * Math.exp(-w * t);
    }
    const wd = w * Math.sqrt(1 - damping * damping);
    return 1 - Math.exp(-damping * w * t) * (Math.cos(wd * t) + damping * w / wd * Math.sin(wd * t));
}

// KWin scripts only get Qt's named curves, so build the spring from linear ones.
// All start together, end at successive points in time and are multiplied by KWin.
// Working back from the end, each is chosen so the product meets the spring there.
// (Delayed animations can't do this: KWin runs their time down while they wait.)
function springAnimations(type, spring, from, milliseconds) {
    const time = i => milliseconds * i / SEGMENTS;
    const starts = [];
    for (let i = SEGMENTS - 1; i >= 0; i--) {
        const target = from + (1 - from) * springAt(spring, time(i) / 1000);
        let others = 1;
        for (let j = i + 1; j < SEGMENTS; j++) {
            others *= 1 - (1 - starts[j]) * (1 - time(i) / time(j + 1));
        }
        starts[i] = 1 - (1 - target / others) / (1 - time(i) / time(i + 1));
    }
    return starts.map((start, i) => ({
        type: type,
        from: start,
        to: 1,
        duration: Math.max(1, animationTime(time(i + 1))),
        curve: QEasingCurve.Linear
    }));
}

class SpringEffect {
    constructor() {
        effect.configChanged.connect(this.loadConfig.bind(this));
        effect.animationEnded.connect(this.slotAnimationEnded.bind(this));
        effects.windowAdded.connect(this.slotWindowAdded.bind(this));
        effects.windowClosed.connect(this.slotWindowClosed.bind(this));
        effects.windowDataChanged.connect(this.slotWindowDataChanged.bind(this));

        this.loadConfig();
    }

    loadConfig() {
        // Material's emphasized-accelerate exit: 200ms, close to InCubic.
        this.outDuration = animationTime(200);
        this.inScale = 0.8;
        this.outScale = 0.9;
    }

    static isScaleWindow(window) {
        // We don't want to animate most of plasmashell's windows, yet, some
        // of them we want to, for example, Task Manager Settings window.
        // The problem is that all those window share single window class.
        // So, the only way to decide whether a window should be animated is
        // to use a heuristic: if a window has decoration, then it's most
        // likely a dialog or a settings window so we have to animate it.
        if (window.windowClass == "plasmashell plasmashell"
                || window.windowClass == "plasmashell org.kde.plasmashell") {
            return window.hasDecoration;
        }

        const blacklistedTags = blacklist[window.windowClass];
        if (blacklistedTags && (blacklistedTags.length === 0 || blacklistedTags.includes(window.tag))) {
            return false;
        }

        if (window.hasDecoration) {
            return true;
        }

        // Don't animate combobox popups, tooltips, popup menus, etc.
        if (window.popupWindow) {
            return false;
        }

        // Don't animate the outline and the screenlocker as it looks bad.
        if (window.lockScreen || window.outline) {
            return false;
        }

        // Override-redirect windows are usually used for user interface
        // concepts that are not expected to be animated by this effect.
        if (!window.managed) {
            return false;
        }

        return window.normalWindow || window.dialog;
    }

    setupForcedRoles(window) {
        window.setData(Effect.WindowForceBackgroundContrastRole, true);
        window.setData(Effect.WindowForceBlurRole, true);
    }

    slotAnimationEnded(window) {
        // KWin reports every segment but not which one, so count them.
        if (window.springStepsLeft > 0 && --window.springStepsLeft > 0) {
            return;
        }
        this.cleanupForcedRoles(window);
    }

    cleanupForcedRoles(window) {
        window.setData(Effect.WindowForceBackgroundContrastRole, null);
        window.setData(Effect.WindowForceBlurRole, null);
    }

    slotWindowAdded(window) {
        if (effects.hasActiveFullScreenEffect) {
            return;
        }
        if (!SpringEffect.isScaleWindow(window)) {
            return;
        }
        if (!window.visible) {
            return;
        }
        if (effect.isGrabbed(window, Effect.WindowAddedGrabRole)) {
            return;
        }
        this.setupForcedRoles(window);
        window.springStepsLeft = 2 * SEGMENTS;
        window.scaleInAnimation = animate({
            window: window,
            duration: 1,
            animations: [
                ...springAnimations(Effect.Scale, DEFAULT_SPATIAL, this.inScale, 480),
                ...springAnimations(Effect.Opacity, DEFAULT_EFFECTS, 0, 200)
            ]
        });
    }

    slotWindowClosed(window) {
        if (effects.hasActiveFullScreenEffect) {
            return;
        }
        if (!SpringEffect.isScaleWindow(window)) {
            return;
        }
        if (!window.visible || window.skipsCloseAnimation) {
            return;
        }
        if (effect.isGrabbed(window, Effect.WindowClosedGrabRole)) {
            return;
        }
        if (window.scaleInAnimation) {
            cancel(window.scaleInAnimation);
            delete window.scaleInAnimation;
            window.springStepsLeft = 0;
        }
        this.setupForcedRoles(window);
        window.scaleOutAnimation = animate({
            window: window,
            curve: QEasingCurve.InCubic,
            duration: this.outDuration,
            animations: [
                {
                    type: Effect.Scale,
                    to: this.outScale
                },
                {
                    type: Effect.Opacity,
                    to: 0
                }
            ]
        });
    }

    slotWindowDataChanged(window, role) {
        if (role == Effect.WindowAddedGrabRole) {
            if (window.scaleInAnimation && effect.isGrabbed(window, role)) {
                cancel(window.scaleInAnimation);
                delete window.scaleInAnimation;
                window.springStepsLeft = 0;
                this.cleanupForcedRoles(window);
            }
        } else if (role == Effect.WindowClosedGrabRole) {
            if (window.scaleOutAnimation && effect.isGrabbed(window, role)) {
                cancel(window.scaleOutAnimation);
                delete window.scaleOutAnimation;
                this.cleanupForcedRoles(window);
            }
        }
    }
}

new SpringEffect();
