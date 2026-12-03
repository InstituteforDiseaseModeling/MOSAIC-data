# Provenance: psi E (MOSAIC 1.9.0, config_default v8.0, the November-version data refresh)

psi E is psi C3/D's model, settings and compile call, refitted on the November 2026 data refresh
(all observations up to 2026-11-30). Built on 2026-12-03.

## Inputs

- **Data refresh.** `update_mosaic_data(skip = c("1A", "1C"), refresh_repos = FALSE)` (MOSAIC 1.8.0
  installed) after the source repos were brought to: ees-cholera-mapping `203e1d3` (WHO weekly to
  2026-W42, GTFCC log to 2026-11-03), ai-cholera-data-mining `f6133476` (2026-11-30),
  enso-data `3ff888b` (NMME issue 2026-11-08; BOM outlook issued 2026-11-30),
  open-meteo-pipeline `77a362b4` (ERA5 to 2026-11-25), jhu_cholera_data `2ad62b8`, and the EM-DAT
  export of 2026-11-30 (`raw/EMDAT/PROVENANCE.md`). 1A (shapefiles, similarity) and 1C (DEM,
  elevation) were not re-run, so geography is October's. All 49 steps ran without error (16.4 min).
  The combined surveillance ends at the week of 2026-11-22.
- **ENSO input (`enso_E/`).** The canonical `processed/ENSO/enso_weekly.csv` (md5
  `c13f3e6da2fb2eab021e4b86bfa9fc48`) with 29 weekly rows replaced (`enso_weeks_changed.csv`):
  enso-data's compile anchors each month on its first day with priority NOAA > BOM observed > NMME.
  NOAA ends at 2026-10-01, so every Nino anchor on 2026-11-01 fell to BOM's *relative* indices,
  which gave ENSO4 a spurious dip (1.62 / 0.64 / 2.12 on Oct/Nov/Dec 1) and ENSO3 a spike
  (3.38 / 4.26 / 3.87). The same artefact on 2026-09-01 was fixed for psi C3 (`../v0.101.0_C3/`).
  `nmme_gapfill_anchor_E.py` (log `nmme_gapfill_anchor_E.log`) re-derives each 2026-11-01 anchor
  from the compile's next-priority source, the NMME ensemble mean baselined to NOAA (current issue
  + 36 past issues, enso-data's own `apply_baseline_correction_to_dataframe`, NOAA snapshot
  2026-11-09), after reproducing the published forecast anchors:
  - ENSO4 0.64 -> 2.1935 (published forecast anchors reproduced exactly, 8 of 8);
  - ENSO3 4.26 -> 3.6190 (exactly, 7 of 7; its 2026-12-01 anchor already equals NMME);
  - ENSO34 2.94 -> 3.6651 (the reproduction runs 0.01-0.02 above the 8 published anchors, so their
    mean offset 0.0175 is subtracted from the reproduced 3.6826);
  - IOD is not touched (BOM's IOD is not a relative index; C3 and D left it as published).
  `build_enso_E.R` (log `build_enso_E.log`) checks that the weekly file is the ISO-week mean of the
  daily file and that the published 2026-10-01..2026-12-01 days are the linear interpolation of the
  published anchors, re-interpolates those days through the new anchors, and replaces only the
  weeks that change. `enso_E/enso_weekly.csv` md5 `a1066cc5daf8b3cdbbbad4bd78ddb547`.

## Suitability panel E (not copied, 229 MB)

`compile_panel_E.R` (log `compile_panel_E.log`, 2.8 min on the laptop): C3/D's call,
`compile_suitability_data(PATHS, cutoff = NULL, use_epidemic_peaks = TRUE, date_start = "2000-01-01",
date_stop = NULL, forecast_mode = TRUE, forecast_horizon = 9, include_lags = TRUE)`, with
`DATA_ENSO` pointed at `enso_E/`. Panel md5 `481acfd1827cff84722f99ff14f6babe`, 57,200 rows x 300
columns, 40 locations (no non-model country: the Nepal rows in the processed AI file do not reach
it), 2000-01-06 to 2027-07-01, last observed cases week 2026-11-19. Against the canonical compile
of `update_mosaic_data()` step 4A (same inputs, published ENSO), only the 68 ENSO-derived columns
differ: the Nino series, their lags and anomalies, `enso_precip_interaction`, and the flood,
cyclone and drought probability features, whose GAMs take ENSO as a covariate.

## Psi fit (dugong)

- **Command:** `R_LIBS=$HOME/R/library-k4 MOSAIC_PSI_CORE_BUDGET=85 ~/bin/r-mosaic-Rscript
  ~/psi_v190/run_psi.R E <panel> 11` (log `run_psi_E.log`, 27.4 min). The replicate EB used seed
  base 121 (log `run_psi_EB.log`, 24.3 min); the two ran concurrently.
- **Library.** dugong's `~/R/library-k4` holds MOSAIC 1.8.0 without a recorded commit; the 63
  suitability functions in it (`est_suitability()` and everything it reaches by name) deparse to
  the same digest as MOSAIC-pkg `data/november-2026` (`824ab30238ab47e3257219fdbfce0169`), and
  `git diff 85233767b 73349846c` touches none of their files.
- **Settings** are C3's and D's: fit 2015-01-01 to 2026-11-19 (auto: last week with cases and
  complete ENSO); predictions 2018-01-01 to 2027-07-01 (auto: last complete-ENSO day); feature set
  v7.3; target D; `bias_correct = TRUE`; lstm_v2 hierarchical FiLM; region map snf_k5; 12-step
  rolling CV; 10 seeds (all succeeded; validation loss 0.509-0.518, D 0.518-0.539); cross-seed
  median on the logit scale.

## Outputs

Baked into MOSAIC-pkg `model/input/` on branch `data/november-2026`:

| file | md5 |
|---|---|
| `pred_psi_suitability_day.csv` (the source of `psi_jt`) | `6b776f2c6e18bc1b5bcc0510def5f300` |
| `pred_psi_suitability_week.csv` | `2cc936309282a3a7f23c68dcb2c9c0eb` |
| `psi_suitability_config.json` (slim: only `rw_diagnostics$*$fold_predictions` removed) | `4295651d43ee941565a04e8bba14fb01` |
| `psi_suitability_config.json`, full manifest (not committed) | `3aef7a1ca6e78e93dd6ab874f441e757` |
| `data_psi_suitability.csv` (gitignored, local only) | `a3a5c0554d55f81e3c67a8922a0a4d11` |

The replicate EB's day file is md5 `43e61eebe7faef69e7fcabe3b218c959`; it sets the keras noise
floor and is not shipped. The `psi_jt` fingerprint of config_default v8.0 is
`cc8a579aac7d3afd332423f656c16e1c` (`psi_fingerprint.R`: md5 of the values as little-endian
doubles; v7.1 was `e0498acdc601b3c987fb5bc00815d224`).

## E against D (`compare_psi_E.py`, `compare_E_vs_D.csv`, log `compare_psi_E.log`)

| comparison | median per-location r | median mean \|diff\| |
|---|---|---|
| E vs replicate EB, 2023-01-01 to 2027-07-01 (noise floor) | 0.945 | 0.026 |
| E vs D, 2023-01-01 to 2027-04-29 | 0.901 | 0.026 |
| E vs D, 2023-01-01 to 2026-09-30 | 0.959 | 0.023 |
| E vs D, 2026-10-01 to 2027-04-29 | 0.626 | 0.032 |

The history agrees with D as closely as two seed sets agree with each other. The change is in the
forecast months, which E predicts from a later NMME issue, the corrected Nino anchors and two more
months of surveillance. Only BFA, GMB, GNB and SEN move by more than twice their own noise floor,
all four with psi near zero (mean |diff| below 0.001). For comparison, D moved 28 of 40 locations
beyond that bound against C3.
