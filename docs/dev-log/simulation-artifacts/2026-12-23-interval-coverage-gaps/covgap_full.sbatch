#!/bin/bash
#SBATCH --account=def-snakagaw_cpu
#SBATCH --job-name=covgap-full
#SBATCH --time=03:00:00
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --array=0-339%150
#SBATCH --output=/home/snakagaw/covgap-full/logs/full_%a.log
module load StdEnv/2023 r/4.5.0
export R_LIBS_USER=$HOME/R/covgap-lib OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
# tasks 0-319: cells 1-32 x 10 chunks of 200; tasks 320-339: cells 33-36 x 5 chunks of 200
if [ "$SLURM_ARRAY_TASK_ID" -lt 320 ]; then
  CELL=$((SLURM_ARRAY_TASK_ID / 10 + 1)); CHUNK=$((SLURM_ARRAY_TASK_ID % 10))
else
  k=$((SLURM_ARRAY_TASK_ID - 320)); CELL=$((k / 5 + 33)); CHUNK=$((k % 5))
fi
Rscript covgap_run.R "$CELL" $((CHUNK * 200 + 1)) $((CHUNK * 200 + 200)) "$HOME/covgap-full/raw"
