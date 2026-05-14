# LungScreeningModelUSStates

Steps are:

1. Generate Smoking Histories
2. Run the No Screening Model
3. Run the Screening Model
4. Generate the Analysis

All steps assume: `source ~/m5067/envs/swift_env.sh`

CFG_SEX: M or FEM
CFG_STATE: TX

All caps for each one.

## Generating Smoking Histories ##

1. Edit `python/stage_shg.py` to set the input directory and the output directory
2. Run `./perlmutter_run_shg.sh <exp_id> ../data/cfgs/shg_50_states.cfg`

Each row in the upf file should look have this format:

```json
{"input_data_directory": "/global/cfs/cdirs/m5067/LWG/50_states_model_inputs/SHG/US-AK", 
 "output_directory": "/global/cfs/cdirs/m5067/gsharing/LWG/50_states/AK/histories",
 "state": "AK"}
 ```

One row for each state to run. The `input_data_directory` referenced in the upf should contain these directories
and files:

```bash
smoking/cessation.csv
smoking/cpd.csv
smoking/initiation.csv
mortality/ocm-excl-lung-cancer.csv
```

## Running the No Screening Model ##

1. Edit `data/cfgs/no_screen_50_states.cfg` 
2. Run `./perlmutter_run_no_screen.sh <exp_id> ../data/cfgs/no_screen_50_states.cfg`

Results will be by year in `instances`. Move the contents of the instances directory
to a more permanent location where they can be used by the screening model.

## Running the Screening Model

1. Edit `data/cfgs/no_screen_50_states.cfg` for male
2. Run `./perlmutter_run_no_screen.sh <exp_id> ../data/cfgs/no_screen_50_states.cfg`

Results will be by year in `instances`. Move the contents of the instances directory
to a more permanent location where they can be used by the model results code.


## Computing Model Results

1. Edit `data/cfgs/compute_results_50_states.cfg`
2. Run `./perlmutter_run_model_results.sh <exp_id> ../data/cfgs/compute_results_50_states.cfg`

Results will be in `results`.

## Perlmutter Notes:

* SHG input data is here: `/global/cfs/cdirs/m5067/LWG/50_states_model_inputs/SHG/US-<STATE>`
* Histories are here: `/global/cfs/cdirs/m5067/gsharing/LWG/50_states/<STATE>/histories`
* No Screen are here: `/global/cfs/cdirs/m5067/gsharing/LWG/50_states/<STATE>/no_scrn_<SEX>`
* Screen are here: `/global/cfs/cdirs/m5067/gsharing/LWG/50_states/<STATE>/scrn_<SEX>`
