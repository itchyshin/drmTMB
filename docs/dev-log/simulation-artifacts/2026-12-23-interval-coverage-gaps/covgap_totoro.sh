#!/bin/bash
# Totoro runner for array tasks 160-339 (blocks B and C). Run one task: covgap_totoro.sh <task_id>
# Launch: parallel -j jobs.txt --joblog joblog.tsv 'nice bash covgap_totoro.sh {}' :::: tasks.txt
# Throttle or stop new starts by writing a number (or 0) into jobs.txt.
# Totoro's user .Renviron overrides R_LIBS_USER (it picked up an old drmTMB 0.7.0), so skip it and check the version.
export R_ENVIRON_USER=/dev/null R_LIBS=$HOME/covgap-totoro/lib:$HOME/R/lib OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
Rscript -e 'p <- find.package("drmTMB"); stopifnot(startsWith(p, path.expand("~/covgap-totoro/lib")), packageVersion("drmTMB") == "0.9.0")' || exit 1
t=$1
if [ "$t" -lt 320 ]; then CELL=$((t / 10 + 1)); CHUNK=$((t % 10)); else k=$((t - 320)); CELL=$((k / 5 + 33)); CHUNK=$((k % 5)); fi
cd "$HOME/covgap-totoro" && Rscript covgap_run.R "$CELL" $((CHUNK * 200 + 1)) $((CHUNK * 200 + 200)) raw > "logs/task_$t.log" 2>&1
