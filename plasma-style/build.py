#!/usr/bin/env python3
"""Build the "m3e" Plasma style: build.py OUT_DIR. Anything not drawn here falls back to Breeze."""
import gzip, json, sys
from pathlib import Path

CLASSES = ["Text", "Background", "Highlight", "ButtonBackground", "NeutralText", "PositiveText"]
EDGE = 32      # length of the stretched middle part of a frame
SHADOW = 10    # same shadow reach as Breeze
# Breeze's shadow falloff: (px outside the frame, opacity)
FALLOFF = [(0, .2), (10 / 3, .1), (5, .05), (35 / 6, .025), (SHADOW, 0)]


class Svg:
    def __init__(self):
        self.body, self.defs, self.y = [], [], 0

    def add(self, id, x, y, inner):
        self.body.append(f'<g id="{id}" transform="translate({x},{y})">{inner}</g>')

    def rect(self, id, w, h, x=0, y=None, style="fill:#000;fill-opacity:1", cls=""):
        y = self.y if y is None else y
        self.body.append(f'<rect id="{id}" x="{x}" y="{y}" width="{w}" height="{h}" style="{style}" class="{cls}"/>')

    def frame(self, prefix, r, fills, ring=None, margins=None, insets=False, pad=0):
        """Nine tiles. fills: [(class, opacity)] painted in order; ring: (class, opacity, width); pad: empty rim."""
        p = prefix + "-" if prefix else ""
        y0, t = self.y, r + pad
        far = t + EDGE

        def paint(shape, strip):
            out = "".join(f'<{shape} class="ColorScheme-{c}" style="fill:currentColor;fill-opacity:{o}"/>'
                          for c, o in fills)
            if ring and strip:
                out += f'<{strip} class="ColorScheme-{ring[0]}" style="fill:currentColor;fill-opacity:{ring[1]}"/>'
            return out

        b = ring[2] if ring else 0
        quarter = f'path d="M0,{r} A{r},{r} 0 0 1 {r},0 L{r},{r} Z"'
        arc = f'path d="M0,{r} A{r},{r} 0 0 1 {r},0 L{r},{b} A{r-b},{r-b} 0 0 0 {b},{r} Z"'

        def tile(name, x, y, w, h, inner):
            # with a rim, a near-invisible rect keeps the tile its full size
            rim = f'<rect width="{w}" height="{h}" style="fill:#000;fill-opacity:.001"/>' if pad else ""
            self.add(p + name, x, y0 + y, rim + inner)

        for name, x, y, turn in (("topleft", 0, 0, 0), ("topright", far, 0, 90),
                                 ("bottomright", far, far, 180), ("bottomleft", 0, far, 270)):
            tile(name, x, y, t, t, f'<g transform="rotate({turn},{t/2},{t/2}) translate({pad},{pad})">{paint(quarter, arc)}</g>')

        def box(w, h, x=0, y=0):
            return f'rect x="{x}" y="{y}" width="{w}" height="{h}"'
        tile("top", t, 0, EDGE, t, paint(box(EDGE, r, 0, pad), box(EDGE, b, 0, pad)))
        tile("bottom", t, far, EDGE, t, paint(box(EDGE, r), box(EDGE, b, 0, r - b)))
        tile("left", 0, t, t, EDGE, paint(box(r, EDGE, pad), box(b, EDGE, pad)))
        tile("right", far, t, t, EDGE, paint(box(r, EDGE), box(b, EDGE, r - b)))
        tile("center", t, t, EDGE, EDGE, paint(box(EDGE, EDGE), None))
        if margins is not None:
            self.hints(p, margins)
        if insets:
            self.hints(p, (0, 0, 0, 0), "inset")
        self.y += far + t + 8

    def bar(self, prefix, r, pad, c, h=3, gap=1):
        """A frame that is only a thin bar along the bottom, inside a tile of radius r and rim pad."""
        p, y0, t = prefix + "-", self.y, r + pad
        far, inset = t + EDGE, r * 2 // 3  # inset: clear of the rounded corner across the bar's height
        y = r - gap - h
        fill = f'class="ColorScheme-{c}" style="fill:currentColor;fill-opacity:1"'
        for name, x, ty, w, bx, bw in (("topleft", 0, 0, t, 0, 0), ("top", t, 0, EDGE, 0, 0), ("topright", far, 0, t, 0, 0),
                                       ("left", 0, t, t, 0, 0), ("center", t, t, EDGE, 0, 0), ("right", far, t, t, 0, 0),
                                       ("bottomleft", 0, far, t, pad + inset, t - pad - inset),
                                       ("bottom", t, far, EDGE, 0, EDGE), ("bottomright", far, far, t, 0, r - inset)):
            th = EDGE if ty == t else t
            inner = f'<rect width="{w}" height="{th}" style="fill:#000;fill-opacity:.001"/>'  # keeps the tile its full size
            if bw:
                inner += f'<rect x="{bx}" y="{y}" width="{bw}" height="{h}" {fill}/>'
            self.add(p + name, x, y0 + ty, inner)
        self.y += far + t + 8

    def hints(self, p, m, kind="margin"):
        left, top, right, bottom = m
        for side, w, h in (("left", left, 2), ("right", right, 2), ("top", 2, top), ("bottom", 2, bottom)):
            # Qt ignores zero-size shapes and would fall back to the corner size
            self.rect(f"{p}hint-{side}-{kind}", w or .001, h or .001, x=-40)

    def shadow(self, r):
        t, far, y0 = SHADOW + r, SHADOW + r + EDGE, self.y
        # Nothing is painted under the frame itself: it would show through translucent pop-ups
        radial = [((r - .5) / t, 0)] + [((r + d) / t, o) for d, o in FALLOFF]
        linear = [(d / SHADOW, o) for d, o in FALLOFF]

        def grad(id, tag, attrs, stops):
            s = "".join(f'<stop offset="{f:.4f}" style="stop-color:#000;stop-opacity:{o}"/>' for f, o in stops)
            self.defs.append(f'<{tag} id="{id}" gradientUnits="userSpaceOnUse" {attrs}>{s}</{tag}>')

        for name, x, y, cx, cy in (("topleft", 0, 0, t, t), ("topright", far, 0, 0, t),
                                   ("bottomleft", 0, far, t, 0), ("bottomright", far, far, 0, 0)):
            grad("g-" + name, "radialGradient", f'cx="{cx}" cy="{cy}" fx="{cx}" fy="{cy}" r="{t}"', radial)
            self.add("shadow-" + name, x, y0 + y, f'<rect width="{t}" height="{t}" style="fill:url(#g-{name})"/>')
        for name, x, y, w, h, dx, dy, x1, y1, x2, y2 in (
                ("top", t, 0, EDGE, t, 0, 0, 0, SHADOW, 0, 0),
                ("bottom", t, far, EDGE, t, 0, r, 0, r, 0, t),
                ("left", 0, t, t, EDGE, 0, 0, SHADOW, 0, 0, 0),
                ("right", far, t, t, EDGE, r, 0, r, 0, t, 0)):
            grad("g-" + name, "linearGradient", f'x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}"', linear)
            gw, gh = (EDGE, SHADOW) if h == t else (SHADOW, EDGE)
            # The near-invisible rect keeps the tile its full size
            self.add("shadow-" + name, x, y0 + y,
                     f'<rect width="{w}" height="{h}" style="fill:#000;fill-opacity:.001"/>'
                     f'<rect x="{dx}" y="{dy}" width="{gw}" height="{gh}" style="fill:url(#g-{name})"/>')
        self.add("shadow-center", t, y0 + t, f'<rect width="{EDGE}" height="{EDGE}" style="fill:#000;fill-opacity:.001"/>')
        for kind in ("margin", "inset"):
            self.hints("shadow-", (SHADOW,) * 4, kind)
        self.y += far + t + 8

    def save(self, path):
        css = "".join(f".ColorScheme-{c}{{color:#888;stop-color:#888;}}" for c in CLASSES)
        path.parent.mkdir(parents=True, exist_ok=True)
        with gzip.open(path.with_suffix(".svgz"), "wt") as f:
            f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="200" height="{self.y}" viewBox="0 0 200 {self.y}">'
                    f'<defs><style type="text/css" id="current-color-scheme">{css}</style>{"".join(self.defs)}</defs>'
                    f'<rect id="hint-tile-center" x="-40" y="0" width="2" height="2"/>{"".join(self.body)}</svg>')


def surface(r, opacity, panel=False):
    s = Svg()
    s.frame("", r, [("Background", opacity)], margins=(4,) * 4, insets=True)
    s.frame("mask", r, [("Text", 1)])
    s.shadow(r)
    if panel:  # thick panels get roomier margins, as in Breeze
        s.hints("thick-", (8,) * 4)
        s.rect("thick-center", EDGE, EDGE, style="fill-opacity:0")
        s.y += EDGE
    return s


def build(out):
    for folder, opacity in (("", .9), ("translucent/", .85), ("solid/", 1), ("opaque/", 1)):
        surface(16, opacity).save(out / f"{folder}dialogs/background")
        surface(16, opacity).save(out / f"{folder}widgets/background")
        surface(12, opacity).save(out / f"{folder}widgets/tooltip")
        surface(16, opacity, panel=True).save(out / f"{folder}widgets/panel-background")

    # Fields: filled search-bar look, like the apps
    s = Svg()
    field = [("Background", 1), ("Text", .1)]
    s.frame("base", 14, field, ("Text", .15, 1), (12, 6, 12, 6))  # sides clear the round ends
    s.frame("hover", 14, [("Text", 0)], ("Text", .4, 1), (0,) * 4)
    s.frame("focus", 14, [("Text", 0)], ("Highlight", 1, 2), (0,) * 4)
    s.frame("focusframe", 14, [("Text", 0)], ("Highlight", 1, 2), (0,) * 4)
    s.rect("hint-focus-over-base", 2, 2, x=-40)
    s.save(out / "widgets/lineedit")

    # Selections stay a tint: launcher and menu text keeps its normal colour on top
    s = Svg()
    for prefix, o in (("normal", .12), ("hover", .24), ("selected", .34), ("selected+hover", .4)):
        s.frame(prefix, 12, [("Highlight", o)], margins=(5,) * 4)
    s.save(out / "widgets/viewitem")

    s = Svg()
    for prefix, fills in (("normal", [("Text", 0)]), ("hover", [("Highlight", .12)]),
                          ("pressed", [("Highlight", .24)]), ("section", [("Text", 0)])):
        s.frame(prefix, 12, fills, margins=(6,) * 4)
    s.rect("separator", 40, 1, style="fill:currentColor;fill-opacity:.15", cls="ColorScheme-Text")
    s.y += 8
    s.save(out / "widgets/listitem")

    s = Svg()
    tonal = [("ButtonBackground", 1), ("Highlight", .22)]
    # shortcut: 8px, not a pill, because Plasma draws its 16px checkboxes with this same frame
    s.frame("normal", 8, tonal, margins=(6,) * 4)
    s.frame("focus-background", 8, tonal, margins=(6,) * 4)
    s.frame("pressed", 12, [("ButtonBackground", 1), ("Highlight", .42)], margins=(6,) * 4)
    s.frame("hover", 8, [("Text", .08)], margins=(0,) * 4)
    s.frame("focus", 10, [("Text", 0)], ("Highlight", 1, 2), (2,) * 4)
    s.frame("shadow", 8, [("Text", 0)], margins=(0,) * 4)
    s.frame("toolbutton-hover", 11, [("Text", .1)], margins=(4,) * 4)
    s.frame("toolbutton-pressed", 11, [("Highlight", .3)], margins=(4,) * 4)
    s.frame("toolbutton-focus", 13, [("Text", 0)], ("Highlight", 1, 2), (2,) * 4)
    s.frame("mask-normal", 8, [("Text", 1)])
    s.save(out / "widgets/button")

    s = Svg()
    for side in ("north", "south", "east", "west"):
        s.frame(f"{side}-active-tab", 12, [("Highlight", .24)], margins=(6, 10, 6, 10), pad=4)
    s.save(out / "widgets/tabbar")

    s = Svg()
    for prefix, c, o in (("normal", "Text", .2), ("minimized", "Text", .1), ("hover", "Highlight", .2),
                         ("focus", "Highlight", .2), ("attention", "NeutralText", .35)):
        s.frame(prefix, 12, [(c, o)], margins=(4,) * 4, pad=3)  # gap between neighbours
    # Plasma clips this frame to the progress width: a whole rounded tile cut short looks broken, a bar doesn't
    s.bar("progress", 12, 3, "Highlight")
    s.save(out / "widgets/tasks")

    # Slider: 8px track and upright bar handle, like the apps
    s = Svg()
    s.frame("groove", 4, [("Highlight", .25)])
    s.frame("groove-highlight", 4, [("Highlight", 1)])
    s.rect("hint-handle-size", 20, 20, x=-40)
    for way, w, h in (("horizontal", 4, 20), ("vertical", 20, 4)):
        for state, grow in (("handle", 0), ("hover", 2), ("focus", 4)):
            s.rect(f"{way}-slider-{state}", w + grow, h + grow, style="fill:currentColor", cls="ColorScheme-Highlight")
            s.body[-1] = s.body[-1].replace("<rect", '<rect rx="2"')
            s.y += 32
        s.rect(f"{way}-slider-shadow", 20, 20, style="fill:#000;fill-opacity:.001")
        s.y += 32
    s.save(out / "widgets/slider")

    meta = {"KPlugin": {"Id": "m3e", "Name": "Material 3 Expressive", "Version": "1.0", "License": "BSD-2-Clause",
                        "Description": "Rounded Material shapes; colours follow the colour scheme",
                        "EnabledByDefault": True}, "X-Plasma-API": "5.0"}
    (out / "metadata.json").write_text(json.dumps(meta, indent=2) + "\n")
    (out / "plasmarc").write_text("[Wallpaper]\ndefaultWallpaperTheme=Next\ndefaultFileSuffix=.png\n"
                                 "defaultWidth=1920\ndefaultHeight=1080\n\n[AdaptiveTransparency]\nenabled=true\n")


build(Path(sys.argv[1]))
