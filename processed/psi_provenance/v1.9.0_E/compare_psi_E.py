"""psi E against its disjoint-seed replicate EB (the keras noise floor) and against psi D (config_default v7.1),
per location: Pearson r and mean |diff| of the daily psi. Run from MOSAIC-pkg on the laptop:
python3 <this> claude/v190_rebuild/psi/E/out/pred_psi_suitability_day.csv claude/v190_rebuild/psi/EB/out/pred_psi_suitability_day.csv <psi D day csv> <out csv>"""
import sys, pandas as pd
E, EB, D, out = sys.argv[1:5]
rd = lambda p: pd.read_csv(p, usecols=["iso_code", "date", "psi"]).assign(date=lambda x: pd.to_datetime(x.date))
E, EB, D = rd(E), rd(EB), rd(D)
def per_loc(a, b, start, end):
    m = a.merge(b, on=["iso_code", "date"]); m = m[(m.date >= start) & (m.date <= end)]
    return m.groupby("iso_code").apply(lambda x: pd.Series({"r": x.psi_x.corr(x.psi_y), "mean_abs_diff": (x.psi_x - x.psi_y).abs().mean()}))
nf = per_loc(E, EB, "2023-01-01", "2027-07-01").add_prefix("E_vs_EB_")
vd = per_loc(E, D, "2023-01-01", "2027-04-29").add_prefix("E_vs_D_")
pre = per_loc(E, D, "2023-01-01", "2026-09-30").add_prefix("E_vs_D_to_2026_09_")
post = per_loc(E, D, "2026-10-01", "2027-04-29").add_prefix("E_vs_D_2026_10_on_")
t = nf.join(vd).join(pre).join(post)
t["moves_beyond_2x_noise"] = t.E_vs_D_mean_abs_diff > 2 * t.E_vs_EB_mean_abs_diff
t.round(4).to_csv(out)
for c in ["E_vs_EB", "E_vs_D", "E_vs_D_to_2026_09", "E_vs_D_2026_10_on"]:
    print(f"{c}: median r {t[c + '_r'].median():.3f}  median mean|diff| {t[c + '_mean_abs_diff'].median():.3f}")
print("beyond 2x noise floor:", ", ".join(t.index[t.moves_beyond_2x_noise]))
