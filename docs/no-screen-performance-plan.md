# Speed up the no-screen R model

## Context

The no-screening stage takes ~3 minutes per (state, birth-year) chunk and ~4 hours across 258 nodes for a full 50-state run. The question that prompted this was whether the `for (i in 1:N)` loop in [R/no-screen.R:30](../R/no-screen.R#L30) can be replaced with an apply-type function.

It can, and it is worth doing — but profiling shows that is not where the time goes. Apply-family functions are not faster than `for` in R; they are loops that still invoke an R closure per element. The gain from switching is entirely from eliminating the quadratic `out1 <- rbind(out1, ...)` accumulation.

The dominant cost is `tscehaz()` in `TSCE_formulas_updated.R`, which accounts for **96% of `lifetable()`**.

### Measured (R 4.3.3, JIT level 3, worst-case smoker profile)

| Component | Now | After | Note |
| --- | --- | --- | --- |
| `tscehaz(model, profile, 45:100)` | 15.8 ms/person | 2.24 ms/person | **7.0×**, bit-identical |
| `lifetable()` total | 16.4 ms/person | ~2.9 ms/person | tscehaz is 96% of it |
| Per 10k-person chunk (compute) | ~164 s | ~29 s | |
| `rbind` accumulation, 10k × 217 | 32.5 s | 0.02 s | quadratic today |
| **Chunk total** | **~196 s** | **~29 s** | ~6.7× |

Root cause in `tscehaz`: for each age `ti` it runs an inner recursion over `j = k..1`, calling `model(j, profile)` and `hazardrec(...)` — about 3,836 iterations × 2 R closure calls per person. `model(j, profile)` depends only on `profile$dose[j]`, so it returns the same value for the same `j` at every age and is recomputed roughly 40× more than necessary.

Decisions taken: **pure R only** (no Rcpp, no new dependencies, bit-identical output), applied to **all four variant directories**.

## Change 1 — Optimize `tscehaz()` (the real win)

Replace `tscehaz` in `TSCE_formulas_updated.R`. Two changes: hoist `model()` out of the age loop into a precomputed 5 × `maxk` parameter matrix, and inline the body of `hazardrec()` to remove a closure call per inner iteration. Keep `hval` and `sum(hval)` — accumulating into a running total instead reorders the floating-point summation and perturbs results by ~1e-17.

```r
tscehaz <- function (model, profile, age)
{
        if (max(age) > max(profile$breaks)) {
                warning("aligning last break point in profile$breaks ")
                profile$breaks[length(profile$breaks)] <- max(age)
        }
        lag <- model(1, profile)[5]
        hazard <- numeric(length(age))
        brk <- profile$breaks
        # model(j, profile) depends only on profile$dose[j], so evaluate each j
        # once here instead of once per (age, j) pair inside the loop below.
        maxk <- sum(brk < max(age) - lag) + 1L
        P <- vapply(seq_len(maxk), function(j) model(j, profile), numeric(5))
        a0v <- P[1,]; Atv <- P[2,]; Btv <- P[3,]; Ctv <- P[4,]
        ic <- 1L
        for (ti in age) {
                if (ti >= lag) {
                t2 <- c(brk[brk < ti-lag], ti-lag)
                k <- length(t2)
                t21 <- t2 - c(0, t2[seq_len(k-1L)])
                # hazardrec() inlined; w/dw are hi[1]/hi[2] in the original
                w <- 0; dw <- 0
                hval <- numeric(k)
                for (j in k:1) {
                        a0 <- a0v[j]; At <- Atv[j]; Bt <- Btv[j]; Ct <- Ctv[j]
                        tt <- t21[j]
                        w <- w * a0
                        dw <- dw * a0
                        eA <- exp(-At * tt); eB <- exp(-Bt * tt)
                        f1 <- (Bt - w) * eA
                        f2 <- (At - w) * eB
                        f <- (f1 - f2)
                        if (dw == 0) {
                                dw <- At * Bt
                        }
                        dfdt <- dw * (eB - eA)
                        dw <- ((Bt - At)^2) * exp(-(At + Bt) * tt) * dw/f/f/a0
                        w <- (At * f1 - Bt * f2)/f/a0
                        hval[j] <- Ct * dfdt/f
                }
                hazard[ic] <- sum(hval)
                ic <- ic + 1
              }
                else
                  {
                    hazard[ic]=0
                    ic<-ic+1
                  }
        }
        return(hazard)
      }
```

Leave `hazardrec()` in place — it is part of the file's public surface even though `tscehaz` no longer calls it. Leave `tscesurv()` alone: it has the same structure but is never called in production (only in commented-out examples).

### Apply to all four copies

`TSCE_formulas_updated.R` is byte-identical in all four variant directories of the model repo (md5 `6c37bf33d9b2db99d508c790bc694bf1`):

- `../../LungScreeningModelUSStates/no-scrn-M/TSCE_formulas_updated.R`
- `../../LungScreeningModelUSStates/no-scrn-FEM/TSCE_formulas_updated.R`
- `../../LungScreeningModelUSStates/scrn-M/TSCE_formulas_updated.R`
- `../../LungScreeningModelUSStates/scrn-FEM/TSCE_formulas_updated.R`

Edit one and copy it over the other three so the identity is preserved — re-check with `md5sum */TSCE_formulas_updated.R` afterwards. The screening arm benefits too: `scrn-*/screening_newages.R:84` calls `tscehaz(model, profile, startAge:100)`, the worst-case full range, for every person who quits at screening.

## Change 2 — Replace the loop in `no-screen.R` (the original question)

In [R/no-screen.R](../R/no-screen.R), lines 19 and 30–37:

```r
  out1 <- t(vapply(seq_len(N),
                   function(i) as.numeric(unlist(lifetable(inp[i,], age, d, seed0 + i)[1:12])),
                   numeric(217L)))   # 9 scalars + PST[6] + pky[101] + curryearsquit[101]
```

and drop the now-unused `out1 <- NULL` initialiser above the loop.

Notes:

- `vapply` rather than `sapply`/`lapply` on purpose. The row width is a hard contract — [R/screen.R](../R/screen.R) re-slices these columns by hardcoded offsets (`11:16`, `17:117`, `118:218`), so a width change silently corrupts the screening arm. `vapply`'s `numeric(217L)` template turns that into a loud error. The width was verified as 217 for never-smoker, quitter, and continuing-smoker profiles.
- `seed0 + i` reproduces the original `seed0 <- seed0 + 1` sequence exactly (call `i` used base + `i`). Every `set.seed()` in the model is currently commented out so this has no effect today, but it preserves the intent.
- Apply the same treatment to the two `rbind` accumulators in [R/screen.R](../R/screen.R) (`out2`, `fuy2`, lines ~132–134). Those start as 1-row matrices rather than `NULL`, so the concatenation must keep the leading zero row to avoid changing the output shape.

## Change 3 (optional, small) — linear scan in `lifetable.R`

`lifetable.R:115-120` scans for the first survival crossing with a `for` loop and `break`. `which.max(rprob > lcSurv)` is equivalent and allocation-free, but it is worth only a fraction of a millisecond once Change 1 lands. Do it only if touching the file anyway; it must be applied to all four copies, and `no-scrn-*/lifetable.R` differs from `scrn-*/lifetable.R` (different signature), so they are not interchangeable.

## Verification

**1. Bit-identical unit check.** Source the old and new `TSCE_formulas_updated.R` into separate environments and assert `identical()` over a grid: both models (`model.HPFS`, `model.NHS`), never-smoker / quitter / continuing-smoker / short-exposure profiles, and age arguments covering `45:100`, a truncated range, single fractional ages (`67.5`, `88.5` — the `dthAge` call at `lifetable.R:160` passes fractional scalars), and `0`. This harness already passes 72/72 combinations with the implementation above.

**2. End-to-end diff.** RNG matters here: `runif` is called but every `set.seed()` is commented out, so two runs of unmodified code already differ. To compare, run serially with a fixed top-level seed:

```r
set.seed(1); LCSmodel_noscrn(k="00", d=1, birth=1950, state="TX",
                             input_prefix=..., results_d=..., sex="M")
```

using the commented-out single-chunk call at [R/no-screen.R:61](../R/no-screen.R#L61) (not `clusterMap` — FORK workers do not have reproducible parallel RNG set up). The `tscehaz` change consumes no random numbers, so the RNG stream is untouched and the before/after CSVs must match exactly. Diff them.

**3. Timing.** Time the same single-chunk call before and after. Expect roughly 196 s → 29 s for a full 10,000-row chunk.

**4. Scale check.** Run one state × one birth year through `swift/improv_run_no_screen.sh` (its cfg is already trimmed to one state and three years) and confirm the parquet output matches a pre-change run and the per-task runtime logged by `python/stage_no_screen.py` drops.

## Risks

- The four `TSCE_formulas_updated.R` copies must stay byte-identical; verify with `md5sum` after editing.
- `vapply`'s hardcoded 217 will error if the `lifetable()` return layout ever changes. That is intentional, but it means Change 2 and any future change to `lifetable()`'s return value are coupled.
- Change 1 alters the screening arm as well as the no-screen arm. The screening stage should get its own before/after diff on one chunk before a full run.
