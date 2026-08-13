#! /usr/bin/env bash

set -eu

if [ "$#" -ne 2 ]; then
  script_name=$(basename $0)
  echo "Usage: ${script_name} exp_id cfg_file"
  exit 1
fi

export TURBINE_LOG=0 TURBINE_DEBUG=0 ADLB_DEBUG=0
# export TURBINE_STDOUT=out-%%r.txt
export TURBINE_STDOUT=
export ADLB_TRACE=0
export EMEWS_PROJECT_ROOT=$( cd $( dirname $0 )/.. ; /bin/pwd )
# source some utility functions used by EMEWS in this script                                                                                 
source "${EMEWS_PROJECT_ROOT}/etc/emews_utils.sh"

export EXPID=$1
export TURBINE_OUTPUT=$PSCRATCH/lwg/50_states/experiments/$EXPID
check_directory_exists

CFG_FILE=$2
source $CFG_FILE

echo "--------------------------"
echo "WALLTIME:                 $CFG_WALLTIME"
echo "PROCS:                    $CFG_PROCS"
echo "PPN:                      $CFG_PPN"
echo "--------------------------"

export PROCS=$CFG_PROCS
export QUEUE=$CFG_QUEUE
export WALLTIME=$CFG_WALLTIME
export PPN=$CFG_PPN
export TURBINE_JOBNAME="${EXPID}_job"
export PROJECT=$CFG_PROJECT

export SITE=perlmutter
export TURBINE_MPI_THREAD=1
export ADLB_SERVERS=1

EQPY=$EMEWS_PROJECT_ROOT/ext/EQ-Py

# if R cannot be found, then these will need to be
# uncommented and set correctly.
# export R_HOME=/path/to/R
# export LD_LIBRARY_PATH=$LD_LIBRARY_PATH:$R_HOME/lib
# export PYTHONHOME=
PYTHONPATH="$EMEWS_PROJECT_ROOT/python:$PSCRATCH/venv/swift-py3.11/lib64/python3.11/site-packages:$EMEWS_PROJECT_ROOT/ext/EQ-Py"
export PYTHONPATH
echo "PYTHONPATH: $PYTHONPATH"

mkdir -p $TURBINE_OUTPUT/tmp
cat $CFG_FILE  > $TURBINE_OUTPUT/cfg.cfg
UPF_FILE=$TURBINE_OUTPUT/upf.txt

# UPTAKE_FILE=$TURBINE_OUTPUT/uptake.csv
# cp $CFG_UPTAKE_FILE $UPTAKE_FILE

SWEEP_CFG_FILE=$TURBINE_OUTPUT/sweep_cfg.yaml
cat > $SWEEP_CFG_FILE << EOF
input_file_prefix: $CFG_INPUT_FILE_PREFIX
birth_min: $CFG_BIRTH_MIN_YEAR
birth_max: $CFG_BIRTH_MAX_YEAR
states: $CFG_STATES
sex: $CFG_SEX
upf_file: $UPF_FILE
uptake_file: $CFG_UPTAKE_FILE
output_root: $CFG_OUTPUT_ROOT
output_infix: $CFG_OUTPUT_INFIX
EOF

# export PAN_MODEL_CORES=$CFG_PAN_MODEL_CORES
CMD_LINE_ARGS="-upf=$UPF_FILE -r_file=$CFG_R_FILE -postprocess_module=stage_screen"

# set machine to your schedule type (e.g. pbs, slurm, cobalt etc.),
# or empty for an immediate non-queued unscheduled run
MACHINE="slurm"
export PERLMUTTER=1

if [ -n "$MACHINE" ]; then
  MACHINE="-m $MACHINE"
fi

# Add any script variables that you want to log as
# part of the experiment meta data to the USER_VARS array,
# for example, USER_VARS=("VAR_1" "VAR_2")
USER_VARS=()
# log variables and script to to TURBINE_OUTPUT directory
log_script

# Define function used by turbine to launch runs and any related inputs/options
export TURBINE_LAUNCHER=srun
export TURBINE_SBATCH_ARGS="-C cpu"

# export TURBINE_LAUNCH_OPTIONS="--cpu-bind=none"

# export MAIL_ENABLED=1
# export MAIL_ADDRESS="ncollier@anl.gov"

export NUM_THREADS=2 # $(( 128 / PPN ))
echo "NUM THREADS: $NUM_THREADS"

export TURBINE_PRELAUNCH="python3 $EMEWS_PROJECT_ROOT/python/stage_screen.py $SWEEP_CFG_FILE"

# echo's anything following this standard out
# set -x

swift-t -n $PROCS $MACHINE -p \
    -r $EQPY -I $EQPY \
    -e EMEWS_PROJECT_ROOT \
    -e SITE \
    -e TURBINE_OUTPUT \
    -e TURBINE_LOG \
    -e TURBINE_DEBUG \
    -e ADLB_DEBUG \
    -e PYTHONPATH \
    -e ADLB_SERVERS \
    -e TURBINE_MPI_THREAD=1 \
    -e NUM_THREADS \
    -e R_DIR=$CFG_R_DIR \
    $EMEWS_PROJECT_ROOT/swift/pool.swift $CMD_LINE_ARGS

chmod g+rw $TURBINE_OUTPUT/*.tic
