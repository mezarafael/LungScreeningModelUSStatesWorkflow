import sys
import yaml
import os
import json
import glob
import yaml
import numpy as np
import pandas as pd


def run(params_f):
    # (kwargs$state, kwargs$birth, kwargs$sex, kwargs$no_screen_input_path, kwargs$screen_input_path,
    # kwargs$output_path
    
    turbine_output = os.environ["TURBINE_OUTPUT"]

    with open(params_f) as fin:
        params = yaml.safe_load(fin)

    no_screen_input_path = params["no_screen_input_path"]
    screen_input_path = params["screen_input_path"]
    birth_min = params["birth_min"]
    birth_max = params["birth_max"]
    state = params["state"]  # tx
    sex = params["sex"]  # FEM
    
    sweep_params = []

    for y in range(birth_min, birth_max + 1):
        results_d = os.path.join(turbine_output, "results")
        os.makedirs(results_d, exist_ok=True)
        p = {"output_path": results_d, "year": y,
             "state": state, "sex": sex, "no_screen_input_path": no_screen_input_path,
             "screen_input_path": screen_input_path}
        sweep_params.append(f'{json.dumps(p)}\n')

    with open(params["upf_file"], "w") as fout:
        fout.writelines(sweep_params)


def postprocess(turbine_output: str):
    params_f = f"{turbine_output}/sweep_cfg.yaml"

    with open(params_f) as fin:
        params = yaml.safe_load(fin)

        results = f"{turbine_output}/results"
        year = params["birth_min"]

        sum_file_patterns = set()
        concat_file_patterns = set()
        
        fs = glob.glob(f"{results}/*{year}*.csv")

        for f in fs:
            fname = os.path.basename(f)
            fname = fname.replace(f"{year}", "yyyy")
            if "-simage" in fname:
                concat_file_patterns.add(fname)
            else:
                sum_file_patterns.add(fname)

        for pattern in sum_file_patterns:
            ms = []
            for year in range(params["birth_min"], params["birth_max"] + 1):
                fname = pattern.replace("yyyy", f"{year}")
                fpath = f"{results}/{fname}"

                m = np.loadtxt(fpath, delimiter=",", skiprows=1)
                os.unlink(fpath)
                ms.append(m)
            
            full_m = sum(ms)
            np.savetxt(f"{results}/{pattern.replace('-yyyy', '')}", full_m, delimiter=",")

        for pattern in concat_file_patterns:
            dfs = []
            for year in range(params["birth_min"], params["birth_max"] + 1):
                fname = pattern.replace("yyyy", f"{year}")
                fpath = f"{results}/{fname}"
                df = pd.read_csv(fpath)
                os.unlink(fpath)
                dfs.append(df)
            
            full_df = pd.concat(dfs)
            full_df.to_csv(f"{results}/{pattern.replace('-yyyy', '')}", index=False, header=False)

if __name__ == "__main__":
    params_f = sys.argv[1]
    run(params_f)
