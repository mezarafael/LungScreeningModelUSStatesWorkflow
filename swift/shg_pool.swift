import io;
import sys;
import files;
import string;
import unix;
import stats;
import python;
import julia;
import sys;

import EQPy;

string emews_root = getenv("EMEWS_PROJECT_ROOT");
string turbine_output = getenv("TURBINE_OUTPUT");

string upf_file = argv("upf"); 
string r_file = argv("r_file");
string postprocess_module = argv("postprocess_module");

string postprocess_code = """
from %s import postprocess

turbine_output = "%s"
postprocess(turbine_output)
""" % (postprocess_module, turbine_output);

string run_model_template = """
import os
import subprocess
import datetime
import json

param_str = '%s'
r_file = '%s'
params = json.loads(param_str)
state = params["state"]

turbine_output = os.environ["TURBINE_OUTPUT"]
out_txt = os.path.join(turbine_output, "tmp", f"{state}_out.txt")
err_txt = os.path.join(turbine_output, "tmp", f"{state}_err.txt")

model_sh = f"{os.environ['EMEWS_PROJECT_ROOT']}/scripts/run.sh"
cmd = ["bash", model_sh, param_str, r_file]

try:
    start_t = datetime.datetime.now()
    proc = subprocess.run(cmd, cwd=turbine_output, capture_output=True, text=True)
    proc.check_returncode()
    end_t = datetime.datetime.now()
    print(f"{state} runtime: {(end_t - start_t).total_seconds()}", flush=True)

except subprocess.CalledProcessError as e:
    print("ERROR: see out and err files", flush=True)
    with open(out_txt, 'w') as fout:
        fout.write(e.stdout)
    with open(err_txt, 'w') as fout:
        fout.write(e.stderr)
except OSError as e:
    print(f"OSError: {e}", flush=True)
""";

(string result) run_model(string p) {
    // string results_dir = turbine_output + "/results_" + (i - 1);
    string code = run_model_template % (p, r_file);
    result = python_persist(code, "str(1)");
}


app(void o) rm(string fname) {
    "rm" fname;
}

// deletes the specified directory
app (void o) rm_dir(string dirname) {
  "rm" "-rf" dirname;
}

// deletes the specified directory
app (void o) rm_dirs(file dirnames[]) {
  "rm" "-rf" dirnames;
}

// call this to create any required directories
app (void o) make_dir(string dirname) {
  "mkdir" "-p" dirname;
}

// anything that need to be done prior to a model runs
// (e.g. file creation) can be done here
//app (void o) run_prerequisites() {
//
//}


(void v) run()
{
    string param_lines[] = file_lines(input(upf_file));
    string run_results[];

    foreach pl, idx in param_lines {
        run_results[idx] = run_model(pl);
    }
    v = propagate(size(run_results));
}

main {
    run() => {
        python_persist(postprocess_code, "str(1)");
    }
}
