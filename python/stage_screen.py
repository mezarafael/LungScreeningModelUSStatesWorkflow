import sys
import yaml
import os
import json


def run(params_f):
    turbine_output = os.environ["TURBINE_OUTPUT"]

    with open(params_f) as fin:
        params = yaml.safe_load(fin)

    input_file_prefix = params["input_file_prefix"]
    uptake_file = params["uptake_file"]
    birth_min = params["birth_min"]
    birth_max = params["birth_max"]
    state = params["state"]
    sex = params["sex"]
    
    sweep_params = []

    for y in range(birth_min, birth_max + 1):
        results_d = os.path.join(turbine_output, "instances", f"{y}", "results")
        os.makedirs(results_d, exist_ok=True)
        p = {"results": results_d, "year": y,
             "state": state, "sex": sex, "input_file_prefix": input_file_prefix,
             "uptake_file": uptake_file}
        sweep_params.append(f'{json.dumps(p)}\n')

    with open(params["upf_file"], "w") as fout:
        fout.writelines(sweep_params)


def postprocess(turbine_output: str):
    pass


if __name__ == "__main__":
    params_f = sys.argv[1]
    run(params_f)
