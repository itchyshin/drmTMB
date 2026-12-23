#!/bin/bash
#SBATCH --account=def-snakagaw_cpu
#SBATCH --job-name=covgap-pilot
#SBATCH --time=01:00:00
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --array=1-36
#SBATCH --output=logs/pilot_%a.log
module load StdEnv/2023 r/4.5.0
export R_LIBS_USER=$HOME/R/covgap-lib OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
# cells 33-36 are the bootstrap block
if [ "$SLURM_ARRAY_TASK_ID" -le 32 ]; then REPS=50; else REPS=10; fi
Rscript covgap_run.R "$SLURM_ARRAY_TASK_ID" 1 "$REPS" raw/pilot
