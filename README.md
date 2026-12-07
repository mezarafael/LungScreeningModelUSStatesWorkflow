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

1. Generate the UPF -- see `scratch/scratch.ipynd`
2. Run `./X_run_shg.sh <exp_id> ../data/cfgs/X_shg_50_states.cfg`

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

1. Edit `data/cfgs/X_no_screen_50_states.cfg` 
2. Run `./X_run_no_screen.sh <exp_id> ../data/cfgs/X_no_screen_50_states.cfg`

Results are post processed into CFG_OUTPUT_ROOT by state under CFG_OUTPUT_INFIX by year,
e.g., `data/LWG/50_states_output/CA/no_scrn_FEM/1925`, The state list in the cfg file 
should be in yaml compatible format.

## Running the Screening Model

1. Edit `data/cfgs/no_screen_states.cfg`
2. Run `./X_run_screen.sh <exp_id> ../data/cfgs/screen_50_states.cfg`

Results are post processed into CFG_OUTPUT_ROOT by state under CFG_OUTPUT_INFIX by year,
e.g., `data/LWG/50_states_output/CA/scrn_FEM/1925`, The state list in the cfg file 
should be in yaml compatible format.


## Computing Model Results

1. Edit `data/cfgs/compute_results_50_states.cfg`
2. Run `./perlmutter_run_model_results.sh <exp_id> ../data/cfgs/compute_results_50_states.cfg`

Results are aggregated over all the years via the staging post-process code and written to the directory
specified by `CFG_FINAL_RESULTS_DIR/STATE/results_SEX`. 

## Improv Notes

* SHG input data is here: `/lcrc/project/EMEWS/improv/data/LWG/50_states_input/SHG/US-<STATE>`
* Uptake data is here: `/lcrc/project/EMEWS/improv/data/LWG/50_states_input/uptake`
* Histories are here: `/lcrc/project/EMEWS/improv/data/LWG/50_states_output/<STATE>/histories`
* No Screen are here: `/lcrc/project/EMEWS/improv/data/LWG/50_states_output/<STATE>/no_scrn_<SEX>`
* Screen are here: `/lcrc/project/EMEWS/improv/data/LWG/50_states_output/<STATE>/scrn_<SEX>`

Runtime Info:

No Screen:
    CA 1925 runtime: 238.896564
    CA 1925 concat and clean: 7.541034

Screen:
    KY 1996 runtime: 225.604364
    KY 1996 concat and clean: 43.281881

Model Results:
    KY 1925 no_screen split runtime: 74.851557
    KY 1925 screen split runtime: 139.170377
    KY 1925 runtime: 193.133799
    post_process runtime: 60.700071 (may be a bit longer with more states)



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
