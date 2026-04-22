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

1. Run `Rscript LungScreeningModelUSStates/Simulation-SHG.R`

Results with be in `./sim-data`. Move those to a more permanent location,
where they can be found by the screening and no screening runs. 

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


* Histories are here: `/global/cfs/cdirs/m5067/gsharing/LWG/50_states/<STATE>/histories`
* No Screen are here: `/global/cfs/cdirs/m5067/gsharing/LWG/50_states/<STATE>/no_scrn_<SEX>`
* Screen are here: `/global/cfs/cdirs/m5067/gsharing/LWG/50_states/<STATE>/scrn_<SEX>`

