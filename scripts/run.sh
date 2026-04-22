#!/bin/bash

set -eu


source $EMEWS_PROJECT_ROOT/envs/${SITE}_env.sh

export MKL_NUM_THREADS=$NUM_THREADS
export OMP_NUM_THREADS=$NUM_THREADS

PARAMS=$1
R_FILE=$2

cd $TURBINE_OUTPUT

arg_array=( "$R_FILE" 
            "$PARAMS" )

Rscript "${arg_array[@]}"

#$TIMEOUT_CMD $COMMAND
# $? is the exit status of the most recently executed command (i.e the
# line above)
RES=$?
if [ "$RES" -ne 0 ]; then
	if [ "$RES" == 124 ]; then
    echo "---> Timeout error in $COMMAND"
  else
	  echo "---> Error in $COMMAND"
  fi
fi
