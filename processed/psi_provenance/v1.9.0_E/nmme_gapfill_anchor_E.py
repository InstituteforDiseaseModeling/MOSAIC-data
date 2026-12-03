"""Counterfactual NMME anchors for the enso-data 2026-11-08 NMME compile (read-only; psi E).

Generalises MOSAIC-data/processed/psi_provenance/v0.101.0_C3/nmme_gapfill_anchor.py (which fixed
the 2026-09-01 ENSO4 anchor) to any variable/anchor: where the compile fell back to BOM's
*relative* index ('observed'), print the anchor the same compile would produce from its
next-priority source (NMME ENSMEAN, current issue + 36 past issues, NOAA-baselined with
enso-data's own apply_baseline_correction_to_dataframe). Validates the reproduction on every
published 'forecast' anchor first. Run from the enso-data root with PYTHONDONTWRITEBYTECODE=1.
Usage: python3 nmme_gapfill_anchor_E.py <noaa_snapshot_dir_date> <nmme_issue_date>
"""
import sys
from pathlib import Path
import pandas as pd

sys.path.insert(0, "src")
from enso.utils.adjust_enso_baseline import apply_baseline_correction_to_dataframe  # noqa: E402

noaa_snap, issue = sys.argv[1], sys.argv[2]
NOAA = Path(f"downloads/noaa/{noaa_snap[:4]}/{noaa_snap}/processed/noaa_enso_historical.csv")
CUR = Path(f"downloads/nmme/{issue[:4]}/{issue}/processed/nmme_indices.csv")
DAILY = Path(f"downloads/nmme/{issue[:4]}/{issue}/compiled/compiled_ENSO_NMME_daily.csv")
N_PAST = 36

daily = pd.read_csv(DAILY, parse_dates=["date"])
anch = daily[daily["date"].dt.day == 1]
noaa_all = pd.read_csv(NOAA)
noaa_all["value"] = pd.to_numeric(noaa_all["value"], errors="coerce")
past = sorted(Path("downloads/nmme").glob("*/*/processed/nmme_indices.csv"))
past = [f for f in past if f != CUR and f.parent.parent.name < issue][-N_PAST:]
fc_all = pd.concat([pd.read_csv(f) for f in [CUR] + past], ignore_index=True)
print(f"NOAA {NOAA}  | NMME issue {issue} + {len(past)} past ({past[0].parent.parent.name} .. {past[-1].parent.parent.name})")

all_ok = True
for var in ["ENSO3", "ENSO34", "ENSO4", "IOD"]:
    noaa = noaa_all.dropna(subset=["value"]).query("variable == @var").assign(data_source="historical")
    fc = fc_all.query("variable == @var").assign(data_source="forecast")
    if noaa.empty or fc.empty:
        print(f"{var}: no NOAA or NMME rows, skipped"); continue
    df = pd.concat([d[["year", "month", "variable", "value", "data_source"]] for d in (noaa, fc)], ignore_index=True)
    df["date"] = pd.to_datetime(df[["year", "month"]].assign(day=1))
    df = df[df["year"] >= 1970]
    out = apply_baseline_correction_to_dataframe(df, historical_source="historical", forecast_sources=["forecast"])
    fadj = out[out["data_source"] == "forecast"].groupby("date")["value_adj"].first()
    a = anch[anch["variable"] == var].set_index("date")
    pub_fc = a[a["data_source"] == "forecast"]
    ok = all(abs(round(float(fadj.loc[d]), 2) - r["value_adj"]) < 1e-9 for d, r in pub_fc.iterrows())
    all_ok &= ok
    hist = a[a["data_source"] == "historical"]
    last_noaa = hist.index.max()
    print(f"\n{var}: forecast anchors reproduced {'ALL_MATCH' if ok else 'MISMATCH'} ({len(pub_fc)}); last NOAA anchor {last_noaa:%Y-%m-%d} = {hist.loc[last_noaa, 'value_adj']:+.2f}")
    for d, r in a[a["data_source"] == "observed"].iterrows():
        if d <= last_noaa: continue
        cf = float(fadj.loc[d]) if d in fadj.index else float("nan")
        print(f"  {d:%Y-%m-%d} observed(BOM) {r['value_adj']:+.2f}  ->  NMME counterfactual {cf:+.10f}  (diff {cf - r['value_adj']:+.2f})")
print("\nALL_FORECAST_ANCHORS_MATCH", all_ok)
