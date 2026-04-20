import sys
import subprocess
import yaml
import os
import json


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
    

def run(params_f):
    turbine_output = os.environ["TURBINE_OUTPUT"]

    with open(params_f) as fin:
        params = yaml.safe_load(fin)

    input_dir = params["inputs_directory"]
    input_file_prefix = params["input_file_prefix"]
    birth_min = params["birth_min"]
    birth_max = params["birth_max"]
    state = params["state"]
    sex = params["sex"]
    
    sweep_params = []

    for y in range(birth_min, birth_max + 1):
        input_d = os.path.join(turbine_output, "instances", f"{y}", "input")
        run_input_prefix = os.path.join(input_d, input_file_prefix)
        os.makedirs(input_d, exist_ok=True)
        results_d = os.path.join(turbine_output, "instances", f"{y}", "results")
        os.makedirs(results_d, exist_ok=True)
        input_file = os.path.join(input_dir, f"{input_file_prefix}{y}.out")
        split_file(input_file, input_d, input_file_prefix, turbine_output)
        p = {"inputs": input_d, "results": results_d, "year": y,
             "state": state, "sex": sex, "input_file_prefix": run_input_prefix}
        sweep_params.append(f'{json.dumps(p)}\n')

    with open(params["upf_file"], "w") as fout:
        fout.writelines(sweep_params)
    

if __name__ == "__main__":
    params_f = sys.argv[1]
    run(params_f)
