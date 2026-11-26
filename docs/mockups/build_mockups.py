#!/usr/bin/env python3
"""Generate the SVG mockups in docs/mockups/.

Run:  /opt/homebrew/bin/python3 build_mockups.py
Then render each .svg to a .png at 2x (see README.md for the Chrome command).
"""
import math
import random
import os

HERE = os.path.dirname(os.path.abspath(__file__))

CHROME_FONT = "-apple-system, 'SF Pro Text', 'Helvetica Neue', Helvetica, Arial, sans-serif"
MONO_FONT = "'SF Mono', Menlo, monospace"
FIG_FONT = "'Helvetica Neue', Helvetica, Arial, sans-serif"
MINUS = "−"  # U+2212


def esc(s):
    return (s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
             .replace('"', "&quot;"))


class SVG:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.p = []

    def raw(self, s):
        self.p.append(s)

    def rect(self, x, y, w, h, fill="none", stroke="none", sw=1, rx=0, opacity=None):
        o = f' opacity="{opacity}"' if opacity is not None else ""
        self.p.append(
            f'<rect x="{x:.2f}" y="{y:.2f}" width="{w:.2f}" height="{h:.2f}"'
            f' fill="{fill}" stroke="{stroke}" stroke-width="{sw}" rx="{rx}"{o}/>')

    def line(self, x1, y1, x2, y2, stroke, sw=1, cap="butt", dash=None):
        d = f' stroke-dasharray="{dash}"' if dash else ""
        self.p.append(
            f'<line x1="{x1:.2f}" y1="{y1:.2f}" x2="{x2:.2f}" y2="{y2:.2f}"'
            f' stroke="{stroke}" stroke-width="{sw}" stroke-linecap="{cap}"{d}/>')

    def circle(self, cx, cy, r, fill="none", stroke="none", sw=1):
        self.p.append(
            f'<circle cx="{cx:.2f}" cy="{cy:.2f}" r="{r:.2f}"'
            f' fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')

    def text(self, x, y, s, size=13, anchor="start", fill="#000000",
             family=CHROME_FONT, weight=None, style=None, spacing=None, tnum=False):
        a = []
        if weight:
            a.append(f'font-weight="{weight}"')
        if style:
            a.append(f'font-style="{style}"')
        if spacing:
            a.append(f'letter-spacing="{spacing}"')
        if tnum:
            a.append('style="font-variant-numeric: tabular-nums"')
        self.p.append(
            f'<text x="{x:.2f}" y="{y:.2f}" font-family="{family}" font-size="{size}"'
            f' text-anchor="{anchor}" fill="{fill}" {" ".join(a)}>{esc(s)}</text>')

    def path(self, d, fill="none", stroke="none", sw=1, cap="butt", join="miter", dash=None, close=False):
        dd = f' stroke-dasharray="{dash}"' if dash else ""
        self.p.append(
            f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"'
            f' stroke-linecap="{cap}" stroke-linejoin="{join}"{dd}/>')

    def polyline(self, pts, stroke, sw=1, close=False, fill="none"):
        d = "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in pts)
        if close:
            d += " Z"
        self.path(d, fill=fill, stroke=stroke, sw=sw, join="round")

    def save(self, name):
        doc = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.w}" height="{self.h}"'
               f' viewBox="0 0 {self.w} {self.h}">\n' + "\n".join(self.p) + "\n</svg>\n")
        with open(os.path.join(HERE, name), "w") as f:
            f.write(doc)
        print("wrote", name)


# ---------------------------------------------------------------------------
# palettes

LIGHT = dict(
    toolbar="#ECECEC", sidebar="#E6E6E6", inspector="#F2F2F2",
    content="#FFFFFF", fieldFill="#FFFFFF",
    label="#000000", secondary="#6E6E72", tertiary="#AEAEB2",
    separator="#D6D6D6", hairline="#D6D6D6",
    gridLine="#E3E3E3", gridHeaderFill="#F5F5F5", gridReadOnlyFill="#FAFAFA",
    canvasBackdrop="#ECECEC",
    accent="#0A7AFF", selFill="rgba(10,122,255,0.14)",
    roleX="#4F7396", roleY="#6B6B6B", roleZ="#75659A", roleError="#94753F", roleLabel="#4F8560",
    popFill="#FFFFFF", segActive="#FFFFFF", segBg="rgba(0,0,0,0.05)",
    cardFill="#FFFFFF", panel="#F7F7F7",
)

DARK = dict(
    toolbar="#1E1E1E", sidebar="#232325", inspector="#232325",
    content="#1C1C1E", fieldFill="#1C1C1E",
    label="rgba(255,255,255,0.85)", secondary="rgba(255,255,255,0.55)",
    tertiary="rgba(255,255,255,0.35)",
    separator="#38383A", hairline="#38383A",
    gridLine="#38383A", gridHeaderFill="#2A2A2C", gridReadOnlyFill="#232325",
    canvasBackdrop="#1C1C1E",
    accent="#0A84FF", selFill="rgba(10,132,255,0.24)",
    roleX="#8FB0CC", roleY="#A0A0A0", roleZ="#A99BD0", roleError="#C9A86C", roleLabel="#8FBF9A",
    popFill="#2E2E30", segActive="#3A3A3C", segBg="rgba(255,255,255,0.08)",
    cardFill="#2A2A2C", panel="#1F1F21",
)


# ---------------------------------------------------------------------------
# figure renderer (spec §9 "Plain"); geometry in pt, page 432 × 324

def draw_figure(s: SVG, ox, oy, scale, *, mode, accent, selected=False):
    """Draw a figure page at (ox, oy) in px, `scale` px per pt. Returns nothing."""
    INK = "#1A1A1A"
    BLUE = "#0072B2"
    # plot-area margins (spec silent) — chosen: left 52, right 10, top 10, bottom 42 pt
    L, R, T, B = 52.0, 422.0, 10.0, 282.0

    def X(pt):
        return ox + pt * scale

    def Y(pt):
        return oy + pt * scale

    if mode == "quadratic":
        xr = (0.0, 12.0)
        yr = (0.0, 10.0)
        xticks = [0, 2, 4, 6, 8, 10, 12]
        yticks = [0, 2, 4, 6, 8, 10]
        xtitle, ytitle = "x (mm)", "Signal (a.u.)"
        xs = [1, 2.2, 3, 4, 5.5, 7, 9.2, 10, 11]
        ys = [2, 3, 5.2, 6.1, 7.2, 8.3, 6.2, 5.5, 3.2]
        dx = [0.1, 0.15, 0.26, 0.305, 0.36, 0.415, 0.31, 0.275, 0.16]
        dy = [0.2, 0.1, 0.52, 0.61, 0.72, 0.83, 0.62, 0.55, 0.32]

        def curve(x):
            return -1.13029 + 2.69357 * x - 0.20594 * x * x
        curve_range = (1.0, 11.0)
        legend = [("y", "symbol"), ("Quadratic fit", "line")]
        series_name = "y"
    else:  # gaussian
        xr = (-6.0, 6.0)
        yr = (0.0, 7.0)
        xticks = [-6, -4, -2, 0, 2, 4, 6]
        yticks = [0, 2, 4, 6]
        xtitle, ytitle = "x", "Signal (a.u.)"
        rnd = random.Random(42)
        n = 60
        xs, ys = [], []
        for i in range(n):
            x = -5.0 + 10.0 * i / (n - 1)
            y = 1 + 5.32 * math.exp(-2 * ((x - 0.5) / 1.5) ** 2) + rnd.gauss(0, 0.08)
            xs.append(x)
            ys.append(y)
        dx, dy = None, None
        y0, A, xc, w = 0.9987, 10.059, 0.4963, 1.5012

        def curve(x):
            return y0 + A * math.sqrt(2 / math.pi) / w * math.exp(-2 * ((x - xc) / w) ** 2)
        curve_range = (-5.0, 5.0)
        legend = [("signal", "symbol"), ("Gaussian fit", "line")]
        series_name = "signal"

    def px(x):
        return X(L + (x - xr[0]) / (xr[1] - xr[0]) * (R - L))

    def py(v):
        return Y(B - (v - yr[0]) / (yr[1] - yr[0]) * (B - T))

    sw = 0.75 * scale  # pt->px for strokes

    # axes (open frame: left + bottom), 0.75 pt ink
    s.line(X(L), Y(B), X(R), Y(B), INK, sw)
    s.line(X(L), Y(T), X(L), Y(B), INK, sw)

    # ticks: outward, major 4 pt, minor 2 pt, 0.75 pt
    def tick_x(x, major):
        t = px(x)
        ln = 4 if major else 2
        s.line(t, Y(B), t, Y(B + ln), INK, sw)

    def tick_y(v, major):
        t = py(v)
        ln = 4 if major else 2
        s.line(X(L - ln), t, X(L), t, INK, sw)

    for t in xticks:
        tick_x(t, True)
        if t != xticks[-1]:
            step = xticks[1] - xticks[0]
            for k in range(1, 2):  # step mantissa 2 -> 1 minor between majors
                m = t + step * k / 2
                if m <= xr[1]:
                    tick_x(m, False)
    for v in yticks:
        tick_y(v, True)
        if v != yticks[-1]:
            step = yticks[1] - yticks[0]
            m = v + step / 2
            if m <= yr[1]:
                tick_y(m, False)

    # tick labels 10 pt, 4 pt below tick end
    for t in xticks:
        lab = str(t).replace("-", MINUS)
        s.text(px(t), Y(B + 4 + 4 + 8), lab, size=10 * scale, anchor="middle",
               fill=INK, family=FIG_FONT, style=None)
    for v in yticks:
        lab = str(v).replace("-", MINUS)
        s.text(X(L - 4 - 4), py(v) + 3.3 * scale, lab, size=10 * scale, anchor="end",
               fill=INK, family=FIG_FONT)

    # axis titles 11 pt
    s.text(X((L + R) / 2), Y(B + 4 + 4 + 8 + 18), xtitle, size=11 * scale,
           anchor="middle", fill=INK, family=FIG_FONT)
    s.raw(f'<text x="{X(L - 44):.2f}" y="{Y((T + B) / 2):.2f}" font-family="{FIG_FONT}"'
          f' font-size="{11 * scale:.2f}" text-anchor="middle" fill="{INK}"'
          f' transform="rotate(-90 {X(L - 44):.2f} {Y((T + B) / 2):.2f})">{esc(ytitle)}</text>')

    # error bars: 0.75 pt, 3 pt caps, series colour
    if dx and dy:
        cap = 3 * scale
        for x, y, ex, ey in zip(xs, ys, dx, dy):
            cx, cy = px(x), py(y)
            s.line(px(x - ex), cy, px(x + ex), cy, BLUE, sw)
            s.line(px(x - ex), cy - cap, px(x - ex), cy + cap, BLUE, sw)
            s.line(px(x + ex), cy - cap, px(x + ex), cy + cap, BLUE, sw)
            s.line(cx, py(y - ey), cx, py(y + ey), BLUE, sw)
            s.line(cx - cap, py(y - ey), cx + cap, py(y - ey), BLUE, sw)
            s.line(cx - cap, py(y + ey), cx + cap, py(y + ey), BLUE, sw)

    # scatter symbols: 5 pt filled circles, no edge
    r = 2.5 * scale
    for x, y in zip(xs, ys):
        s.circle(px(x), py(y), r, fill=BLUE)

    # selected series: a 5 px square handle centred on each data point
    if selected:
        for x, y in zip(xs, ys):
            s.rect(px(x) - 2.5, py(y) - 2.5, 5, 5,
                   fill="#FFFFFF", stroke=accent, sw=1)

    # fit curve: ink 1.25 pt
    pts = []
    nseg = 100
    for i in range(nseg + 1):
        x = curve_range[0] + (curve_range[1] - curve_range[0]) * i / nseg
        pts.append((px(x), py(curve(x))))
    s.polyline(pts, INK, 1.25 * scale)

    # legend: no frame, inside top right, 8 pt inset, 20 pt sample, 3 pt row gap
    lw = max(len(t) for t, _ in legend) * 5.6  # rough label width in pt
    lx = R - 8 - (20 + 4 + lw)
    ly = T + 8
    for i, (name, kind) in enumerate(legend):
        cy = Y(ly + 5 + i * 13)
        if kind == "symbol":
            s.circle(X(lx + 10), cy - 3.3 * scale, 2.5 * scale, fill=BLUE)
        else:
            s.line(X(lx), cy - 3.3 * scale, X(lx + 20), cy - 3.3 * scale, INK, 1.25 * scale)
        s.text(X(lx + 24), cy, name, size=10 * scale, fill=INK, family=FIG_FONT)


def figure_page(s, ox, oy, scale, *, mode, pal, selected=False, border=True):
    s.rect(ox, oy, 432 * scale, 324 * scale, fill="#FFFFFF",
           stroke=pal["hairline"] if border else "none", sw=1)
    draw_figure(s, ox, oy, scale, mode=mode, accent=pal["accent"], selected=selected)


# ---------------------------------------------------------------------------
# icon glyphs (approx. SF Symbols, monochrome, ~1.25 px stroke)

def icon(s, name, cx, cy, size, col, sw=1.25):
    h = size / 2
    if name == "plus":
        s.line(cx - h, cy, cx + h, cy, col, sw, cap="round")
        s.line(cx, cy - h, cx, cy + h, col, sw, cap="round")
    elif name == "chevdown":
        s.path(f"M{cx - 4} {cy - 2} L{cx} {cy + 2} L{cx + 4} {cy - 2}",
               stroke=col, sw=sw, cap="round", join="round")
    elif name == "chevright":
        s.path(f"M{cx - 1.5} {cy - 4} L{cx + 2.5} {cy} L{cx - 1.5} {cy + 4}",
               stroke=col, sw=sw, cap="round", join="round")
    elif name == "sidebar":
        s.rect(cx - h, cy - h, size, size, stroke=col, sw=sw, rx=2)
        s.line(cx - h + size * 0.38, cy - h, cx - h + size * 0.38, cy + h, col, sw)
    elif name == "inspector":  # sidebar.trailing
        s.rect(cx - h, cy - h, size, size, stroke=col, sw=sw, rx=2)
        s.line(cx + h - size * 0.32, cy - h, cx + h - size * 0.32, cy + h, col, sw)
        s.rect(cx + h - size * 0.32, cy - h, size * 0.32, size, fill=col, rx=1)
    elif name == "import":  # square.and.arrow.down
        s.path(f"M{cx - h} {cy - h * 0.5} L{cx - h} {cy + h} L{cx + h} {cy + h} L{cx + h} {cy - h * 0.5}",
               stroke=col, sw=sw, cap="round", join="round")
        s.line(cx, cy - h, cx, cy + h * 0.45, col, sw, cap="round")
        s.path(f"M{cx - 3} {cy + 0.2} L{cx} {cy + h * 0.45} L{cx + 3} {cy + 0.2}",
               stroke=col, sw=sw, cap="round", join="round")
    elif name == "export":  # square.and.arrow.up
        s.path(f"M{cx - h} {cy - h * 0.5} L{cx - h} {cy + h} L{cx + h} {cy + h} L{cx + h} {cy - h * 0.5}",
               stroke=col, sw=sw, cap="round", join="round")
        s.line(cx, cy + h * 0.45, cx, cy - h, col, sw, cap="round")
        s.path(f"M{cx - 3} {cy - h * 0.45} L{cx} {cy - h} L{cx + 3} {cy - h * 0.45}",
               stroke=col, sw=sw, cap="round", join="round")
    elif name == "search":  # magnifyingglass
        s.circle(cx - 1, cy - 1, h * 0.72, stroke=col, sw=sw)
        s.line(cx + h * 0.4, cy + h * 0.4, cx + h, cy + h, col, sw, cap="round")
    elif name == "table":
        s.rect(cx - h, cy - h, size, size, stroke=col, sw=sw, rx=1.5)
        s.line(cx - h, cy - h / 3, cx + h, cy - h / 3, col, sw * 0.8)
        s.line(cx - h, cy + h / 3, cx + h, cy + h / 3, col, sw * 0.8)
        s.line(cx, cy - h, cx, cy + h, col, sw * 0.8)
    elif name == "figure":  # chart.xyaxis.line
        s.path(f"M{cx - h} {cy - h} L{cx - h} {cy + h} L{cx + h} {cy + h}",
               stroke=col, sw=sw, cap="round", join="round")
        s.polyline([(cx - h + 2, cy + h - 3), (cx - 2, cy), (cx + 1.5, cy + 2),
                    (cx + h - 1.5, cy - h + 2)], col, sw, )
    elif name == "note":  # doc.text
        s.rect(cx - h * 0.8, cy - h, size * 0.8, size, stroke=col, sw=sw, rx=1.5)
        s.line(cx - h * 0.5, cy - 2, cx + h * 0.35, cy - 2, col, sw * 0.8)
        s.line(cx - h * 0.5, cy + 1, cx + h * 0.35, cy + 1, col, sw * 0.8)
        s.line(cx - h * 0.5, cy + 4, cx + h * 0.15, cy + 4, col, sw * 0.8)
    elif name == "folder":
        s.path(f"M{cx - h} {cy - h * 0.6} L{cx - 1} {cy - h * 0.6} L{cx + 0.5} {cy - h * 0.15}"
               f" L{cx + h} {cy - h * 0.15} L{cx + h} {cy + h * 0.6} L{cx - h} {cy + h * 0.6} Z",
               stroke=col, sw=sw, join="round")
    elif name == "eye":
        s.path(f"M{cx - h} {cy} Q{cx} {cy - h} {cx + h} {cy} Q{cx} {cy + h} {cx - h} {cy} Z",
               stroke=col, sw=sw)
        s.circle(cx, cy, size * 0.18, fill=col)
    elif name == "eyeoff":
        icon(s, "eye", cx, cy, size, col, sw)
        s.line(cx - h, cy + h, cx + h, cy - h, col, sw)
    elif name == "cursor":  # cursorarrow
        s.path(f"M{cx - h * 0.5} {cy - h} L{cx + h * 0.6} {cy + 1} L{cx + 0.5} {cy + 1.5}"
               f" L{cx + 1.2} {cy + h} L{cx - 0.4} {cy + h * 0.75} L{cx - 1} {cy + 2}"
               f" L{cx - h * 0.5} {cy - h} Z", stroke=col, sw=sw, join="round")
    elif name == "zoom":  # plus.magnifyingglass
        s.circle(cx - 1, cy - 1, h * 0.72, stroke=col, sw=sw)
        s.line(cx + h * 0.4, cy + h * 0.4, cx + h, cy + h, col, sw, cap="round")
        s.line(cx - 1 - 3, cy - 1, cx - 1 + 3, cy - 1, col, sw * 0.9)
        s.line(cx - 1, cy - 1 - 3, cx - 1, cy - 1 + 3, col, sw * 0.9)
    elif name == "pan":  # hand.draw -> open hand approx
        s.path(f"M{cx - h * 0.6} {cy + h} L{cx - h * 0.6} {cy} Q{cx - h * 0.6} {cy - 2.5} {cx - h * 0.3} {cy - 2.5}"
               f" L{cx - h * 0.3} {cy - h * 0.9} Q{cx - h * 0.3} {cy - h} {cx} {cy - h} L{cx} {cy - 2.5}"
               f" Q{cx} {cy - h * 0.85} {cx + h * 0.3} {cy - h * 0.6} L{cx + h * 0.3} {cy - 1.5}"
               f" Q{cx + h * 0.3} {cy - 4} {cx + h * 0.6} {cy - 1.5} L{cx + h * 0.6} {cy + 1}"
               f" L{cx + h * 0.6} {cy + h}", stroke=col, sw=sw, join="round")
    elif name == "scope":  # data reader
        s.circle(cx, cy, h * 0.8, stroke=col, sw=sw)
        s.line(cx, cy - h, cx, cy - h * 0.4, col, sw)
        s.line(cx, cy + h * 0.4, cx, cy + h, col, sw)
        s.line(cx - h, cy, cx - h * 0.4, cy, col, sw)
        s.line(cx + h * 0.4, cy, cx + h, cy, col, sw)
    elif name == "range":  # arrow.left.and.right
        s.line(cx - h, cy, cx + h, cy, col, sw, cap="round")
        s.path(f"M{cx - h + 3} {cy - 3} L{cx - h} {cy} L{cx - h + 3} {cy + 3}", stroke=col, sw=sw, join="round")
        s.path(f"M{cx + h - 3} {cy - 3} L{cx + h} {cy} L{cx + h - 3} {cy + 3}", stroke=col, sw=sw, join="round")
    elif name == "textformat":
        s.text(cx + 1, cy + h * 0.8, "aA", size=size * 0.9, anchor="middle", fill=col)
    elif name == "linediag":  # line.diagonal
        s.line(cx - h * 0.8, cy + h * 0.8, cx + h * 0.8, cy - h * 0.8, col, sw, cap="round")
        s.circle(cx - h * 0.8, cy + h * 0.8, 1.6, fill=col)
        s.circle(cx + h * 0.8, cy - h * 0.8, 1.6, fill=col)
    elif name == "arrowur":  # arrow.up.right
        s.line(cx - h * 0.8, cy + h * 0.8, cx + h * 0.8, cy - h * 0.8, col, sw, cap="round")
        s.path(f"M{cx + 0.5} {cy - h * 0.8} L{cx + h * 0.8} {cy - h * 0.8} L{cx + h * 0.8} {cy + 0.5}",
               stroke=col, sw=sw, cap="round", join="round")
    elif name == "check":
        s.path(f"M{cx - 3.5} {cy} L{cx - 1} {cy + 3} L{cx + 4} {cy - 4}",
               stroke=col, sw=sw, cap="round", join="round")


# ---------------------------------------------------------------------------
# shared chrome pieces

def toolbar(s, pal, title, tools=True):
    s.rect(0, 0, 1280, 52, fill=pal["toolbar"])
    # traffic lights
    for i, c in enumerate(["#FF5F57", "#FEBC2E", "#28C840"]):
        s.circle(20 + i * 20, 20, 6, fill=c, stroke="rgba(0,0,0,0.15)", sw=0.5)
    icon(s, "sidebar", 82, 22, 15, pal["label"])
    s.text(104, 26, title, size=13, weight="500", fill=pal["label"])
    x = 330
    cy = 26
    # New (pull-down)
    icon(s, "plus", x, cy, 12, pal["label"]); icon(s, "chevdown", x + 13, cy, 8, pal["label"])
    # Import
    icon(s, "import", x + 44, cy, 15, pal["label"])
    s.line(x + 70, cy - 10, x + 70, cy + 10, pal["separator"], 1)
    # Plot (popover) — chart icon + chevron
    icon(s, "figure", x + 92, cy, 15, pal["label"]); icon(s, "chevdown", x + 105, cy, 8, pal["label"])
    # Analyze (pull-down) — function glyph + chevron
    s.text(x + 130, cy + 5, "ƒ", size=15, anchor="middle", fill=pal["label"], family=FIG_FONT)
    icon(s, "chevdown", x + 143, cy, 8, pal["label"])
    s.line(x + 168, cy - 10, x + 168, cy + 10, pal["separator"], 1)
    # 8-segment tool control
    if tools:
        tx, tw, th = x + 182, 8 * 28, 22
        segs = ["cursor", "zoom", "pan", "scope", "range", "textformat", "linediag", "arrowur"]
        s.rect(tx, cy - th / 2, tw, th, fill=pal["segBg"], rx=5,
               stroke=pal["separator"], sw=0.5)
        # Pointer active: neutral selected-segment look, not accent
        s.rect(tx + 1, cy - th / 2 + 1, 28 - 2, th - 2, fill=pal["segActive"], rx=4)
        for i, g in enumerate(segs):
            icon(s, g, tx + i * 28 + 14, cy, 13, pal["label"])
            if i:
                s.line(tx + i * 28, cy - th / 2 + 4, tx + i * 28, cy + th / 2 - 4,
                       pal["separator"], 0.75)
    # right side: Export, Quick Actions, Inspector
    icon(s, "export", 1140, cy, 15, pal["label"])
    icon(s, "search", 1182, cy, 15, pal["label"])
    icon(s, "inspector", 1226, cy, 15, pal["label"])
    s.line(0, 52, 1280, 52, pal["separator"], 1)


def tab_strip(s, pal, x, y, w, tabs, active=0):
    """Editor tab strip 30 px at (x,y,w). tabs = [(icon, name)]"""
    s.rect(x, y, w, 30, fill=pal["toolbar"])
    tx = x
    for i, (ic, name) in enumerate(tabs):
        tw = 36 + len(name) * 7.5 + 14
        if i == active:
            s.rect(tx, y, tw, 30, fill=pal["content"])
            s.line(tx, y, tx, y + 30, pal["separator"], 1)
            s.line(tx + tw, y, tx + tw, y + 30, pal["separator"], 1)
        icon(s, ic, tx + 14, y + 15, 12, pal["label"])
        s.text(tx + 24, y + 19, name, size=12, fill=pal["label"])
        if i == active:
            s.text(tx + tw - 12, y + 19, "×", size=12, fill=pal["secondary"])
        tx += tw
    icon(s, "plus", tx + 12, y + 15, 11, pal["secondary"])
    s.line(x, y + 30, x + w, y + 30, pal["separator"], 1)


def seg_control(s, pal, x, y, w, h, labels, active, size=11):
    n = len(labels)
    sw_ = w / n
    s.rect(x, y, w, h, fill=pal["segBg"], rx=5, stroke=pal["separator"], sw=0.5)
    s.rect(x + active * sw_ + 1, y + 1, sw_ - 2, h - 2, fill=pal["segActive"], rx=4)
    for i, lab in enumerate(labels):
        s.text(x + sw_ * (i + 0.5), y + h / 2 + size * 0.36, lab, size=size,
               anchor="middle", fill=pal["label"])
        if i:
            s.line(x + sw_ * i, y + 4, x + sw_ * i, y + h - 4, pal["separator"], 0.75)


def status_bar(s, pal, left, right=""):
    s.rect(0, 778, 1280, 22, fill=pal["toolbar"])
    s.line(0, 778, 1280, 778, pal["separator"], 1)
    s.text(10, 793, left, size=11, fill=pal["secondary"], tnum=True)
    if right:
        s.text(1270, 793, right, size=11, anchor="end", fill=pal["secondary"],
               tnum=True)


def sidebar(s, pal, selected="Table1"):
    s.rect(0, 52, 220, 726, fill=pal["sidebar"])
    # filter field
    s.rect(10, 60, 200, 22, fill=pal["fieldFill"], rx=5, stroke=pal["separator"], sw=1)
    icon(s, "search", 22, 71, 11, pal["tertiary"])
    s.text(32, 75, "Filter", size=11, fill=pal["tertiary"])
    # tree (8 px gap below the filter field)
    rows = [
        ("discl_open", "folder", "Data", None),
        (None, "table", "Table1", "sel" if selected == "Table1" else None),
        (None, "table", "Calibration", None),
        (None, "table", "Fit1", "badge"),
        ("discl_open", "folder", "Figures", None),
        (None, "figure", "Graph1", "sel" if selected == "Graph1" else None),
        (None, "note", "Notes", None),
    ]
    y = 60 + 22 + 8 + 15
    for discl, ic, name, flag in rows:
        indent = 16 if name in ("Table1", "Calibration", "Fit1") else (16 if name == "Graph1" else 0)
        if flag == "sel":
            s.rect(4, y - 15, 212, 22, fill=pal["selFill"], rx=5)
        if discl == "discl_open":
            icon(s, "chevdown", 12, y - 4, 8, pal["secondary"])
        ix = 26 + indent
        icon(s, ic, ix + 6, y - 5, 13, pal["label"])
        s.text(ix + 16, y, name, size=13, fill=pal["label"])
        if flag == "badge":
            s.text(ix + 16 + len(name) * 7.3 + 6, y, "ƒ", size=11,
                   fill=pal["secondary"], family=FIG_FONT)
        y += 24
    # footer ＋
    s.line(0, 748, 220, 748, pal["separator"], 1)
    icon(s, "plus", 18, 765, 12, pal["secondary"])
    s.line(220, 52, 220, 778, pal["separator"], 1)


# ---------------------------------------------------------------------------
# table grid

def table_grid(s, pal, x, y, w, h):
    COL = 76
    GUT = 44
    PLUS = 32
    RH = 22
    HH = 40
    cols = [("x", "X · Numeric", "roleX"), ("y", "Y · Numeric", "roleY"),
            ("dx", "xErr", "roleError"), ("dy", "yErr", "roleError")]
    xs_d = ["1.000", "2.200", "3.000", "4.000", "5.500", "7.000", "9.200", "10.000", "11.000"]
    ys_d = ["2.000", "3.000", "5.200", "6.100", "7.200", "8.300", "6.200", "5.500", "3.200"]
    dx_d = ["0.100", "0.150", "0.260", "0.305", "0.360", "0.415", "0.310", "0.275", "0.160"]
    dy_d = ["0.200", "0.100", "0.520", "0.610", "0.720", "0.830", "0.620", "0.550", "0.320"]
    data = [xs_d, ys_d, dx_d, dy_d]
    nrows = 9 + 10

    s.rect(x, y, w, h, fill=pal["content"])

    # header
    s.rect(x + GUT, y, COL * 4 + PLUS, HH, fill=pal["gridHeaderFill"])
    for i, (name, meta, role) in enumerate(cols):
        cx0 = x + GUT + i * COL
        s.rect(cx0, y, COL, 2, fill=pal[role])  # role bar
        if name == "y":
            s.rect(cx0, y + 2, COL, HH - 2, fill=pal["selFill"])
        s.text(cx0 + 6, y + 17, name, size=12, weight="500", fill=pal["label"])
        metacol = pal[role] if role.startswith("role") else pal["secondary"]
        s.text(cx0 + 6, y + 32, meta, size=10, fill=pal["secondary"])
    s.text(x + GUT + COL * 4 + PLUS / 2, y + 26, "＋", size=13, anchor="middle",
           fill=pal["secondary"])

    # selection fill on column y cells (data rows)
    s.rect(x + GUT + COL, y + HH, COL, 9 * RH, fill=pal["selFill"])

    # grid lines
    for i in range(5):
        lx = x + GUT + i * COL
        s.line(lx, y, lx, y + HH + nrows * RH, pal["gridLine"], 1)
    s.line(x + GUT + 4 * COL + PLUS, y, x + GUT + 4 * COL + PLUS, y + HH + nrows * RH,
           pal["gridLine"], 1)
    s.line(x + GUT, y, x + GUT, y + HH + nrows * RH, pal["gridLine"], 1)
    for r in range(nrows + 1):
        ly = y + HH + r * RH
        s.line(x, ly, x + GUT + 4 * COL + PLUS, ly, pal["gridLine"], 1)

    # gutter header cell + gutter fill
    s.rect(x, y, GUT, HH, fill=pal["gridHeaderFill"])
    s.rect(x, y + HH, GUT, nrows * RH, fill=pal["gridHeaderFill"])
    s.line(x + GUT, y, x + GUT, y + HH + nrows * RH, pal["gridLine"], 1)
    for r in range(nrows):
        s.text(x + GUT - 6, y + HH + r * RH + 15, str(r + 1), size=10, anchor="end",
               fill=pal["secondary"])

    # data
    for r in range(9):
        for c in range(4):
            s.text(x + GUT + (c + 1) * COL - 8, y + HH + r * RH + 15, data[c][r],
                   size=12, anchor="end", fill=pal["label"], family=CHROME_FONT,
                   tnum=True)

    # active cell outline (y, row 1) — 2 pt accent
    s.rect(x + GUT + COL, y + HH, COL, RH, fill="none", stroke=pal["accent"], sw=2)
    return y + HH + nrows * RH


# ---------------------------------------------------------------------------
# inspector (mockup 1): Format tab, Series scope

def inspector_format_series(s, pal):
    x0, w = 1000, 280
    s.rect(x0, 52, w, 726, fill=pal["inspector"])
    s.line(x0, 52, x0, 778, pal["separator"], 1)
    seg_control(s, pal, x0 + 12, 60, w - 24, 22, ["Format", "Data", "Analysis"], 0)
    seg_control(s, pal, x0 + 12, 90, w - 24, 22, ["Figure", "Axes", "Series", "Text"], 2)
    LX = x0 + 12
    CX = x0 + 12 + 88  # label column 88
    CW = x0 + w - 12 - CX  # control width, 12 px right margin
    y = 130

    def section(title):
        nonlocal y
        s.text(LX, y + 12, title, size=11, weight="600", fill=pal["label"])
        y += 22

    def row(label, draw):
        nonlocal y
        s.text(LX, y + 14, label, size=11, fill=pal["secondary"])
        draw(y)
        y += 24

    def field(txt):
        def d(yy):
            s.rect(CX, yy, CW, 18, fill=pal["fieldFill"], rx=4,
                   stroke=pal["separator"], sw=1)
            s.text(CX + 5, yy + 13, txt, size=11, fill=pal["label"])
        return d

    def popup(txt):
        def d(yy):
            s.rect(CX, yy, CW, 18, fill=pal["popFill"], rx=4,
                   stroke=pal["separator"], sw=1)
            s.text(CX + 5, yy + 13, txt, size=11, fill=pal["label"])
            icon(s, "chevdown", CX + CW - 10, yy + 9, 8, pal["secondary"])
        return d

    section("Series")
    # series list
    for name, eye in [("y", True), ("Quadratic fit", True)]:
        s.rect(CX - 4, y, CW, 20, fill=pal["content"], rx=4,
               stroke=pal["separator"], sw=1)
        icon(s, "eye" if eye else "eyeoff", CX + 8, y + 10, 12, pal["label"])
        s.text(CX + 20, y + 14, name, size=11, fill=pal["label"])
        y += 22
    icon(s, "plus", CX + 8, y + 9, 9, pal["secondary"])
    s.text(CX + 22, y + 13, "−", size=13, fill=pal["secondary"])
    y += 26

    row("Label", field("y"))
    row("Type", popup("Scatter"))
    row("Axes", popup("Bottom · Left"))

    section("Symbol")
    row("Shape", popup("Circle"))
    row("Size", field("5 pt"))
    def fill_swatch(yy):
        s.rect(CX, yy, 34, 18, fill=pal["popFill"], rx=4, stroke=pal["separator"], sw=1)
        s.rect(CX + 4, yy + 4, 26, 10, fill="#0072B2", rx=2)
    row("Fill", fill_swatch)

    section("Error bars")
    row("Width", field("0.75 pt"))
    row("Cap", field("3 pt"))


# ---------------------------------------------------------------------------
# mockup 1 (and 6): main window

def mockup1(dark=False):
    pal = DARK if dark else LIGHT
    s = SVG(1280, 800)
    toolbar(s, pal, "Decay experiment")
    sidebar(s, pal)

    # editor: two panes
    LW = 390
    x1, x2 = 220, 220 + LW
    tab_strip(s, pal, x1, 52, LW, [("table", "Table1")], 0)
    tab_strip(s, pal, x2, 52, 1000 - x2, [("figure", "Graph1")], 0)
    s.line(x2, 52, x2, 778, pal["separator"], 1)  # split divider

    # left pane: table
    table_grid(s, pal, x1, 82, LW, 754 - 82)

    # right pane: breadcrumb + canvas + figure
    s.rect(x2, 82, 1000 - x2, 24, fill=pal["content"])
    s.text(x2 + 10, 98, 'Figure ▸ Layer 1 ▸ Series "y"', size=11, fill=pal["secondary"])
    s.line(x2, 106, 1000, 106, pal["separator"], 1)
    s.rect(x2, 106, 1000 - x2, 648, fill=pal["canvasBackdrop"])
    scale = min((1000 - x2 - 32) / 432, (648 - 32) / 324)
    pw, ph = 432 * scale, 324 * scale
    px_, py_ = x2 + (1000 - x2 - pw) / 2, 106 + (648 - ph) / 2
    figure_page(s, px_, py_, scale, mode="quadratic", pal=pal, selected=True)

    # collapsed bottom panel header
    s.rect(x1, 754, 1000 - x1, 24, fill=pal["panel"])
    s.line(x1, 754, 1000, 754, pal["separator"], 1)
    s.text(x1 + 14, 770, "Results", size=11, weight="500", fill=pal["label"])
    s.text(x1 + 66, 770, "Console", size=11, fill=pal["secondary"])
    icon(s, "chevdown", 980, 766, 10, pal["secondary"])

    inspector_format_series(s, pal)
    status_bar(s, pal, "Table1 — 9 rows × 4 columns",
               "n 9   mean 5.189   sd 2.079   min 2   max 8.3   sum 46.7")
    s.save("06-main-window-dark.svg" if dark else "01-main-window.svg")


# ---------------------------------------------------------------------------
# mockup 5: figure only, 864 × 648 (432 × 324 pt at 2x)

def mockup5():
    s = SVG(864, 648)
    s.rect(0, 0, 864, 648, fill="#FFFFFF")
    draw_figure(s, 0, 0, 2.0, mode="quadratic", accent="#0A7AFF", selected=False)
    s.save("05-figure-style.svg")


# ---------------------------------------------------------------------------
# inspector (mockup 2): Analysis tab — exact layout of spec §12

def inspector_analysis(s, pal):
    x0, w = 1000, 280
    s.rect(x0, 52, w, 726, fill=pal["inspector"])
    s.line(x0, 52, x0, 778, pal["separator"], 1)
    seg_control(s, pal, x0 + 12, 60, w - 24, 22, ["Format", "Data", "Analysis"], 2)
    LX = x0 + 12
    CX = x0 + 12 + 88
    CW = x0 + w - 12 - CX
    y = 96
    s.text(LX, y + 12, "Gaussian fit", size=13, weight="600", fill=pal["label"])
    s.text(x0 + w - 20, y + 12, "ⓘ", size=12, fill=pal["secondary"])
    y += 24
    s.line(x0 + 12, y, x0 + w - 12, y, pal["separator"], 1)
    y += 8

    def section(title):
        nonlocal y
        s.text(LX, y + 12, title, size=11, weight="600", fill=pal["label"])
        y += 24

    def label(txt):
        s.text(LX, y + 13, txt, size=11, fill=pal["secondary"])

    def popup(txt):
        s.rect(CX, y, CW, 18, fill=pal["popFill"], rx=4, stroke=pal["separator"], sw=1)
        s.text(CX + 5, y + 13, txt, size=11, fill=pal["label"])
        icon(s, "chevdown", CX + CW - 10, y + 9, 8, pal["secondary"])

    def radio(on):
        cx = CX + 6
        s.circle(cx, y + 8, 4.5, stroke=pal["secondary"], sw=1, fill=pal["fieldFill"])
        if on:
            s.circle(cx, y + 8, 2.2, fill=pal["label"])

    def checkbox(on):
        s.rect(CX, y + 1, 13, 13, fill=pal["fieldFill"], rx=3,
               stroke=pal["separator"], sw=1)
        if on:
            icon(s, "check", CX + 6.5, y + 7.5, 10, pal["accent"], sw=1.5)

    section("Input")
    label("Series"); popup("signal (Table1)"); y += 24
    label("Range")
    radio(True); s.text(CX + 14, y + 12, "All", size=11, fill=pal["label"])
    y += 20
    s.circle(CX + 6, y + 8, 4.5, stroke=pal["secondary"], sw=1, fill=pal["fieldFill"])
    s.text(CX + 14, y + 12, "Selected range", size=11, fill=pal["label"])
    y += 20
    # dimmed From/To fields (disabled while "All" is chosen)
    s.text(CX + 14, y + 12, "From", size=11, fill=pal["tertiary"])
    s.rect(CX + 42, y, 40, 18, fill=pal["fieldFill"], rx=4, stroke=pal["separator"], sw=1)
    s.text(CX + 78, y + 13, "1.2", size=11, anchor="end", fill=pal["tertiary"], tnum=True)
    s.text(CX + 92, y + 12, "To", size=11, fill=pal["tertiary"])
    s.rect(CX + 112, y, 40, 18, fill=pal["fieldFill"], rx=4, stroke=pal["separator"], sw=1)
    s.text(CX + 148, y + 13, "8.4", size=11, anchor="end", fill=pal["tertiary"], tnum=True)
    y += 26
    label("Weighting"); popup("None"); y += 26

    section("Model")
    s.text(LX, y + 10, "y0 + A·√(2/π)/w · exp(−2((x−xc)/w)²)", size=10,
           fill=pal["secondary"], family=MONO_FONT)
    y += 22
    # parameter table header
    s.text(LX, y + 12, "Parameter", size=10, fill=pal["secondary"])
    s.text(LX + 96, y + 12, "Value", size=10, anchor="end", fill=pal["secondary"])
    s.text(LX + 128, y + 12, "Fixed", size=10, fill=pal["secondary"])
    s.text(CX + CW, y + 12, "± Error", size=10, anchor="end", fill=pal["secondary"])
    y += 18
    for name, val, err in [("y0", "0.9987", "0.0072"), ("A", "10.059", "0.045"),
                           ("xc", "0.4963", "0.0030"), ("w", "1.5012", "0.0067")]:
        s.rect(LX, y, LX + 92 - 8, 18, fill=pal["fieldFill"], rx=3,
               stroke=pal["separator"], sw=0.5)
        s.text(LX + 4, y + 13, name, size=11, fill=pal["label"], family=MONO_FONT)
        s.text(LX + 96, y + 13, val, size=11, anchor="end", fill=pal["label"], tnum=True)
        s.rect(LX + 124, y + 2, 13, 13, fill=pal["fieldFill"], rx=3,
               stroke=pal["separator"], sw=1)
        s.text(CX + CW, y + 13, err, size=11, anchor="end", fill=pal["label"], tnum=True)
        y += 22
    y += 6

    section("Output")
    label("Curve")
    radio(True); s.text(CX + 14, y + 12, "100 points", size=11, fill=pal["label"])
    rx2 = CX + 84
    s.circle(rx2 + 6, y + 8, 4.5, stroke=pal["secondary"], sw=1, fill=pal["fieldFill"])
    s.text(rx2 + 14, y + 12, "Same x as data", size=11, fill=pal["label"])
    y += 24
    checkbox(True); s.text(CX + 18, y + 12, "Add curve to figure", size=11, fill=pal["label"])
    y += 20
    checkbox(False); s.text(CX + 18, y + 12, "Residuals column", size=11, fill=pal["label"])
    y += 26

    section("Result")
    s.text(LX, y + 12, "χ²/dof 0.00313 · R² 0.99892 · 7 iterations · converged",
           size=11, fill=pal["label"], tnum=True)
    y += 28

    # footer: row 1 checkbox alone; row 2 buttons right-aligned
    fy = 726
    s.line(x0, fy, x0 + w, fy, pal["separator"], 1)
    yy = fy + 8
    s.rect(LX, yy, 13, 13, fill=pal["fieldFill"], rx=3, stroke=pal["separator"], sw=1)
    icon(s, "check", LX + 6.5, yy + 6.5, 10, pal["accent"], sw=1.5)
    s.text(LX + 18, yy + 11, "Update when data changes", size=11, fill=pal["label"])
    yy += 26
    s.rect(1222, yy - 2, 46, 20, fill=pal["accent"], rx=5)
    s.text(1245, yy + 12, "Fit", size=11, anchor="middle", fill="#FFFFFF", weight="500")
    s.rect(1162, yy - 2, 54, 20, fill=pal["popFill"], rx=5, stroke=pal["separator"], sw=1)
    s.text(1189, yy + 12, "Revert", size=11, anchor="middle", fill=pal["label"])


# ---------------------------------------------------------------------------
# mockup 2: analysis

def mockup2():
    pal = LIGHT
    s = SVG(1280, 800)
    toolbar(s, pal, "Decay experiment")
    sidebar(s, pal, selected="Graph1")

    # single editor pane
    tab_strip(s, pal, 220, 52, 780, [("figure", "Graph1")], 0)
    s.rect(220, 82, 780, 24, fill=pal["content"])
    s.text(230, 98, 'Figure ▸ Layer 1 ▸ Series "Gaussian fit"', size=11,
           fill=pal["secondary"])
    s.line(220, 106, 1000, 106, pal["separator"], 1)
    s.rect(220, 106, 780, 492, fill=pal["canvasBackdrop"])
    scale = min((780 - 48) / 432, (492 - 26) / 324)
    pw, ph = 432 * scale, 324 * scale
    px_, py_ = 220 + (780 - pw) / 2, 106 + (492 - ph) / 2
    figure_page(s, px_, py_, scale, mode="gaussian", pal=pal, selected=False)

    # open bottom panel (180 px)
    s.rect(220, 598, 780, 180, fill=pal["panel"])
    s.line(220, 598, 1000, 598, pal["separator"], 1)
    s.text(234, 616, "Results", size=11, weight="500", fill=pal["label"])
    s.text(286, 616, "Console", size=11, fill=pal["secondary"])
    # search field
    s.rect(830, 604, 120, 18, fill=pal["fieldFill"], rx=9, stroke=pal["separator"], sw=1)
    icon(s, "search", 842, 613, 9, pal["tertiary"])
    icon(s, "chevdown", 976, 613, 10, pal["secondary"])

    # result cards, newest first
    def card(cx, cy, cw, ch, title, when, params, stats):
        s.rect(cx, cy, cw, ch, fill=pal["cardFill"], rx=8, stroke=pal["separator"], sw=1)
        s.text(cx + 12, cy + 18, title, size=12, weight="500", fill=pal["label"])
        s.text(cx + cw - 12, cy + 18, when, size=10, anchor="end", fill=pal["secondary"])
        colw = (cw - 24 - 3 * 12) / 4
        for i, (nm, val) in enumerate(params):
            tx = cx + 12 + i * (colw + 12)
            s.text(tx, cy + 36, nm, size=10, fill=pal["secondary"])
            s.text(tx, cy + 52, val, size=11, fill=pal["label"], tnum=True)
        s.text(cx + 12, cy + 66, stats, size=10, fill=pal["secondary"], tnum=True)

    card(232, 626, 756, 72, "Gaussian fit of signal", "14:32",
         [("y0", "0.9987 ± 0.0072"), ("A", "10.059 ± 0.045"),
          ("xc", "0.4963 ± 0.0030"), ("w", "1.5012 ± 0.0067")],
         "χ²/dof 0.00313 · R² 0.99892 · 7 iterations")
    card(232, 702, 756, 72, "Column statistics of Table1", "11:07",
         [("n", "9"), ("mean", "5.189"), ("sd", "2.079"), ("sum", "46.7")],
         "Table1 · column y")

    inspector_analysis(s, pal)
    status_bar(s, pal, "Graph1 — 432 × 324 pt")
    s.save("02-analysis.svg")


# ---------------------------------------------------------------------------
# welcome window helpers

def welcome_chrome(s, pal, active):
    s.rect(0, 0, 760, 520, fill=pal["toolbar"])
    for i, c in enumerate(["#FF5F57", "#FEBC2E", "#28C840"]):
        s.circle(20 + i * 20, 16, 6, fill=c, stroke="rgba(0,0,0,0.15)", sw=0.5)
    s.text(380, 20, "Welcome to Davis", size=13, weight="500", anchor="middle",
           fill=pal["secondary"])
    s.line(0, 32, 760, 32, pal["separator"], 1)
    # left column
    s.rect(0, 32, 240, 488, fill=pal["sidebar"])
    s.text(24, 76, "Davis", size=24, weight="600", fill=pal["label"])
    s.text(24, 96, "1.0", size=13, fill=pal["secondary"])
    by = 116
    for ic, label_ in [("plus", "New Project"), ("folder", "Open…"),
                       ("import", "Import Data…")]:
        icon(s, ic, 30, by + 14, 15, pal["label"])
        s.text(44, by + 19, label_, size=13, fill=pal["label"])
        by += 28
    by += 16
    s.line(20, by, 220, by, pal["separator"], 1)
    by += 14
    s.text(24, by + 11, "Recent", size=11, weight="600", fill=pal["secondary"])
    by += 26
    for name, path in [("Decay experiment", "~/Documents/Decay.davis"),
                       ("Lab meeting plots", "~/Documents/LabPlots.davis"),
                       ("Sensor calibration", "~/Projects/Sensors/Cal.davis"),
                       ("Beam test June", "~/Data/BeamTestJune.davis")]:
        s.text(24, by, name, size=13, fill=pal["label"])
        s.text(24, by + 15, path, size=11, fill=pal["secondary"])
        by += 36
    s.line(240, 32, 240, 520, pal["separator"], 1)
    # segmented
    seg_control(s, pal, 420, 44, 160, 22, ["Learn", "Samples"], 0 if active == "learn" else 1)
    # footer
    s.rect(268, 488, 13, 13, fill=pal["fieldFill"], rx=3, stroke=pal["separator"], sw=1)
    icon(s, "check", 274.5, 494.5, 10, pal["accent"], sw=1.5)
    s.text(288, 499, "Show this window at launch", size=11, fill=pal["label"])


def mini_plot(s, x, y, w, h, kind):
    """Tiny plot sketch inside a sample card thumbnail."""
    s.rect(x, y, w, h, fill="#FFFFFF")
    # mini axes
    s.line(x + 10, y + h - 10, x + w - 8, y + h - 10, "#1A1A1A", 1)
    s.line(x + 10, y + 6, x + 10, y + h - 10, "#1A1A1A", 1)
    rnd = random.Random(hash(kind) & 0xFFFF)
    if kind == "scatter":
        pts = [(x + 14 + i * (w - 28) / 7,
                y + h - 12 - (1 + math.sin(i)) * (h - 24) / 2.4) for i in range(8)]
        for px_, py_ in pts:
            s.circle(px_, py_, 1.8, fill="#0072B2")
    elif kind == "line":
        pts = [(x + 12 + i * (w - 24) / 9,
                y + h - 12 - (math.sin(i * 0.9) * 0.5 + 0.5) * (h - 26)) for i in range(10)]
        s.polyline(pts, "#0072B2", 1.2)
    elif kind == "decay":
        pts = [(x + 12 + i * (w - 24) / 19,
                y + 8 + (1 - math.exp(-i / 6)) * (h - 30)) for i in range(20)]
        s.polyline(pts, "#1A1A1A", 1.2)
        for i in range(0, 20, 2):
            s.circle(pts[i][0], pts[i][1] + rnd.uniform(-3, 3), 1.6, fill="#0072B2")
    elif kind == "gauss":
        for i in range(16):
            gx = x + 14 + i * (w - 30) / 15
            g = math.exp(-((i - 8) / 3.5) ** 2)
            s.circle(gx, y + h - 12 - g * (h - 28) + rnd.uniform(-2, 2), 1.6,
                     fill="#0072B2")
        pts = [(x + 12 + i * (w - 24) / 24,
                y + h - 12 - math.exp(-((i - 12) / 5.2) ** 2) * (h - 28)) for i in range(25)]
        s.polyline(pts, "#1A1A1A", 1.2)
    elif kind == "errfit":  # simplified figure from mockup 05
        xs = [1, 2.2, 3, 4, 5.5, 7, 9.2, 10, 11]
        ys = [2, 3, 5.2, 6.1, 7.2, 8.3, 6.2, 5.5, 3.2]
        dxs = [0.1, 0.15, 0.26, 0.305, 0.36, 0.415, 0.31, 0.275, 0.16]
        dys = [0.2, 0.1, 0.52, 0.61, 0.72, 0.83, 0.62, 0.55, 0.32]

        def gx(xv):
            return x + 12 + xv / 12 * (w - 22)

        def gy(v):
            return y + h - 12 - v / 10 * (h - 24)

        for xv, v, ex, ey in zip(xs, ys, dxs, dys):
            s.line(gx(xv - ex), gy(v), gx(xv + ex), gy(v), "#0072B2", 0.8)
            s.line(gx(xv), gy(v - ey), gx(xv), gy(v + ey), "#0072B2", 0.8)
        pts = [(gx(1 + i * 0.2), gy(-1.13029 + 2.69357 * (1 + i * 0.2)
                                   - 0.20594 * (1 + i * 0.2) ** 2)) for i in range(51)]
        s.polyline(pts, "#1A1A1A", 1.2)
        for xv, v in zip(xs, ys):
            s.circle(gx(xv), gy(v), 1.6, fill="#0072B2")
    elif kind == "multipeak":  # narrow peak at 30 %, taller broader at 65 %
        def g(u):
            return (0.55 * math.exp(-((u - 0.30) / 0.06) ** 2)
                    + math.exp(-((u - 0.65) / 0.12) ** 2))
        pts = [(x + 12 + i * (w - 24) / 60,
                y + h - 12 - g(i / 60) * (h - 28)) for i in range(61)]
        s.polyline(pts, "#0072B2", 1.2)
    elif kind == "twoaxes":  # two point series, axis on left and right
        s.line(x + w - 8, y + 6, x + w - 8, y + h - 10, "#1A1A1A", 1)
        for i in range(10):
            u = i / 9
            s.circle(x + 12 + u * (w - 24), y + h - 12 - u * (h - 30), 1.6,
                     fill="#0072B2")
            s.circle(x + 12 + u * (w - 24), y + 12 + u * (h - 30), 1.6,
                     fill="#D55E00")
    else:  # function
        pts = [(x + 12 + i * (w - 24) / 24,
                y + h / 2 - math.sin(i / 3.2) * (h - 30) / 2) for i in range(25)]
        s.polyline(pts, "#1A1A1A", 1.2)


def mockup3():
    pal = LIGHT
    s = SVG(760, 520)
    welcome_chrome(s, pal, "samples")
    cards = [("First Plot", "Basics", "scatter"),
             ("Two Y Axes", "Axes", "twoaxes"),
             ("Fit with Error Bars", "Fitting", "errfit"),
             ("Function Plots", "Functions", "function"),
             ("Exponential Decay", "Fitting", "decay"),
             ("Multi-Peak Spectrum", "Fitting", "multipeak")]
    x0, y0, cw, ch, gap = 260, 84, 152, 176, 12
    for i, (title, tag, kind) in enumerate(cards):
        cx = x0 + (i % 3) * (cw + gap)
        cy = y0 + (i // 3) * (ch + gap)
        s.rect(cx, cy, cw, ch, fill=pal["cardFill"], rx=8, stroke=pal["separator"], sw=1)
        s.rect(cx + 8, cy + 8, cw - 16, 100, fill="#FFFFFF", rx=4,
               stroke=pal["separator"], sw=0.5)
        mini_plot(s, cx + 8, cy + 8, cw - 16, 100, kind)
        s.text(cx + 10, cy + 126, title, size=12, weight="500", fill=pal["label"])
        s.text(cx + 10, cy + 142, tag, size=10, fill=pal["secondary"])
    s.save("03-welcome.svg")


def mockup4():
    pal = LIGHT
    s = SVG(760, 520)
    welcome_chrome(s, pal, "learn")
    tutorials = [
        ("Your first plot", "Enter a few values and plot them", "5 min", True),
        ("Import a data file", "Bring in a text file and check what was read", "5 min", False),
        ("Plot a function", "Draw y = f(x) and fill a column from a formula", "5 min", False),
        ("Fit a curve", "Fit a polynomial to data with error bars", "8 min", False),
        ("Clean a noisy signal", "Find the frequencies, filter, and smooth", "8 min", False),
        ("Export for publication", "Set the size, check the fonts, save a PDF", "5 min", False),
    ]
    x0, w = 268, 460
    y = 96
    for title, desc, dur, done in tutorials:
        if done:
            s.circle(x0 + 8, y - 4, 7, fill="none", stroke=pal["accent"], sw=1.25)
            icon(s, "check", x0 + 8, y - 4, 9, pal["accent"], sw=1.5)
        tx = x0 + 24
        s.text(tx, y, title, size=13, weight="500", fill=pal["label"])
        s.text(tx, y + 16, f"{desc} · {dur}", size=11, fill=pal["secondary"])
        y += 40
    y += 8
    s.text(x0 + 24, y, "Open the Handbook", size=12, fill=pal["accent"])
    s.save("04-welcome-learn.svg")


if __name__ == "__main__":
    mockup1(False)
    mockup1(True)
    mockup2()
    mockup3()
    mockup4()
    mockup5()
