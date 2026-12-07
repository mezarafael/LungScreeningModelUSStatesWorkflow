import sys
import subprocess
import yaml
import os
import json
import json
import datetime
import shutil

from stage import find_groups, concat_and_clean


def split_file(input_file, output_d, file_prefix: str, turbine_output: str):

    out_p = os.path.join(output_d, file_prefix)
    cmd = ["split", "-d", "-a2", "-l10000", "--additional-suffix=.txt", input_file, out_p]
    try:

        proc = subprocess.run(cmd, cwd=turbine_output, capture_output=True, text=True)
        proc.check_returncode()

    except subprocess.CalledProcessError as e:
        print(e.stdout)
        print(e.stderr)
    except OSError as e:
        print(f"OSError: {e}", flush=True)


def postprocess(turbine_output: str):
    pass


def launch(param_str: str, r_file: str):
    params = json.loads(param_str)
    year = params["year"]
    state = params["state"]
    output_infix = params["output_infix"]

    turbine_output = os.environ["TURBINE_OUTPUT"]
    out_txt = os.path.join(turbine_output, "tmp", f"{state}_{year}_out.txt")
    err_txt = os.path.join(turbine_output, "tmp", f"{state}_{year}_err.txt")

    model_sh = f"{os.environ['EMEWS_PROJECT_ROOT']}/scripts/run.sh"
    cmd = ["bash", model_sh, param_str, r_file]

    try:
        start_t = datetime.datetime.now()
        proc = subprocess.run(cmd, cwd=turbine_output, capture_output=True, text=True)
        proc.check_returncode()
        end_t = datetime.datetime.now()
        print(f"{state} {year} runtime: {(end_t - start_t).total_seconds()}", flush=True)
        path = os.path.join(turbine_output, "instances", state, str(year), "results")
        groups = find_groups(path)
        output_root = params["output_root"]
        concat_and_clean(groups, os.path.join(output_root, state, output_infix, str(year)))
        start_t = end_t
        end_t = datetime.datetime.now()
        print(f"{state} {year} concat and clean: {(end_t - start_t).total_seconds()}", flush=True)
        input_d = os.path.join(turbine_output, "instances", f"{state}", f"{year}", "input")
        # delete the split input files for this year and state
        shutil.rmtree(input_d)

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

    input_dir = params["inputs_directory"]
    input_file_prefix = params["input_file_prefix"]
    birth_min = params["birth_min"]
    birth_max = params["birth_max"]
    states = params["states"]
    sex = params["sex"]
    output_root = params["output_root"]
    output_infix = params["output_infix"]
    
    sweep_params = []
    for state in states:
        if "STATE" in input_dir:
            state_input_dir = input_dir.replace("STATE", state)
        else:
            state_input_dir = input_dir
        for y in range(birth_min, birth_max + 1):
            input_d = os.path.join(turbine_output, "instances", f"{state}", f"{y}", "input")
            run_input_prefix = os.path.join(input_d, input_file_prefix)
            os.makedirs(input_d, exist_ok=True)
            results_d = os.path.join(turbine_output, "instances", f"{state}", f"{y}", "results")
            os.makedirs(results_d, exist_ok=True)
            input_file = os.path.join(state_input_dir, f"{input_file_prefix}{y}.out")
            split_file(input_file, input_d, input_file_prefix, turbine_output)
            p = {"inputs": input_d, "results": results_d, "year": y,
                "state": state, "sex": sex, "input_file_prefix": run_input_prefix,
                "output_root": output_root, "output_infix": output_infix}
            sweep_params.append(f'{json.dumps(p)}\n')

    with open(params["upf_file"], "w") as fout:
        fout.writelines(sweep_params)
    

if __name__ == "__main__":
    params_f = sys.argv[1]
    run(params_f)
