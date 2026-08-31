# Speeding up the screening stage

## Context

The screening stage is the long pole: it runs **8 sequential 100-worker clusters** per (state, birth-year) task — 2 cessation levels × 4 coverage levels — against the no-screen stage's one. The `tscehaz()` optimization already landed helps it (`screening_newages.R:84` calls `tscehaz` over the full `startAge:100` range), but that turns out not to be where the remaining time goes.

Profiling the screening body (`Rprof`, 3,000 people, cov=100, cess=15) gives a lopsided answer:

| Function | % of total | % self |
| --- | --- | --- |
| `[.data.frame` | **72.6** | 16.0 |
| `[[.data.frame` | 43.7 | 10.9 |
| `%in%` | 23.1 | 9.7 |
| `sys.call` | 11.7 | 11.7 |
| `tscehaz` | 6.8 | 5.3 |

**The screening arm is dominated by data.frame indexing overhead, not by model computation.** `tscehaz` — the actual natural-history engine — is under 7% (it would have been ~34% before the optimization already merged).

Two sources account for essentially all of it:

1. `input2` stays a **data.frame** after `read.csv`, and `screen.R` takes **six row slices per person** off a 3,000×223 frame. `[.data.frame` is a slow generic: it calls `sys.call`, does name matching via `%in%`, and allocates heavily. This is the 72%.
2. `screening.R` builds a **data.frame per person** (`tscrmat`, 37×3) and then does `tscrmat$eligible[tscrmat$year==calyr] <- 1` inside the year loop — a `$<-.data.frame` copy plus a 37-element logical scan, per person per year. It also recomputes `utrate` (a `cbind` over the 37-row uptake table) per person, though it depends only on `target`, which is constant for the whole call.

## Measured results

All four changes below, benchmarked over all 8 (cessation, coverage) combinations, 3,000 people:

| | now | planned | |
| --- | --- | --- | --- |
| screening compute, per 10k chunk | ~102 s | ~9 s | **11.8×** |
| input `read.csv` (8×) | ~3 s | ~3 s | unchanged |
| **total per (state, birth-year) task** | **~105 s** | **~9 s** | **11.2×** |

Per-combination detail, and the identity check that matters:

```
  cess=0   cov=18   base  3.66  opt  0.26  (13.9x)  identical=TRUE
  cess=0   cov=28   base  3.68  opt  0.27  (13.6x)  identical=TRUE
  cess=0   cov=50   base  3.77  opt  0.28  (13.5x)  identical=TRUE
  cess=0   cov=100  base  3.84  opt  0.29  (13.1x)  identical=TRUE
  cess=15  cov=18   base  3.86  opt  0.32  (11.9x)  identical=TRUE
  cess=15  cov=28   base  3.88  opt  0.35  (11.1x)  identical=TRUE
  cess=15  cov=50   base  3.89  opt  0.38  (10.2x)  identical=TRUE
  cess=15  cov=100  base  3.91  opt  0.43  ( 9.0x)  identical=TRUE
```

Every combination produces **bit-identical output**. None of these changes touches an RNG draw, so the random stream is preserved exactly.

## Change 1 — `input2` as a matrix (the big one)

`R/screen.R`, immediately after the uptake flag columns are appended and before `numScrn` is computed:

```r
  N0<-N0+1
  input2[,N0]<-1 # Target uptake rate 100%
  input2 <- as.matrix(input2)   # all-numeric; avoids [.data.frame in the per-person loop
```

One line, measured **4.08 s → 0.84 s (4.9×)** on a single combination, output identical.

Safe because `input2` is entirely numeric and the six slices feed a `c(...)` that coerces to a list either way: `input2[i,1:8]` becomes a named numeric vector instead of a 1-row data.frame, and `c(vec8, scalar, list(...), ...)` still yields the same 13-element list that `screening()` reads via `inp1[[1]]`…`inp1[[13]]`. Verified by `identical()` on the full output.

## Change 2 — `tscrmat` as plain vectors

`scrn-M/screening.R` and `scrn-FEM/screening.R`. Replace the per-person data.frame:

```r
  auxyrs0<-2014:2050
  yr0<-auxyrs0[1]
  tscr_eligible<-numeric(length(auxyrs0))
  tscr_screen<-numeric(length(auxyrs0))
```

the two writes inside the year loop:

```r
     if(calyr<=2050){tscr_eligible[calyr-yr0+1]<-1}
      if(calyr<=2050){tscr_screen[calyr-yr0+1]<-1}
```

and the tail of the return:

```r
  return(c(..., count_cess, fuy, tscr_eligible, tscr_screen))
```

Same 37+37 values in the same positions, so `screen.R`'s `out2` slice `output2[(16+numScrn):(16+numScrn+length(2014:2050)*2-1)]` is unaffected.

## Change 3 — hoist `utrate` out of the per-person call

`R/screen.R`, next to the existing `uptake <<- read.csv(...)` (line 48), mirroring that established global pattern:

```r
  uptake <<- read.csv(uptake_file, header=T)
  utrate_by_target <<- lapply(seq_len(4), function(n1)
    cbind(uptake[,1], round(uptake[,n1+1]/uptake[nrow(uptake),n1+1], 3)))
```

and in both `screening.R` copies:

```r
     utrate<-utrate_by_target[[n1]]
```

This computes the rescale once per worker instead of once per person — a ~10,000× reduction in calls. The four entries correspond to `tarscrvec <- c(18, 28, 50, 100)`, so `n1` indexes it directly.

## Change 4 — direct year index instead of a scan

Both `screening.R` copies. `ut0` currently scans all 37 rows per person-year, via `ifelse` used on scalars:

```r
      ut0<-if(calyr<2050) utrate[calyr-yr0+1,2] else utrate[nrow(utrate),2]
```

Guarded by the existing `calyr>=2015` condition, so the index is always in range. Depends on the uptake file's `Year` column being contiguous from `yr0`, which it is (2014–2050, 37 rows).

## Deliberately not doing

Both were measured and rejected, so they don't get revisited:

- **Hoisting `read.csv` across the 8 combinations.** Each chunk CSV is read 8 times, once per (cess, cov). Measured at 0.34 s per read, so 2.74 s → 0.34 s saves ~2.4 s against a 93 s compute saving. It would require inverting `screen.R`'s loop nest (cluster over `k`, iterate combos inside the worker), which changes the parallel decomposition and the failure granularity. Not worth it.
- **Vectorizing `hzocm()`.** Its trailing loop grows `hz` with `c()` and it is called ~50× per `newages()` call, but it is only ~3% of screening time after Changes 1–4. Real but not worth a cross-repo change on its own.

## A correctness finding (not part of this work)

While profiling I found that `getscreen()` returns **different-length vectors on different paths**, and one of them is reachable:

| Path | Return length |
| --- | --- |
| Normal (`screening_core.R:110`) | 18 |
| True positive + procedural death (`:75`) | **9** |
| False positive + procedural death (`:33`, `:49`) | 8 |

The caller reads `output[9]`=detected, `output[10]`=tp, `output[11:18]`=fp. Forcing a procedural death confirms the effect:

```
out_tp: length= 9   output[9]=1   output[10]=NA  output[11:18]=NA,NA,...
out_fp: length=18   output[9]=0   output[10]=0   output[11:18]=NA,NA,...
```

So when someone dies of a complication after a **true-positive** screen, `detected` still lands correctly at position 9, but `tp` and the eight follow-up procedure flags come back `NA` — the `-fuy_` record for that screening age loses both the TP marker and the procedures that were actually performed. That biases procedure counts downward, precisely for the cases that caused a death.

It does not crash, and it is rare (0 occurrences in 3,000 people at cov=100). The 8-element false-positive returns are **unreachable**: `complications()` evaluates `dthprob[true, temp]` with `true=0`, which selects zero rows, so `death` is always 0 on that branch.

This is a correctness issue, not a performance one, and should be fixed separately — bundling it into a performance change would break the bit-identical verification below.

## Verification

1. **Bit-identical per combination.** Run the screening body before and after under a fixed top-level seed, serially (not `clusterMap` — FORK workers have no reproducible parallel RNG), for all 8 (cess, cov) combinations, and `identical()` the `out2` and `fuy2` matrices. Already passing 8/8 for all four changes together.
2. **Shape check.** `out2` must stay 90 columns and `fuy2` `9*(scredage-scrstage+1)` = 279, each with the leading zero row intact.
3. **Live run comparison.** Same method as `docs/no-screen-validation-live-run.md`: the deterministic columns must match exactly and the stochastic ones within Monte Carlo noise. Note the screening output has a different deterministic/stochastic split from the no-screen output, so that column classification needs redoing before it can be used as an assertion.
4. **Timing.** Expect ~105 s → ~9 s per (state, birth-year) task at 10k people per chunk.

## Risks

- Changes 3 and 4 introduce a **cross-repo contract**: `screening.R` now requires the `utrate_by_target` global that `screen.R` defines. The model repo's copies will fail if run against an older `screen.R`. Both repos must move together, as they did for the `tscehaz`/`vapply` pair.
- `scrn-M/screening.R` and `scrn-FEM/screening.R` differ only by one stale comment on line 59 (`18, 22, 100%` vs `15%,30%,50%,100%`, neither matching the current `c(18, 28, 50, 100)`). Apply the same patch to both and normalise that comment while there.
- Change 1 assumes `input2` is entirely numeric. It is today — every column comes from the no-screen CSV plus numeric flag columns — but a future non-numeric column would silently coerce the whole matrix to character. A `stopifnot(is.numeric(input2))` after the conversion would make that fail loudly.
