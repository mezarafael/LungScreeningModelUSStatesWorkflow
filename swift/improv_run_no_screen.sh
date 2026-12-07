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
export TURBINE_OUTPUT=$EMEWS_PROJECT_ROOT/experiments/$EXPID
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

export SITE=improv
export MPI_THREAD_SINGLE=1
export ADLB_SERVERS=1

EQPY=$EMEWS_PROJECT_ROOT/ext/EQ-Py

export NUM_THREADS=1 # $(( 128 / PPN ))
echo "NUM THREADS: $NUM_THREADS"

# if R cannot be found, then these will need to be
# uncommented and set correctly.
# export R_HOME=/path/to/R
# export LD_LIBRARY_PATH=$LD_LIBRARY_PATH:$R_HOME/lib
# export PYTHONHOME=
PYTHONPATH="$EMEWS_PROJECT_ROOT/python"
export PYTHONPATH
echo "PYTHONPATH: $PYTHONPATH"

mkdir -p $TURBINE_OUTPUT/tmp
cp $CFG_FILE $TURBINE_OUTPUT/cfg.cfg
UPF_FILE=$TURBINE_OUTPUT/upf.txt


SWEEP_CFG_FILE=$TURBINE_OUTPUT/sweep_cfg.yaml
cat > $SWEEP_CFG_FILE << EOF
inputs_directory: $CFG_INPUTS_DIR
input_file_prefix: $CFG_INPUT_FILE_PREFIX
birth_min: $CFG_BIRTH_MIN_YEAR
birth_max: $CFG_BIRTH_MAX_YEAR
sex: $CFG_SEX
upf_file: $UPF_FILE
states: $CFG_STATES
output_root: $CFG_OUTPUT_ROOT
output_infix: $CFG_OUTPUT_INFIX
EOF

# export PAN_MODEL_CORES=$CFG_PAN_MODEL_CORES
CMD_LINE_ARGS="-upf=$UPF_FILE -r_file=$CFG_R_FILE -postprocess_module=stage_no_screen"

# set machine to your schedule type (e.g. pbs, slurm, cobalt etc.),
# or empty for an immediate non-queued unscheduled run
MACHINE="pbs"
export TURBINE_IMPROV=1

if [ -n "$MACHINE" ]; then
  MACHINE="-m $MACHINE"
fi

export TURBINE_PRELAUNCH="python3 $EMEWS_PROJECT_ROOT/python/stage_no_screen.py $SWEEP_CFG_FILE"

# Add any script variables that you want to log as
# part of the experiment meta data to the USER_VARS array,
# for example, USER_VARS=("VAR_1" "VAR_2")
USER_VARS=()
# log variables and script to to TURBINE_OUTPUT directory
log_script


RLIB="/lcrc/project/EMEWS/improv/sfw/gcc-13.2.0/R-4.5.1/lib64/R/lib"
READLINE_LIB="/lcrc/project/EMEWS/improv/sfw/gcc-13.2.0/readline-8.2/lib"
GETTEXT_LIB="/gpfs/fs1/soft/improv/software/spack-built/linux-rhel8-zen3/gcc-13.2.0/gettext-0.22.3-ycr7uf7/lib"
MKL1="/gpfs/fs1/soft/improv/software/spack-built/linux-rhel8-zen3/gcc-13.2.0/intel-mkl-2020.4.304-zhhmifa/compilers_and_libraries_2020.4.304/linux/mkl/lib/intel64_lin"
MKL2="/gpfs/fs1/soft/improv/software/spack-built/linux-rhel8-zen3/gcc-13.2.0/intel-mkl-2020.4.304-zhhmifa/compilers_and_libraries_2020.4.304/linux/compiler/lib/intel64_lin"
MKL3="/gpfs/fs1/soft/improv/software/spack-built/linux-rhel8-zen3/gcc-13.2.0/intel-mkl-2020.4.304-zhhmifa/compilers_and_libraries_2020.4.304/linux/tbb/lib/intel64_lin/gcc4.1"
# OPENMPI="/gpfs/fs1/soft/improv/software/spack-built/linux-rhel8-zen3/gcc-13.2.0/openmpi-4.1.6-knzkvb2/lib"
OPENMPI="/gpfs/fs1/soft/improv/software/spack-built/linux-rhel8-zen3/gcc-13.2.0/openmpi-5.0.2-7bjpmj4/lib"
LLP=$RLIB:$OPENMPI:$READLINE_LIB:$GETTEXT_LIB:$MKL1:$MKL2:$MKL3

# See https://www.mail-archive.com/devel@lists.open-mpi.org/msg21434.html
export LD_PRELOAD="${OPENMPI}/libmpi.so"

# export TURBINE_LAUNCH_OPTIONS="--"

export TURBINE_LAUNCH_OPTIONS="--bind-to none"
export TURBINE_DIRECTIVE="#PBS -l place=free"


# echo's anything following this standard out
# set -x

swift-t -n $PROCS $MACHINE -p \
    -e EMEWS_PROJECT_ROOT \
    -e SITE \
    -e TURBINE_OUTPUT \
    -e TURBINE_LOG \
    -e TURBINE_DEBUG \
    -e ADLB_DEBUG \
    -e PYTHONPATH \
    -e ADLB_SERVERS \
    -e NUM_THREADS \
    -e R_DIR=$CFG_R_DIR \
    -e TURBINE_PRELAUNCH \
    $EMEWS_PROJECT_ROOT/swift/pool.swift $CMD_LINE_ARGS

chmod g+rw $TURBINE_OUTPUT/*.tic
