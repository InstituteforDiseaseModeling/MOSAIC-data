# psi E ENSO input (November-version refit, MOSAIC 1.9.0): replace the 2026-11-01 Nino anchors
# that enso-data's NMME compile took from BOM's RELATIVE indices with the compile's next-priority
# source (NMME ENSMEAN, NOAA-baselined), and write an alternative enso_weekly.csv in which only the
# affected ENSO3/ENSO34/ENSO4 weekly rows change. Generalises v0.101.0_C3/build_nino4_C.R (which
# fixed the 2026-09-01 ENSO4 anchor the same way).
#
# Mechanism (enso-data 3ff888b, NMME issue 2026-11-08 compile): monthly anchors on the 1st with
# priority NOAA historical > BOM observed > NMME forecast, linear interpolation by day. NOAA ends at
# 2026-10-01, so every Nino anchor on 2026-11-01 fell to BOM's relative index (tropical-mean anomaly
# removed; one constant bias shift per variable). Counterfactual anchors from nmme_gapfill_anchor_E.py
# (this directory; log nmme_gapfill_anchor_E.log; NOAA snapshot 2026-11-09, NMME 2026-11-08 + 36 past):
#   ENSO4  0.64 -> 2.1934785053  (reproduction of the 8 published forecast anchors: exact)
#   ENSO3  4.26 -> 3.6190245811  (exact on 7; its 2026-12-01 'observed' anchor already equals NMME)
#   ENSO34 2.94 -> 3.6651297399  (reproduction 0.01-0.02 above the 8 published anchors; the mean
#                                  offset 0.0175 is subtracted from the reproduced 3.6826297399)
# IOD is not touched (BOM's IOD is not a relative index; psi C3/D left it as published).
# Usage: Rscript build_enso_E.R   (from anywhere; reads processed/ENSO, writes ./enso_E)
suppressMessages(library(data.table))
ROOT <- "/Users/johngiles/MOSAIC/MOSAIC-data/processed"
SRC  <- file.path(ROOT, "ENSO")
P    <- file.path(ROOT, "psi_provenance", "v1.9.0_E")
OUT  <- file.path(P, "enso_E"); dir.create(OUT, recursive = TRUE, showWarnings = FALSE)

dly    <- fread(file.path(SRC, "enso_daily.csv")); dly[, date := as.IDate(date)]
wk     <- fread(file.path(SRC, "enso_weekly.csv"))
wk_raw <- readLines(file.path(SRC, "enso_weekly.csv"))
cat("canonical enso_weekly.csv md5", unname(tools::md5sum(file.path(SRC, "enso_weekly.csv"))),
    "| enso_daily.csv md5", unname(tools::md5sum(file.path(SRC, "enso_daily.csv"))), "\n")

new_anchor <- c(ENSO3 = 3.6190245811, ENSO34 = 3.6826297399 - 0.0175, ENSO4 = 2.1934785053)
A0 <- as.IDate("2026-10-01"); A1 <- as.IDate("2026-11-01"); A2 <- as.IDate("2026-12-01")
iso_key <- function(d) list(iso_year = as.integer(format(d, "%G")), iso_week = as.integer(format(d, "%V")))
agg <- function(x) x[, c(iso_key(date), list(v = value))][, .(value = round(mean(v), 2)), by = .(iso_year, iso_week)]

wkE <- utils::read.csv(file.path(SRC, "enso_weekly.csv"), stringsAsFactors = FALSE)
changes <- list(); daily_out <- list()
for (v in names(new_anchor)) {
  e <- dly[variable == v, .(date, value)][order(date)]
  # 1. The weekly file is the ISO-week mean of the daily file (published values reproduced).
  w0 <- merge(agg(e), wk[variable == v, .(iso_year = year, iso_week = week, pub = value)], by = c("iso_year", "iso_week"))
  cat(sprintf("%-6s aggregation check: weeks %d, max|reproduced - published| %.4f, n > 1e-9: %d\n",
              v, nrow(w0), max(abs(w0$value - w0$pub)), sum(abs(w0$value - w0$pub) > 1e-9)))
  stopifnot(max(abs(w0$value - w0$pub)) < 0.0100001)
  a <- e[date %in% c(A0, A1, A2)]; stopifnot(nrow(a) == 3L)
  seg <- e$date >= A0 & e$date <= A2
  # 2. The published segment is the linear interpolation through the published anchors.
  rep0 <- round(approx(as.numeric(a$date), a$value, xout = as.numeric(e$date[seg]))$y, 2)
  cat(sprintf("%-6s published anchors %s | interpolation reproduces the published days: max|diff| %.4f\n",
              v, paste(sprintf("%.2f", a$value), collapse = " / "), max(abs(rep0 - e$value[seg]))))
  stopifnot(max(abs(rep0 - e$value[seg])) < 0.0100001)
  # 3. Re-interpolate through the counterfactual 2026-11-01 anchor.
  eE <- copy(e)
  eE[seg, value := round(approx(as.numeric(a$date), c(a$value[1], new_anchor[[v]], a$value[3]),
                                xout = as.numeric(date))$y, 2)]
  stopifnot(all(eE$value[!seg] == e$value[!seg]))
  chg <- merge(agg(e), agg(eE), by = c("iso_year", "iso_week"), suffixes = c("_published", "_E"))[value_published != value_E]
  cat(sprintf("%-6s 2026-11-01 anchor %.2f -> %.4f | daily rows re-interpolated %d | weeks changed %d\n",
              v, a$value[2], new_anchor[[v]], sum(seg), nrow(chg)))
  for (i in seq_len(nrow(chg))) {
    r <- wkE$variable == v & wkE$year == chg$iso_year[i] & wkE$week == chg$iso_week[i]
    stopifnot(sum(r) == 1L)
    wkE$value[r] <- chg$value_E[i]
  }
  changes[[v]] <- chg[, variable := v]
  daily_out[[v]] <- rbind(e[seg][, `:=`(variable = v, variant = "published")],
                          eE[seg][, `:=`(variable = v, variant = "E_nmme_anchor")])
}
chg_all <- rbindlist(changes)
utils::write.csv(wkE, file.path(OUT, "enso_weekly.csv"), row.names = FALSE)
new_raw <- readLines(file.path(OUT, "enso_weekly.csv"))
cat("lines differing from canonical enso_weekly.csv:", sum(new_raw != wk_raw), "of", length(wk_raw),
    "| weeks changed:", nrow(chg_all), "\n")
stopifnot(length(new_raw) == length(wk_raw), sum(new_raw != wk_raw) == nrow(chg_all))
print(chg_all[, .(variable, iso_year, iso_week, value_published, value_E)])
fwrite(chg_all, file.path(P, "enso_weeks_changed.csv"))
fwrite(rbindlist(daily_out), file.path(P, "enso_daily_oct_dec_2026_published_vs_E.csv"))
cat("enso_E/enso_weekly.csv md5", unname(tools::md5sum(file.path(OUT, "enso_weekly.csv"))), "\nDONE\n")
