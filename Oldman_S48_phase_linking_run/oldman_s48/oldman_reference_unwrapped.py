# -*- coding: utf-8 -*-
"""
Oldman River Dam - reference every unwrapped interferogram to a stable area
before the SBAS inversion (step F).

Why: SNAPHU unwraps each pair on its own, so every unwrapped pair carries its
own constant offset. If the offsets are not removed, SBAS adds them up along
the chain of dates and the velocity map gets a large false trend.

What it does (the original files are never changed):
  1. Finds the SNAPHU folder inside F:\\snp\\full (the one with UnwPhase_*.hdr).
  2. Averages the coherence of all pairs and keeps the pixels that are coherent
     in (almost) every pair: mean coherence >= 0.7. Water, fields and the
     reservoir drop out. If fewer than 1000 pixels pass, the most coherent 5 %
     of pixels are used instead. This fixed set of pixels is the reference area.
  3. For every pair: subtracts the median unwrapped phase of the reference area,
     so the reference area is 0 in every pair. Writes the result with the same
     file name and the same .hdr into F:\\snp\\referenced.
  4. Writes quality-check files into F:\\snp\\referenced_QC:
       reference_offsets.csv     offset removed from each pair (rad and mm)
       mean_coherence.img/.hdr   average coherence of all pairs (open in SNAP)
       reference_mask.img/.hdr   1 = pixel used as reference area (open in SNAP)
Works with numpy if it is installed, and without numpy (slower) if it is not.
"""
from __future__ import print_function
import argparse
import array
import math
import os
import re
import sys
import time

WAVELENGTH_M = 0.05546576   # Sentinel-1 C-band
RAD_TO_MM = WAVELENGTH_M / (4.0 * math.pi) * 1000.0   # 4.41 mm per radian

try:
    import numpy as np
    HAVE_NUMPY = True
except Exception:
    HAVE_NUMPY = False


# ---------------------------------------------------------------- headers
def read_header(path):
    with open(path, "r") as f:
        text = f.read()

    def get(key, default=None):
        m = re.search(r"^\s*" + key + r"\s*=\s*([^\r\n]+)", text, re.I | re.M)
        return m.group(1).strip() if m else default

    h = {
        "samples": int(get("samples")),
        "lines": int(get("lines")),
        "bands": int(get("bands", "1")),
        "offset": int(get("header offset", "0")),
        "dtype": int(get("data type")),
        "byteorder": int(get("byte order", "0")),
    }
    if h["dtype"] != 4:
        raise ValueError("%s: data type %d, expected 4 (float32)" % (path, h["dtype"]))
    if h["bands"] != 1:
        raise ValueError("%s: %d bands, expected 1" % (path, h["bands"]))
    return h


def write_simple_header(path, samples, lines, description, band_name):
    with open(path, "w") as f:
        f.write("ENVI\n")
        f.write("description = {%s}\n" % description)
        f.write("samples = %d\nlines = %d\nbands = 1\nheader offset = 0\n" % (samples, lines))
        f.write("file type = ENVI Standard\ndata type = 4\ninterleave = bsq\n")
        f.write("byte order = %d\n" % (0 if sys.byteorder == "little" else 1))
        f.write("band names = { %s }\n" % band_name)


# ---------------------------------------------------------------- raster I/O
def _pick_order(raw_le, raw_be, expect_0_1):
    """Return 'le' or 'be'. Only used for the coherence files, whose .hdr
    says big-endian although SNAP writes them in the PC's own order."""
    def score(vals):
        good = 0
        n = 0
        for v in vals:
            n += 1
            if v == v and (0.0 <= v <= 1.0 if expect_0_1 else abs(v) < 1e4):
                good += 1
        return good / float(max(n, 1))
    return "le" if score(raw_le) >= score(raw_be) else "be"


def read_float32(path, h, force_order=None):
    """Read one float32 band. force_order: None = trust header, 'le' or 'be'."""
    n = h["samples"] * h["lines"]
    order = force_order or ("be" if h["byteorder"] == 1 else "le")
    size = os.path.getsize(path)
    if size < h["offset"] + 4 * n:
        raise IOError("%s is %d bytes, expected at least %d" % (path, size, h["offset"] + 4 * n))
    if HAVE_NUMPY:
        a = np.fromfile(path, dtype=("<f4" if order == "le" else ">f4"),
                        count=n, offset=h["offset"])
        return a.astype(np.float32)
    a = array.array("f")
    with open(path, "rb") as f:
        f.seek(h["offset"])
        a.fromfile(f, n)
    if (order == "le") != (sys.byteorder == "little"):
        a.byteswap()
    return a


def write_float32(path, data, order):
    """Write float32 data in byte order 'le' or 'be'."""
    if HAVE_NUMPY:
        np.asarray(data, dtype=("<f4" if order == "le" else ">f4")).tofile(path)
        return
    a = array.array("f", data)
    if (order == "le") != (sys.byteorder == "little"):
        a.byteswap()
    with open(path, "wb") as f:
        a.tofile(f)


def coherence_order(path, h):
    """Decide the real byte order of a coherence file from its values."""
    n = min(h["samples"] * h["lines"], 200000)
    with open(path, "rb") as f:
        f.seek(h["offset"])
        raw = f.read(4 * n)
    le = array.array("f")
    le.frombytes(raw) if hasattr(le, "frombytes") else le.fromstring(raw)
    be = array.array("f", le)
    be.byteswap()
    if sys.byteorder != "little":
        le, be = be, le
    step = max(1, n // 20000)
    return _pick_order(le[::step], be[::step], True)


# ---------------------------------------------------------------- helpers
def median_iqr(values):
    if HAVE_NUMPY:
        q25, q50, q75 = np.percentile(values, [25, 50, 75])
        return float(q50), float(q75 - q25)
    v = sorted(values)
    n = len(v)

    def pct(p):
        k = (n - 1) * p
        lo = int(math.floor(k))
        hi = min(lo + 1, n - 1)
        return v[lo] + (v[hi] - v[lo]) * (k - lo)
    return pct(0.5), pct(0.75) - pct(0.25)


def find_snaphu_folder(root):
    """The SNAPHU folder is the folder (root or a sub-folder) holding UnwPhase_*.hdr."""
    hits = []
    for dirpath, dirnames, filenames in os.walk(root):
        if any(f.startswith("UnwPhase_") and f.endswith(".hdr") for f in filenames):
            hits.append(dirpath)
    if not hits:
        raise SystemExit("ERROR: no UnwPhase_*.hdr file found anywhere inside %s" % root)
    if len(hits) > 1:
        raise SystemExit("ERROR: more than one folder with UnwPhase files inside %s:\n  %s"
                         % (root, "\n  ".join(hits)))
    return hits[0]


def needed_by_graph(graph_path):
    with open(graph_path, "r") as f:
        text = f.read()
    return sorted(set(re.findall(r"(UnwPhase_[^\\/<>\s]+\.snaphu\.hdr)", text)))


# ---------------------------------------------------------------- main
def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--snp-root", default=r"F:\snp\full")
    p.add_argument("--out", default=r"F:\snp\referenced")
    p.add_argument("--qc", default=r"F:\snp\referenced_QC")
    p.add_argument("--coh-min", type=float, default=0.7)
    p.add_argument("--min-pixels", type=int, default=1000)
    p.add_argument("--top-percent", type=float, default=5.0)
    p.add_argument("--check-graph", default=None,
                   help="step F graph: check that every file it reads was written")
    p.add_argument("--ref-x", type=int, default=None,
                   help="optional reference point: pixel X in the radar-geometry product "
                        "(Oldman_IW2_FULL_ifg_Flt, read it in SNAP Pixel Info or Pin Manager)")
    p.add_argument("--ref-y", type=int, default=None, help="pixel Y of the reference point")
    p.add_argument("--ref-half-x", type=int, default=10,
                   help="half window in X (range) around the point; 10 -> 21 pixels, about 80 m")
    p.add_argument("--ref-half-y", type=int, default=3,
                   help="half window in Y (azimuth) around the point; 3 -> 7 lines, about 100 m")
    p.add_argument("--ref-point-coh", type=float, default=0.5,
                   help="only window pixels with at least this mean coherence are used")
    p.add_argument("--pure", action="store_true", help=argparse.SUPPRESS)
    a = p.parse_args()

    global HAVE_NUMPY
    if a.pure:
        HAVE_NUMPY = False
    t0 = time.time()
    print("Python %s, numpy: %s" % (sys.version.split()[0],
          np.__version__ if HAVE_NUMPY else "not installed (slower mode, still correct)"))

    src = find_snaphu_folder(a.snp_root)
    print("SNAPHU folder : %s" % src)
    if os.path.abspath(a.out).lower() == os.path.abspath(src).lower():
        raise SystemExit("ERROR: output folder must differ from the SNAPHU folder")

    unw_hdrs = sorted(f for f in os.listdir(src)
                      if f.startswith("UnwPhase_ifg_") and f.endswith(".snaphu.hdr"))
    pairs = []
    for hdr in unw_hdrs:
        key = hdr[len("UnwPhase_ifg_"):-len(".snaphu.hdr")]          # IW2_VV_d1_d2
        unw_img = os.path.join(src, hdr[:-4] + ".img")
        coh_img = os.path.join(src, "coh_" + key + ".snaphu.img")
        coh_hdr = os.path.join(src, "coh_" + key + ".snaphu.hdr")
        for f in (unw_img, coh_img, coh_hdr):
            if not os.path.exists(f):
                raise SystemExit("ERROR: missing file %s" % f)
        pairs.append((key, hdr, unw_img, coh_hdr, coh_img))
    print("Pairs found   : %d" % len(pairs))
    if not pairs:
        raise SystemExit("ERROR: no pairs")

    h0 = read_header(os.path.join(src, pairs[0][1]))
    W, H = h0["samples"], h0["lines"]
    N = W * H
    print("Image size    : %d x %d pixels" % (W, H))

    # ---- 1. mean coherence of all pairs
    corder = coherence_order(pairs[0][4], read_header(pairs[0][3]))
    print("Coherence files are stored as %s-endian (their .hdr says otherwise; "
          "that is a SNAP labelling quirk)" % ("little" if corder == "le" else "big"))
    if HAVE_NUMPY:
        csum = np.zeros(N, dtype=np.float64)
    else:
        csum = [0.0] * N
    for i, (key, hdr, unw_img, coh_hdr, coh_img) in enumerate(pairs):
        hc = read_header(coh_hdr)
        if (hc["samples"], hc["lines"]) != (W, H):
            raise SystemExit("ERROR: %s has a different size" % coh_img)
        c = read_float32(coh_img, hc, force_order=corder)
        if HAVE_NUMPY:
            c = np.where(np.isfinite(c), c, 0.0)
            csum += np.clip(c, 0.0, 1.0)
        else:
            csum = [s + (x if 0.0 <= x <= 1.0 else 0.0) for s, x in zip(csum, c)]
        if (i + 1) % 25 == 0 or i + 1 == len(pairs):
            print("  coherence read %d / %d" % (i + 1, len(pairs)))
    if HAVE_NUMPY:
        cmean = (csum / len(pairs)).astype(np.float32)
    else:
        cmean = [s / len(pairs) for s in csum]

    # ---- 2. reference area
    thr = a.coh_min
    min_needed = 50
    if a.ref_x is not None or a.ref_y is not None:
        # ---- 2a. user-chosen reference point (pixel X/Y of the radar-geometry product)
        if a.ref_x is None or a.ref_y is None:
            raise SystemExit("ERROR: give both --ref-x and --ref-y")
        if not (0 <= a.ref_x < W and 0 <= a.ref_y < H):
            raise SystemExit("ERROR: reference point X=%d Y=%d is outside the image (%d x %d)"
                             % (a.ref_x, a.ref_y, W, H))
        x0, x1 = max(0, a.ref_x - a.ref_half_x), min(W - 1, a.ref_x + a.ref_half_x)
        y0, y1 = max(0, a.ref_y - a.ref_half_y), min(H - 1, a.ref_y + a.ref_half_y)
        win = [y * W + x for y in range(y0, y1 + 1) for x in range(x0, x1 + 1)]
        thr = a.ref_point_coh
        wc = [float(cmean[k]) for k in win]
        idx = [k for k, v in zip(win, wc) if v >= thr]
        print("Reference point: X=%d Y=%d, window X %d-%d, Y %d-%d (%d pixels), "
              "mean coherence in window %.2f"
              % (a.ref_x, a.ref_y, x0, x1, y0, y1, len(win), sum(wc) / len(wc)))
        min_needed = 10
        if len(idx) < min_needed:
            raise SystemExit("ERROR: only %d pixels in the window have mean coherence >= %.2f. "
                             "Choose a more stable spot (bare ground, rock, road, building)."
                             % (len(idx), thr))
        if HAVE_NUMPY:
            idx = np.array(idx, dtype=np.int64)
        n_ref = len(idx)
    elif HAVE_NUMPY:
        idx = np.nonzero(cmean >= thr)[0]
        if idx.size < a.min_pixels:
            thr = float(np.percentile(cmean, 100.0 - a.top_percent))
            idx = np.nonzero(cmean >= thr)[0]
            print("Only few pixels reach mean coherence %.2f; using the top %.0f %% instead"
                  % (a.coh_min, a.top_percent))
        n_ref = int(idx.size)
    else:
        idx = [k for k, v in enumerate(cmean) if v >= thr]
        if len(idx) < a.min_pixels:
            srt = sorted(cmean)
            thr = srt[int(len(srt) * (1.0 - a.top_percent / 100.0))]
            idx = [k for k, v in enumerate(cmean) if v >= thr]
            print("Only few pixels reach mean coherence %.2f; using the top %.0f %% instead"
                  % (a.coh_min, a.top_percent))
        n_ref = len(idx)
    print("Reference area: %d pixels (%.2f %% of the image) with mean coherence >= %.3f"
          % (n_ref, 100.0 * n_ref / N, thr))
    if n_ref < min_needed:
        raise SystemExit("ERROR: reference area too small (%d pixels)" % n_ref)

    if not os.path.isdir(a.out):
        os.makedirs(a.out)
    if not os.path.isdir(a.qc):
        os.makedirs(a.qc)
    native = "le" if sys.byteorder == "little" else "be"
    write_float32(os.path.join(a.qc, "mean_coherence.img"), cmean, native)
    write_simple_header(os.path.join(a.qc, "mean_coherence.hdr"), W, H,
                        "mean coherence of %d pairs" % len(pairs), "mean_coherence")
    if HAVE_NUMPY:
        mask = np.zeros(N, dtype=np.float32)
        mask[idx] = 1.0
    else:
        mask = [0.0] * N
        for k in idx:
            mask[k] = 1.0
    write_float32(os.path.join(a.qc, "reference_mask.img"), mask, native)
    write_simple_header(os.path.join(a.qc, "reference_mask.hdr"), W, H,
                        "1 = reference area", "reference_mask")

    # ---- 3. reference every pair
    rows = []
    for i, (key, hdr, unw_img, coh_hdr, coh_img) in enumerate(pairs):
        hu = read_header(os.path.join(src, hdr))
        if (hu["samples"], hu["lines"]) != (W, H):
            raise SystemExit("ERROR: %s has a different size" % unw_img)
        u = read_float32(unw_img, hu)
        if HAVE_NUMPY:
            vals = u[idx]
            vals = vals[np.isfinite(vals)]
        else:
            vals = [u[k] for k in idx]
            vals = [v for v in vals if v == v and abs(v) != float("inf")]
        if len(vals) < 50:
            raise SystemExit("ERROR: %s has almost no valid values in the reference area" % unw_img)
        ref, iqr = median_iqr(vals)
        if HAVE_NUMPY:
            out = (u - np.float32(ref)).astype(np.float32)
        else:
            out = [v - ref for v in u]
        order = "be" if hu["byteorder"] == 1 else "le"      # keep the order its .hdr states
        write_float32(os.path.join(a.out, os.path.basename(unw_img)), out, order)
        with open(os.path.join(src, hdr), "r") as fi, open(os.path.join(a.out, hdr), "w") as fo:
            fo.write(fi.read())
        rows.append((key, ref, ref * RAD_TO_MM, iqr, len(vals)))
        if (i + 1) % 25 == 0 or i + 1 == len(pairs):
            print("  referenced %d / %d" % (i + 1, len(pairs)))

    with open(os.path.join(a.qc, "reference_offsets.csv"), "w") as f:
        f.write("pair,offset_removed_rad,offset_removed_mm_LOS_equivalent,"
                "spread_IQR_in_reference_area_rad,pixels_used\n")
        for r in rows:
            f.write("%s,%.4f,%.2f,%.4f,%d\n" % r)

    offs = [r[1] for r in rows]
    mean_off = sum(offs) / len(offs)
    print("")
    print("Offset removed per pair: mean %.2f rad (%.1f mm), min %.2f, max %.2f rad"
          % (mean_off, mean_off * RAD_TO_MM, min(offs), max(offs)))
    wide = [r for r in rows if r[3] > math.pi]
    if wide:
        print("Pairs whose reference area is spread over more than pi rad "
              "(possible unwrapping errors there): %d - see reference_offsets.csv" % len(wide))

    # ---- 4. check against the step F graph
    if a.check_graph:
        need = needed_by_graph(a.check_graph)
        missing = [n for n in need
                   if not (os.path.exists(os.path.join(a.out, n)) and
                           os.path.exists(os.path.join(a.out, n[:-4] + ".img")))]
        print("Step F graph needs %d files, %d missing" % (len(need), len(missing)))
        if missing:
            for m in missing[:20]:
                print("  missing: %s" % m)
            raise SystemExit("ERROR: referenced folder is incomplete")
    print("Done in %.1f minutes. Referenced files: %s" % ((time.time() - t0) / 60.0, a.out))
    print("Quality-check files: %s" % a.qc)


if __name__ == "__main__":
    main()
