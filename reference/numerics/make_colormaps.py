"""Colormap stops for heatmaps/contours. Source of truth: matplotlib's colormap tables.
Run: uv run --with matplotlib python make_colormaps.py
Each map is 17 sRGB stops at t = 0, 1/16, ..., 1. The app interpolates linearly in sRGB between stops."""
import json, matplotlib
from matplotlib import colormaps
out = {"_about": "17 evenly spaced sRGB stops per map, hex, from matplotlib %s. Interpolate linearly in sRGB between neighbouring stops." % matplotlib.__version__}
for name, src in [("viridis", "viridis"), ("magma", "magma"), ("cividis", "cividis"), ("gray", "gray"), ("blueRed", "RdBu_r")]:
    cm = colormaps[src]
    out[name] = ["#%02X%02X%02X" % tuple(round(c * 255) for c in cm(i / 16)[:3]) for i in range(17)]
json.dump(out, open("colormaps.json", "w"), indent=1)
for k, v in out.items(): print(k, v if k == "_about" else " ".join(v))
