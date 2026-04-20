# LungScreeningModelUSStates
Version of BCCRI-LungCan for US States

Steps are:

1. Generate Smoking Histories
2. Run the No Screening Model
3. Run the Screening Model
4. Generate the Analysis

All steps assume: `source ~/m5067/envs/swift_env.sh`

## Generating Smoking Histories ##

1. Switch LungScreeningModelUSStates to vectorized-SHG-params-code branch
2. Run `Rscript LungScreeningModelUSStates/Simulation-SHG.R`

Results with be in `./sim-data`. Move those to a more permanent location,
where they can be found by the screening and no screening runs. 

## Running the No Screening Model ##

1.  Switch LungScreeningModelUSStates to noscrn-X-code-emews where X is `M` for males
and `FEM` for females.
2. Edit `data/cfgs/no_screen_50_states.cfg` for male
3. Run `./perlmutter_run_no_screen.sh <exp_id> ../data/cfgs/no_screen_50_states.cfg`

Results will be by year in `instances`. 

## Running the Screening Model


## Perlmutter Notes:

* Histories are here: `/global/cfs/cdirs/m5067/gsharing/LWG/50_states/<STATE>/histories`
* No Screen are here: `/global/cfs/cdirs/m5067/gsharing/LWG/50_states/<STATE>/no_scrn_<SEX>`
* Screen are here: `/global/cfs/cdirs/m5067/gsharing/LWG/50_states/<STATE>/scrn_<SEX>`