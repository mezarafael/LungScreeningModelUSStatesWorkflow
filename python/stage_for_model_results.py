import sys
import yaml
import os
import json
import glob
import numpy as np
import pandas as pd
import subprocess
import datetime
import multiprocessing as mp
from typing import List, Tuple

from stage import split_parquet


def update_state_year(text: str, state: str, year: int):
    tx = text.replace("STATE", state) if "STATE" in text else text
    tx = tx.replace("YEAR", str(year)) if "YEAR" in tx else tx
    return tx


def split_input(path: str, pattern: str = "*.parquet"):
    fs = glob.glob(f"{path}/{pattern}")
    for f in fs:
        split_parquet(f)


def delete_expanded_input(path: str):
    fs = glob.glob(f"{path}/*.csv")
    for f in fs:
        os.remove(f)


def launch(param_str: str, r_file: str):
    params = json.loads(param_str)
    year = params["year"]
    state = params["state"]
    no_screen_input_path = params["no_screen_input_path"]
    screen_input_path = params["screen_input_path"]

    turbine_output = os.environ["TURBINE_OUTPUT"]
    out_txt = os.path.join(turbine_output, "tmp", f"{state}_{year}_out.txt")
    err_txt = os.path.join(turbine_output, "tmp", f"{state}_{year}_err.txt")

    model_sh = f"{os.environ['EMEWS_PROJECT_ROOT']}/scripts/run.sh"
    cmd = ["bash", model_sh, param_str, r_file]

    try:
        start_t = datetime.datetime.now()
        split_input(no_screen_input_path)
        end_t = datetime.datetime.now()
        print(f"{state} {year} no_screen split runtime: {(end_t - start_t).total_seconds()}", flush=True)
        start_t = end_t
        # The screening directory holds 16 parquets per (state, year) -- 8 "-out_"
        # and 8 "-fuy_". gentab() reads only the "-out_" ones.
        split_input(screen_input_path, "*-out_*.parquet")
        end_t = datetime.datetime.now()
        print(f"{state} {year} screen split runtime: {(end_t - start_t).total_seconds()}", flush=True)

        start_t = end_t
        proc = subprocess.run(cmd, cwd=turbine_output, capture_output=True, text=True)
        proc.check_returncode()
        end_t = datetime.datetime.now()
        print(f"{state} {year} runtime: {(end_t - start_t).total_seconds()}", flush=True)

        delete_expanded_input(no_screen_input_path)
        delete_expanded_input(screen_input_path)

    except subprocess.CalledProcessError as e:
        print("ERROR: see out and err files", flush=True)
        with open(out_txt, 'w') as fout:
            fout.write(e.stdout)
        with open(err_txt, 'w') as fout:
            fout.write(e.stderr)
    except OSError as e:
        print(f"OSError: {e}", flush=True)


def run(params_f):
    turbine_output = os.environ["TURBINE_OUTPUT"]

    with open(params_f) as fin:
        params = yaml.safe_load(fin)

    no_screen_input_path = params["no_screen_input_path"]
    screen_input_path = params["screen_input_path"]
    birth_min = params["birth_min"]
    birth_max = params["birth_max"]
    states = params["states"]
    sex = params["sex"]

    sweep_params = []

    for state in states:
        for y in range(birth_min, birth_max + 1):
            state_no_screen_input_path = update_state_year(no_screen_input_path, state, y)
            state_screen_input_path = update_state_year(screen_input_path, state, y)
            results_d = os.path.join(turbine_output, "results", state)
            os.makedirs(results_d, exist_ok=True)
            p = {"output_path": results_d, "year": y,
                 "state": state, "sex": sex, "no_screen_input_path": state_no_screen_input_path,
                 "screen_input_path": state_screen_input_path}
            sweep_params.append(f'{json.dumps(p)}\n')

    if not os.path.exists(params["upf_file"]):
        with open(params["upf_file"], "w") as fout:
            fout.writelines(sweep_params)


def process_state(args: Tuple[str, List[int], set[str], set[str], str, str, str]) -> Tuple[str, str]:
    state, years, sum_file_patterns, concat_file_patterns, input_dir, output_dir, sex = args
    full_results_dir = f"{output_dir}/{state}/results_{sex}"
    os.makedirs(full_results_dir, exist_ok=True)

    try:
        for pattern in sum_file_patterns:
            ms = []
            for year in years:
                fname = pattern.replace("yyyy", f"{year}")
                fpath = f"{input_dir}/{state}/{fname}"

                m = np.loadtxt(fpath, delimiter=",", skiprows=1)
                os.unlink(fpath)
                ms.append(m)

            full_m = sum(ms)
            np.savetxt(f"{full_results_dir}/{pattern.replace('-yyyy', '')}", full_m, delimiter=",")

        for pattern in concat_file_patterns:
            dfs = []
            for year in years:
                fname = pattern.replace("yyyy", f"{year}")
                fpath = f"{input_dir}/{state}/{fname}"
                df = pd.read_csv(fpath)
                os.unlink(fpath)
                dfs.append(df)
            
            full_df = pd.concat(dfs)
            full_df.to_csv(f"{full_results_dir}/{pattern.replace('-yyyy', '')}", index=False, header=False)
        return (state, "ok")
    except Exception as e:
        return (state, f"error: {e!r}")


def postprocess(turbine_output: str):
    start_t = datetime.datetime.now()
    params_f = f"{turbine_output}/sweep_cfg.yaml"

    with open(params_f) as fin:
        params = yaml.safe_load(fin)

    states = params["states"]
    results = f"{turbine_output}/results"
    year = params["birth_min"]
    output_dir = params["final_results_dir"]
    sex = params["sex"]

    sum_file_patterns = set()
    concat_file_patterns = set()
    
    fs = glob.glob(f"{results}/{states[0]}/*{year}*.csv")

    for f in fs:
        fname = os.path.basename(f)
        fname = fname.replace(f"{year}", "yyyy")
        if "-simage" in fname:
            concat_file_patterns.add(fname)
        else:
            sum_file_patterns.add(fname)

    # print("concat len:", len(concat_file_patterns))
    # print("sum len:", len(sum_file_patterns))

    years = list(range(params["birth_min"], params["birth_max"] + 1))
    tasks = [(state, years, sum_file_patterns, concat_file_patterns, results, output_dir, sex) for state in states]
    nproc = len(tasks)
    with mp.Pool(nproc) as pool:
        for state, status in pool.imap_unordered(process_state, tasks):
            print(f"{state}: {status}", flush=True)

    end_t = datetime.datetime.now()
    print(f"post_process runtime: {(end_t - start_t).total_seconds()}", flush=True)


if __name__ == "__main__":
    params_f = sys.argv[1]
    run(params_f)
