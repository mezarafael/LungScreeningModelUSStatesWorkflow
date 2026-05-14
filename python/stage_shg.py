import sys
import json
import os

def run(params_upf):
    with open(params_upf) as fin:
        for line in fin.readlines():
            params = json.loads(line.strip())
            os.makedirs(params["output_directory"], exist_ok=True)

def postprocess(turbine_output: str):
    pass


if __name__ == "__main__":
    params_f = sys.argv[1]
    run(params_f)