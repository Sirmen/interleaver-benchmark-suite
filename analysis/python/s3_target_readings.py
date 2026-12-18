"""s3_target_readings.py - two Table S3 readings recomputed for all 30 metrics: 'target without the floor on CR'
(MODE nofloor) and 'RES standardized over all rows' (MODE allrows, floor kept).
CR = max{0, C_NN (1 - DER/DER_noint)}, C_NN = noiseActual / target density of the bin.
The reading drops the max{0,.}; CR_z, BE_z are re-standardized over the in-scope rows
(the standardizedOn set) and RES = 0.5 CR_z + 0.5 BE_z, as stored. Validated first:
with the floor, the recomputed CR and RES must equal the stored ones.

Usage
  python s3_target_readings.py <cell_checks.py> <primary results dir> <design CSV> [nofloor|allrows]
The design CSV is the one metric_scorecard writes with 'exportDesign'.
R.T. Sirmen, 2026-12"""
import sys, glob, os, numpy as np, h5py
sys.path.insert(0, os.path.dirname(sys.argv[1]))
import importlib.util
spec = importlib.util.spec_from_file_location('cc', sys.argv[1]); cc = importlib.util.module_from_spec(spec); spec.loader.exec_module(cc)
primary, design = sys.argv[2], sys.argv[3]
MODE = sys.argv[4] if len(sys.argv) > 4 else 'nofloor'   # 'nofloor' or 'allrows'
NU = 0.2 * np.linspace(0.90, 1.34, 5)   # eccReal = t/n = 0.2

def load(f):
    h = h5py.File(f, 'r'); g = h[[k for k in h.keys() if k != '#refs#'][0]]
    names = [''.join(chr(c) for c in h[r][()].flatten()) for r in g['methodNames'][()].flatten()]
    on = [''.join(chr(c) for c in h[r][()].flatten()) for r in g['standardizedOn'][()].flatten()]
    d = {k: g[k][()].flatten() for k in g.keys() if k not in ('methodNames', 'standardizedOn')}
    return names, on, d

files = sorted(glob.glob(os.path.join(primary, 'correlation_data_*.mat')))
C, names_all = cc.build_cells(files, design, 15)
worst = 0
for ci, f in enumerate(files):
    nm, on, d = load(f)
    meth = np.array([nm[int(i) - 1] for i in d['methodID']])
    cnn = d['noiseActual'] / NU[d['noiseBin'].astype(int) - 1]
    crnf = cnn * (1 - d['decodeErrRate'] / d['decErrRate_woInt'])
    ref = np.isin(meth, on)
    z = lambda v: (v - v[ref].mean()) / v[ref].std(ddof=1)
    res_chk = 0.5 * z(np.maximum(0, crnf)) + 0.5 * z(d['BE'])
    e1 = np.nanmax(abs(np.maximum(0, crnf) - d['CR'])); e2 = np.nanmax(abs(res_chk - d['RES']))
    worst = max(worst, e1, e2)
    if MODE == 'allrows':
        za = lambda v: (v - v.mean()) / v.std(ddof=1)
        res_nf = 0.5 * za(np.maximum(0, crnf)) + 0.5 * za(d['BE'])
    else:
        res_nf = 0.5 * z(crnf) + 0.5 * z(d['BE'])
    # cell means of res_nf on the same keys build_cells used
    ln = d['encodedLen'].astype(int); keep = (ln > 360) & ~np.isin(meth, list(cc.OUTS))
    idx = {k: i for i, k in enumerate(C[ci]['keys'])}
    gi = np.array([idx[k] for k in zip(meth[keep], ln[keep])])
    v = res_nf[keep]; ok = np.isfinite(v)
    s = np.bincount(gi[ok], weights=v[ok], minlength=len(idx)); c = np.bincount(gi[ok], minlength=len(idx))
    C[ci]['RES_stored'] = C[ci]['RES']; C[ci]['RES'] = np.where(c > 0, s / np.maximum(c, 1), np.nan)
print('validation: max |recomputed - stored| over CR and RES = %.2e' % worst)
print('reading: %s' % MODE)
print('%-16s %8s %8s %6s %6s' % ('metric', 'RES', MODE, 'pass', 'diff'))
for m in cc.TAB4:
    j = names_all.index(m)
    a = []; b = []
    for c in C:
        r_nf = cc.fisher(c, j)
        tmp = dict(c); tmp['RES'] = c['RES_stored']; r0 = cc.fisher(tmp, j)
        a.append(abs(r0)); b.append(abs(r_nf))
    a = np.array(a); b = np.array(b)
    print('%-16s %8.3f %8.3f %3d/8 %+6.3f' % (m, a.mean(), b.mean(), (b >= 0.3).sum(), b.mean() - a.mean()))
