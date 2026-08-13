# LungScreeningModelUSStates

Steps are:

1. Generate Smoking Histories
2. Run the No Screening Model
3. Run the Screening Model
4. Generate the Analysis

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

Results will be by state and then year in `instances`. Move the contents of the instances directory
to a more permanent location where they can be used by the screening model. The state
list in the cfg file should be in yaml compatible format.

## Running the Screening Model

1. Edit `data/cfgs/no_screen_50_states.cfg` for male
2. Run `./perlmutter_run_no_screen.sh <exp_id> ../data/cfgs/no_screen_50_states.cfg`

Results will be by year in `instances`. Move the contents of the instances directory
to a more permanent location where they can be used by the model results code. The state
list in the cfg file should be in yaml compatible format.

## Computing Model Results

1. Edit `data/cfgs/compute_results_50_states.cfg`
2. Run `./perlmutter_run_model_results.sh <exp_id> ../data/cfgs/compute_results_50_states.cfg`

Results will be in `results`.

## Perlmutter Notes:

* SHG input data is here: `/global/cfs/cdirs/m5067/LWG/50_states_model_inputs/SHG/US-<STATE>`
* Uptake data is here: `/global/cfs/cdirs/m5067/LWG/50_states_model_inputs/uptake`
* Histories are here: `/global/cfs/cdirs/m5067/gsharing/LWG/50_states/<STATE>/histories`
* No Screen are here: `/global/cfs/cdirs/m5067/gsharing/LWG/50_states/<STATE>/no_scrn_<SEX>`
* Screen are here: `/global/cfs/cdirs/m5067/gsharing/LWG/50_states/<STATE>/scrn_<SEX>`

Runtime Info:

SHG:
    runtime: 27 mins
    nodes: 6
    ppn: 10
    threads: 10
    segments: 10

No Screen:
    runtime: 4 hours
    nodes: 258
    PPN: 1 (internally parallelized 100 cores within node)
    4,080 / 256 = 16 rounds
    20 rounds * 10.5 = 168 minutes

Screen:
    Each year is about 24 minutes
    4,080 / 256 = 16 rounds
    16 rounds * 24 minutes = 384 mins = 6.4 hours

Model Results:
    18 mins for all years one state
    28 procs total
    3 rounds
    6 minutes per year

    20 rounds / 52 nodes / 4 ppn
    20 * 6 mins 
