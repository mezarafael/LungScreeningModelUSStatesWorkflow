import os
from typing import Dict, List, Tuple
import glob
import pandas as pd
import multiprocessing

def split_parquet(parquet_path: str):
    df = pd.read_parquet(parquet_path)
    stem, _ = os.path.splitext(os.path.basename(parquet_path))
    out_dir = os.path.dirname(parquet_path)

    for kk, chunk in df.groupby("kk", sort=True):
        kk_suffix = kk if kk > 9 else f"0{kk}" # type: ignore
        out_path = os.path.join(out_dir, f"{stem}_{kk_suffix}.csv")
        chunk.drop(columns="kk").to_csv(out_path, index=False)


def find_groups(path: str) -> Dict[str, List[Tuple[str, int]]]:
    # path = os.path.join(root, state, year)
    groups: Dict[str, List[Tuple[str, int]]] = {}
    for f in glob.glob(f"{path}/*.csv"):
        bname = os.path.basename(f)
        if bname.startswith("mod_init_"):
            continue
        idx = bname.rfind("_")
        kk = int(bname[idx + 1 : bname.rfind(".")])
        prefix = bname[:idx]
        groups.setdefault(prefix, []).append((f, kk))
    return groups


def read_csv(args):
    fname, kk = args
    df = pd.read_csv(fname).copy()
    df["kk"] = kk
    return df


def concat_and_clean(groups: Dict[str, List[Tuple[str, int]]], output_dir: str) -> None:
    os.makedirs(output_dir, exist_ok=True)
    with multiprocessing.Pool(processes=40) as pool:
        for prefix, items in groups.items():
            out_path = os.path.join(output_dir, f"{prefix}.parquet")
            if not os.path.exists(out_path):
                # dfs = []
                # for f, kk in items:
                #     df = pd.read_csv(f).copy()
                #     df["kk"] = kk
                #     dfs.append(df)
                # full = pd.concat(dfs, ignore_index=True)
                dfs = pool.map(read_csv, items)
                full = pd.concat(dfs, ignore_index=True)
                out_path = os.path.join(output_dir, f"{prefix}.parquet")
                full.to_parquet(out_path)

                for f, _ in items:
                    os.remove(f)
