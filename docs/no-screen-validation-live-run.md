# Live-run validation of the no-screen performance changes

**Date:** 2026-08-24
**Validates:** `tsce-performance` — model repo `3f15e0f` (tscehaz optimization + reformat), workflow repo `22f54c8` (vapply row assembly)
**Verdict:** results match. Every deterministic output is bit-identical; the stochastic outputs agree within Monte Carlo noise (largest |z| = 0.93 across 15 tests).

## What was compared

Two full workflow runs of the no-screening stage for California, birth cohorts 1925–1927, `CFG_SEX=FEM`:

| | Path | Run |
| --- | --- | --- |
| A | `~/Documents/data/LWG/CA/no_scrn_FEM/<year>/` | reference (pre-change) |
| B | `~/Documents/data/LWG/CA_combined_workflow/no_scrn_FEM/<year>/` | new code |

One parquet per year, `SQ_NoScr_FEM_mod_CA_<year>.parquet`, ~272 MB each, 218 columns (`V1`–`V217` plus the `kk` chunk id added by `python/stage.py`).

| Year | Rows (both runs) | Size A | Size B |
| --- | --- | --- | --- |
| 1925 | 938,203 | 272,459,904 | 272,462,020 |
| 1926 | 939,263 | 271,550,891 | 271,555,626 |
| 1927 | 940,263 | 270,631,285 | 270,618,531 |

Row counts match exactly in every year. The small size differences are compression, not shape.

## Method

`concat_and_clean()` in `python/stage.py` appends chunks in `glob` order, which is not guaranteed stable between runs, so row order was canonicalised before comparison with a **stable** sort on `kk` (preserving within-chunk order, which is input order):

```python
a = a.sort_values("kk", kind="stable").reset_index(drop=True)
```

That the 202 smoking-history columns then matched row-for-row is itself proof the pairing is correct — those columns are a per-person fingerprint.

## Result 1 — 205 of 217 columns are bit-identical

Identical outcome in all three years:

| Year | Exactly equal | Differing |
| --- | --- | --- |
| 1925 | **205 / 217** | V2, V3, V5, V6, V7, V9, V10–V15 |
| 1926 | **205 / 217** | same 12 |
| 1927 | **205 / 217** | same 12 |

The 12 differing columns are *exactly* the RNG-dependent outputs of `lifetable()`, and nothing else:

| Column | Quantity | Source of randomness |
| --- | --- | --- |
| V2 | `LCAge` | `runif` crossing of the TSCE survival curve |
| V3 | `dthAge_LC` | via `LCSpecMortality()` |
| V5 | `dthAge` | derived from `dthAge_LC` |
| V6 | `LCType` | `histology()` multinomial draw |
| V7 | `LCStage` | `stage()` draw |
| V9 | `lc_prob` | evaluated at the stochastic `dthAge` |
| V10–V15 | `PST[1:6]` | `rweibull` sojourn times |

Everything deterministic matched bit-for-bit: **V1** `sex`, **V4** `dthAge_OC` (taken straight from SHG input column 6), **V8** `burden` (always 0, `treatment()` is commented out), **V16–V116** `pky[0:100]`, **V117–V217** `curryearsquit[0:100]`.

This is the expected outcome, not a partial pass. Every `set.seed()` in the model is commented out, so two live runs draw different random streams — exact equality of the stochastic columns was never achievable.

## Result 2 — stochastic columns agree within noise

Two-sample z-tests, run A vs run B. |z| < 2 is consistent with nothing differing but the RNG stream.

| Metric | 1925 | 1926 | 1927 |
| --- | --- | --- | --- |
| LC incidence | −0.03 | −0.93 | +0.24 |
| mean LC onset age | +0.64 | −0.64 | +0.03 |
| mean death age | −0.14 | +0.07 | −0.23 |
| LC death rate | −0.03 | −0.93 | +0.24 |
| mean `lc_prob` (V9) | −0.15 | −0.21 | −0.18 |

Largest |z| across all 15 tests: **0.93**.

Headline numbers (worst-agreeing year, 1926): LC incidence 0.118780 vs 0.119218 — 0.37% relative, against a standard error on the difference of 0.000472.

Histology (V6) and stage (V7) distributions, 1925, agree to ≤0.0004 in every category:

```
V6  0:0.8798/0.8798  1:0.0182/0.0183  2:0.0537/0.0538  3:0.0162/0.0161  4:0.0321/0.0320
V7  0:0.8798/0.8798  1:0.0171/0.0170  2:0.0112/0.0113  3:0.0052/0.0051
    4:0.0113/0.0112  5:0.0191/0.0190  6:0.0564/0.0566
```

Kolmogorov–Smirnov on age at LC onset (cases only, 1925) — the quantity `tscehaz` actually drives:

```
KS statistic = 0.00277    5% critical value = 0.00573    -> same distribution
```

Onset-age quantiles differ by at most one year at the 5% and 75% points; that is an artifact of `LCAge` living on a one-year grid of `x.5` values, where a tiny CDF shift moves a quantile a full step. The KS statistic is the meaningful measure.

## What this does and does not prove

**Does prove:** the `vapply` row-assembly change in `R/no-screen.R` is exactly correct. All 202 smoking-history columns plus `sex`, `dthAge_OC` and `burden` survive row-for-row, so the input pipeline, chunk splitting, per-person reconstruction and parquet round-trip are unchanged.

**Does not prove:** `tscehaz()` correctness. That function feeds V2 and V9, both in the *differing* set, so the exact-match columns do not exercise it. Confidence in `tscehaz` rests on:

1. the offline unit tests — 198/198 bit-identical against the previous implementation across 2 models × 9 smoking profiles × 11 age arguments (`docs/no-screen-performance-plan.md`), plus 198/198 for `tscesurv`, 144/144 for the `model.*` helpers and 60/60 for `hazardrec`/`cumhazrec`;
2. the distributional agreement above.

The live run is consistent with correctness but cannot independently establish it while the RNG is unseeded.

## Recommendation

To make future refactors verifiable by direct file comparison, two changes are needed together:

1. re-enable `set.seed(seed0)` in `lifetable.R` (currently commented out, along with 13 other `set.seed` calls across the model);
2. add `clusterSetRNGStream()` to the FORK cluster in `R/no-screen.R` and `R/screen.R` — each of the 100 workers currently inherits the parent's RNG state, so parallel runs are not reproducible even with a seed set.

Without both, the deterministic-column check documented here is the strongest available end-to-end signal.

## Reproducing

Requires pandas and a parquet engine; `/home/nick/.venv/timeweave-py3.12/` has pandas 3.0.5 + fastparquet. Peak memory ~3.5 GB for two frames.

```python
import numpy as np, gc
from fastparquet import ParquetFile
base = "~/Documents/data/LWG"          # expand
STOCH = ["V2","V3","V5","V6","V7","V9","V10","V11","V12","V13","V14","V15"]

for y in (1925, 1926, 1927):
    a = ParquetFile(f"{base}/CA/no_scrn_FEM/{y}/SQ_NoScr_FEM_mod_CA_{y}.parquet").to_pandas()
    b = ParquetFile(f"{base}/CA_combined_workflow/no_scrn_FEM/{y}/SQ_NoScr_FEM_mod_CA_{y}.parquet").to_pandas()
    a = a.sort_values("kk", kind="stable").reset_index(drop=True)
    b = b.sort_values("kk", kind="stable").reset_index(drop=True)
    cols = [c for c in a.columns if c != "kk"]
    diff = [c for c in cols
            if not np.array_equal(a[c].to_numpy(), b[c].to_numpy(), equal_nan=True)]
    assert sorted(diff) == sorted(STOCH), f"{y}: unexpected differing columns {diff}"
    pa, pb = (a.V2 > 0).mean(), (b.V2 > 0).mean()
    pool = ((a.V2 > 0).sum() + (b.V2 > 0).sum()) / (2 * len(a))
    z = (pa - pb) / np.sqrt(pool * (1 - pool) * 2 / len(a))
    print(f"{y}: {len(cols)-len(diff)}/{len(cols)} exact, LC incidence z = {z:+.2f}")
    del a, b; gc.collect()
```

The assertion is the important part: it fails if any column outside the known-stochastic set moves, which is the signature of a real regression.
