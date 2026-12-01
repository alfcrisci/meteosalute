#!/usr/bin/env python3
# ==========================================================================================
# icon_moloch.py - CATENA PARALLELA ICON-EU sulla griglia MOLOCH (0.02 gradi), 5 giorni orari.
#
# Per un run ICON-EU (00 o 12 UTC):
#   1. scarica dal server open data del DWD i campi al suolo necessari (passi +1..+78 orari,
#      +81..+120 triorari), aspettando se il run non e' ancora completo;
#   2. li riporta con cdo (remapbil) sulla griglia MOLOCH 651x551 (6-19 E, 36.5-47.5 N);
#   3. ricostruisce la serie oraria +1..+120 h: oltre +78 h le ore mancanti sono interpolate
#      linearmente nel tempo, la radiazione triorario e' distribuita sulle tre ore con il
#      coseno dell'angolo zenitale (segue il ciclo del sole);
#   4. calcola con salutepy gli stessi 42 indici dei NetCDF MOLOCH (tempo valido reale,
#      WBGT con hour=TRUE, globo 0.15 m) e scrive 120 file icon<HH>_AAAAMMGGHH.nc con l'ora
#      italiana nel nome (offset CET/CEST del primo file fisso per tutto il run);
#   5. per i giorni locali completi (24 ore): file giornalieri, massime, minime, escursione,
#      maschere Tmax >= 34 C e Tmin <= 0 C (cdo);
#   6. mappe orarie e giornaliere con graph_fast.r (stesse mappe di MOLOCH, con "ICON-EU"
#      nell'annotazione) in <graphdir>/<AAAAMMGGHH del run>/;
#   7. matrici CSV orarie (WBGT, UTCI, rischio, windchill) e delle massime giornaliere.
#
# Output: <outdir>/<AAAAMMGGHH del run>/icon<HH>_AAAAMMGGHH.nc, day_/max_/min_/excursion_/
#         tgt34_/tdayice_AAAA-MM-GG.nc, matrici/*.csv  +  okicon.file a fine lavoro
#         <graphdir>/<AAAAMMGGHH del run>/*.png
# Non tocca la catena MOLOCH (cartelle e nomi diversi).
#
# Uso:
#   python icon_moloch.py --run 12                          # run 12 UTC di oggi
#   python icon_moloch.py --run 00 --date 20261201 -w 11
#   python icon_moloch.py --run 12 --source-dir /tmp/grib   # file .grib2 gia' scaricati (prove)
# Richiede: salutepy (venv), cdo nel PATH, accesso HTTPS a opendata.dwd.de
# ==========================================================================================

import argparse
import bz2
import os
import shutil
import subprocess
import sys
import time
import traceback
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from pathlib import Path

import numpy as np
import xarray as xr

BASE = "https://opendata.dwd.de/weather/nwp/icon-eu/grib"
# parametri ICON-EU (nome DWD) -> nome nel Dataset passato a salutepy (riconosciuto da standardize/_extra)
PARAMS = {"T_2M": "T_2M", "TD_2M": "TD_2M", "U_10M": "U_10M", "V_10M": "V_10M",
          "VMAX_10M": "fg10", "PMSL": "prmsl", "CLCT": "clct", "ASWDIR_S": None, "ASWDIFD_S": None}
UNITS = {"T_2M": "K", "TD_2M": "K", "U_10M": "m s-1", "V_10M": "m s-1", "fg10": "m s-1",
         "prmsl": "Pa", "clct": "%", "rsds": "W m-2"}
STEPS = list(range(1, 79)) + list(range(81, 121, 3))   # passi pubblicati da ICON-EU (senza lo 0)
HOURS = np.arange(1, 121)                              # ore prodotte: +1 .. +120
GRIDDES = """gridtype = lonlat
xsize    = 651
ysize    = 551
xfirst   = 6.0
xinc     = 0.02
yfirst   = 36.5
yinc     = 0.02
"""                                                    # griglia MOLOCH 0.02 gradi (358701 punti)


def log(msg):
    print(f"[{datetime.now():%H:%M:%S}] {msg}", flush=True)


# ------------------------------------------------------------------------------------------
# download

def url_for(run, param, step):
    """URL DWD di un parametro e di un passo (file .grib2.bz2 su griglia regolare 0.0625 gradi)."""
    return (f"{BASE}/{run:%H}/{param.lower()}/icon-eu_europe_regular-lat-lon_single-level_"
            f"{run:%Y%m%d%H}_{step:03d}_{param}.grib2.bz2")


def exists(url):
    try:
        with urllib.request.urlopen(urllib.request.Request(url, method="HEAD"), timeout=30) as r:
            return r.status == 200
    except Exception:
        return False


def wait_run(run, wait_min):
    """Aspetta che l'ultimo passo dell'ultimo parametro sia pubblicato (run completo)."""
    last = url_for(run, list(PARAMS)[-1], STEPS[-1])
    t0 = time.time()
    while not exists(last):
        if (time.time() - t0) / 60 >= wait_min:
            raise RuntimeError(f"run ICON-EU {run:%Y%m%d%H} non completo dopo {wait_min} minuti")
        log(f"run {run:%Y%m%d%H} non ancora completo: riprovo tra 5 minuti")
        time.sleep(300)


def fetch(url, dest, tries=4):
    """Scarica e decomprime un file; salta se gia' presente; riprova in caso di errore."""
    if dest.exists() and dest.stat().st_size > 0:
        return dest
    last = None
    for k in range(tries):
        try:
            with urllib.request.urlopen(url, timeout=120) as r:
                raw = r.read()
            tmp = dest.with_suffix(".part")
            tmp.write_bytes(bz2.decompress(raw))
            tmp.replace(dest)
            return dest
        except Exception as e:  # rete, 404 temporaneo, file troncato
            last = e
            time.sleep(15 * (k + 1))
    raise RuntimeError(f"download fallito: {url}: {last}")


def download_all(run, gribdir, nthreads):
    jobs = [(url_for(run, p, s), gribdir / f"{p}_{s:03d}.grib2") for p in PARAMS for s in STEPS]
    log(f"download di {len(jobs)} file ICON-EU ({nthreads} in parallelo)")
    with ThreadPoolExecutor(nthreads) as ex:
        list(ex.map(lambda j: fetch(*j), jobs))


# ------------------------------------------------------------------------------------------
# remap sulla griglia MOLOCH

def remap_param(param, gribdir, workdir, griddes):
    """cdo: unisce i passi di un parametro e li interpola (bilineare) sulla griglia MOLOCH."""
    files = [str(gribdir / f"{param}_{s:03d}.grib2") for s in STEPS]
    missing = [f for f in files if not os.path.exists(f)]
    if missing:
        raise RuntimeError(f"{param}: mancano {len(missing)} file (es. {missing[0]})")
    out = workdir / f"{param}_moloch.nc"
    cmd = ["cdo", "-s", "-O", "-f", "nc4", f"-remapbil,{griddes}", "-mergetime"] + files + [str(out)]
    subprocess.run(cmd, check=True)
    with xr.open_dataset(out) as ds:
        var = [v for v in ds.data_vars if ds[v].ndim >= 3][0]
        da = ds[var].squeeze(drop=True)            # (tempo, lat, lon)
        a = da.values.astype(np.float32)
        lat, lon = ds["lat"].values, ds["lon"].values
    if a.shape[0] != len(STEPS):
        raise RuntimeError(f"{param}: {a.shape[0]} passi dopo il remap invece di {len(STEPS)}")
    if lat[0] > lat[-1]:                           # latitudini crescenti
        a, lat = a[:, ::-1, :], lat[::-1]
    return a, lat, lon


# ------------------------------------------------------------------------------------------
# serie oraria +1..+120

def to_hourly(a):
    """Valori istantanei: ore pubblicate copiate, ore mancanti (dopo +78) interpolate linearmente."""
    idx = {s: k for k, s in enumerate(STEPS)}
    out = np.empty((HOURS.size,) + a.shape[1:], np.float32)
    for h in HOURS:
        if h in idx:
            out[h - 1] = a[idx[h]]
        else:
            p = max(s for s in STEPS if s < h)
            n = min(s for s in STEPS if s > h)
            w = (h - p) / (n - p)
            out[h - 1] = (1 - w) * a[idx[p]] + w * a[idx[n]]
    return out


def cos_zenith(t, lat, lon):
    """Coseno dell'angolo zenitale (>= 0) all'istante t (UTC) su una griglia lat x lon (NOAA)."""
    doy = t.timetuple().tm_yday
    hr = t.hour + t.minute / 60
    g = 2 * np.pi / 365 * (doy - 1 + (hr - 12) / 24)
    decl = (0.006918 - 0.399912 * np.cos(g) + 0.070257 * np.sin(g) - 0.006758 * np.cos(2 * g)
            + 0.000907 * np.sin(2 * g) - 0.002697 * np.cos(3 * g) + 0.00148 * np.sin(3 * g))
    eqt = 229.18 * (0.000075 + 0.001868 * np.cos(g) - 0.032077 * np.sin(g)
                    - 0.014615 * np.cos(2 * g) - 0.040849 * np.sin(2 * g))
    la, lo = np.meshgrid(np.radians(lat), lon, indexing="ij")
    ha = np.radians((hr * 60 + eqt + 4 * lo) / 4 - 180)
    return np.clip(np.sin(la) * np.sin(decl) + np.cos(la) * np.cos(decl) * np.cos(ha), 0, None)


def radiation_hourly(mean_since_start, run, lat, lon):
    """
    Radiazione globale media oraria (W/m2) da ASWDIR_S + ASWDIFD_S, che ICON-EU fornisce come
    media dall'inizio del run: media sull'intervallo (t0,t1] = (M(t1)*t1 - M(t0)*t0)/(t1-t0).
    Nei blocchi triorari (dopo +78) la media di 3 ore e' ripartita sulle ore con cos(zenit).
    """
    idx = {s: k for k, s in enumerate(STEPS)}
    M = lambda s: 0.0 if s == 0 else mean_since_start[idx[s]]  # noqa: E731
    out = np.zeros((HOURS.size,) + mean_since_start.shape[1:], np.float32)
    for h in range(1, 79):
        out[h - 1] = M(h) * h - M(h - 1) * (h - 1)
    for t in range(81, 121, 3):
        m3 = (M(t) * t - M(t - 3) * (t - 3)) / 3.0
        cz = [cos_zenith(run + timedelta(hours=h - 0.5), lat, lon) for h in (t - 2, t - 1, t)]
        czm = (cz[0] + cz[1] + cz[2]) / 3.0
        for h, c in zip((t - 2, t - 1, t), cz):
            out[h - 1] = np.where(czm > 0.01, m3 * c / np.maximum(czm, 0.01), m3)
    return np.clip(out, 0, None)


def build_dataset(fields, run, lat, lon):
    """Dataset orario con i nomi che salutepy riconosce (standardize e _extra)."""
    vt = np.array([np.datetime64(run.replace(tzinfo=None) + timedelta(hours=int(h)), "ns") for h in HOURS])
    dims = ("valid_time", "latitude", "longitude")
    return xr.Dataset({k: (dims, v, {"units": UNITS[k]}) for k, v in fields.items()},
                      coords={"valid_time": vt, "latitude": lat, "longitude": lon,
                              "time": np.datetime64(run.replace(tzinfo=None), "ns")})


# ------------------------------------------------------------------------------------------
# indici e scrittura dei NetCDF

def compute_and_write(ds, run, outdir, workers, n_files, compress):
    from salutepy.pipeline.meteosalute_nc import compute_step, load_fillrk, rome_offset_h, write_step
    run64 = np.datetime64(run.replace(tzinfo=None), "s")
    fill = load_fillrk()
    offset = rome_offset_h(run64 + np.timedelta64(1, "h"))   # CET=1 / CEST=2, fisso per il run
    log(f"nomi dei file in ora italiana: UTC+{offset}")
    written = []
    for i in range(1, n_files + 1):
        t0 = time.time()
        # first_step=2 -> valid = run + i ore (passo +i)
        fields, la, lo, valid, _ = compute_step(ds, run64, i, time_mode="valid", first_step=2,
                                                fill=fill, workers=workers)
        label = (valid + np.timedelta64(offset, "h")).astype(object)
        out = outdir / f"icon{run:%H}_{label:%Y%m%d%H}.nc"
        write_step(out, fields, la, lo, valid, compress=compress, attrs={
            "source": f"ICON-EU (DWD open data) run {run:%Y%m%d%H} UTC, remapbil sulla griglia MOLOCH 0.02",
            "valid_time_utc": str(valid), "lead_time_h": str(i), "time_mode": "valid",
            "interpolated_in_time": "yes" if i > 78 and i not in STEPS else "no",
            "producer": "icon_moloch.py + salutepy.pipeline.meteosalute_nc"})
        written.append(out)
        log(f"{i:3d}/{n_files} {out.name}  valido {valid} UTC  {time.time() - t0:4.1f} s")
    return written


# ------------------------------------------------------------------------------------------
# prodotti giornalieri, mappe, matrici

def cdo(*args):
    subprocess.run(["cdo", "-s", "-O"] + [str(x) for x in args], check=True)


def daily_products(outdir, run):
    """File giornalieri per i giorni locali completi (24 file orari). Ritorna le date AAAA-MM-GG."""
    days = {}
    for f in sorted(outdir.glob(f"icon{run:%H}_??????????.nc")):
        days.setdefault(f.stem.split("_")[1][:8], []).append(f)
    full = [d for d in sorted(days) if len(days[d]) == 24]
    out = []
    for d in full:
        iso = f"{d[:4]}-{d[4:6]}-{d[6:]}"
        day, mx, mn = outdir / f"day_{iso}.nc", outdir / f"max_{iso}.nc", outdir / f"min_{iso}.nc"
        cdo("cat", *sorted(days[d]), day)                                   # 24 ore in un file
        cdo("-selvar,ta2m", "-timmax", day, mx)                             # massima
        cdo("-selvar,ta2m", "-timmin", day, mn)                             # minima
        cdo("sub", mx, mn, outdir / f"excursion_{iso}.nc")                  # escursione
        cdo("-expr,t_gt34=(ta2m>=34)?1:0;", mx, outdir / f"tgt34_{iso}.nc")   # mappa TGG35
        cdo("-expr,t_dayice=(ta2m<=0)?1:0;", mn, outdir / f"tdayice_{iso}.nc")  # giorni di gelo
        out.append(iso)
    log(f"giorni completi: {', '.join(out) if out else 'nessuno'}")
    return out


def make_maps(outdir, graphdir, run, workers):
    """Mappe con graph_fast.r (stesso codice delle mappe MOLOCH, cartelle e annotazioni ICON)."""
    graphdir.mkdir(parents=True, exist_ok=True)
    for f in graphdir.glob("*.png"):
        f.unlink()
    env = dict(os.environ,
               SALUTE_GRAPH_DATADIR=f"{outdir}/", SALUTE_GRAPH_OUTDIR=f"{graphdir}/",
               SALUTE_GRAPH_PATTERN=f"icon{run:%H}_", SALUTE_GRAPH_MODEL="ICON-EU ",
               SALUTE_GRAPH_INIT=f"{run:%Y-%m-%d} +{run:%H} UTC", SALUTE_GRAPH_INITDAY=f"{run:%Y-%m-%d} {run:%H} UTC",
               SALUTE_GRAPH_HOUR0="1", SALUTE_GRAPH_DAILY_EXTRA="1", SALUTE_GRAPH_TAG=f"icon{run:%H}x",
               SALUTE_NCORES=str(workers))
    script = Path(__file__).with_name("graph_fast.r")
    log(f"mappe con {script.name} in {graphdir}")
    subprocess.run(["Rscript", str(script)], check=True, env=env)


MATRIX_VARS = ["wbgtsun", "wbgtsha", "utci", "utcisha", "rkcla_int", "rkcla_nint", "windchill"]


def write_matrices(outdir, run, geo_csv, landmask_rds, days):
    """Matrici CSV come crea_matrici.r: ID, X, Y, Z, P e una colonna per ora (o per giorno)."""
    import netCDF4
    import pandas as pd
    import pyreadr
    mdir = outdir / "matrici"
    mdir.mkdir(exist_ok=True)
    geo = pd.read_csv(geo_csv)
    lm = list(pyreadr.read_r(str(landmask_rds)).values())[0]
    lm = np.asarray(lm.iloc[:, 0] if hasattr(lm, "iloc") else lm).ravel()
    base = pd.DataFrame({"ID": np.arange(1, len(geo) + 1)})
    base[["X", "Y", "Z"]] = geo.iloc[:, :3].values
    base["P"] = lm
    files = sorted(outdir.glob(f"icon{run:%H}_??????????.nc"))
    labels = [datetime.strptime(f.stem.split("_")[1], "%Y%m%d%H").strftime("%Y-%m-%d %H:%M") for f in files]

    def read(f, var):
        with netCDF4.Dataset(f) as nc:
            a = np.asarray(nc[var][:], dtype=np.float32).ravel()   # nord->sud, ovest->est (come R)
        a[a <= -999] = np.nan
        return np.round(a, 1)

    for var in MATRIX_VARS:
        df = pd.concat([base, pd.DataFrame(np.column_stack([read(f, var) for f in files]), columns=labels)], axis=1)
        df.to_csv(mdir / f"icon{run:%H}_{var}_latest.csv", index=False, na_rep="NA", float_format="%.1f")
        log(f"matrice {var}: {len(files)} ore")
    if days:
        cols = {f"day_{d}": read(outdir / f"max_{d}.nc", "ta2m") for d in days}
        pd.concat([base, pd.DataFrame(cols)], axis=1).to_csv(
            mdir / f"icon{run:%H}_tmax_latest.csv", index=False, na_rep="NA", float_format="%.1f")
        log(f"matrice tmax: {len(days)} giorni")
    (mdir / "date_latest.txt").write_text(f"{run:%Y%m%d%H}\n")


# ------------------------------------------------------------------------------------------

def mail_error(subject, body):
    script = Path(__file__).with_name("send_mail_nomodel.py")
    if script.exists():
        subprocess.run(["python3", str(script), subject, body], check=False)


def main(argv=None):
    ap = argparse.ArgumentParser(description="Catena ICON-EU su griglia MOLOCH, 5 giorni orari")
    ap.add_argument("--run", required=True, choices=["00", "12"], help="run ICON-EU (UTC)")
    ap.add_argument("--date", default=None, help="data del run AAAAMMGG (default: oggi UTC)")
    ap.add_argument("-d", "--outdir", default="/home/salute/data/output/products_icon")
    ap.add_argument("--workdir", default=None, help="cartella temporanea (default /tmp/icon_work_<run>)")
    ap.add_argument("--source-dir", default=None, help="usa i .grib2 gia' presenti qui (<PARAM>_<fff>.grib2), senza download")
    ap.add_argument("--griddes", default=None, help="griglia di destinazione per cdo (default: MOLOCH 0.02 gradi)")
    ap.add_argument("-w", "--workers", type=int, default=int(os.environ.get("SALUTE_NCORES", "4")))
    ap.add_argument("--download-threads", type=int, default=8)
    ap.add_argument("--wait-min", type=int, default=120, help="minuti massimi di attesa del run completo")
    ap.add_argument("-n", "--n-files", type=int, default=120, help="ore da produrre (prove: meno di 120)")
    ap.add_argument("--graphdir", default="/home/salute/wrf/graph_icon", help="cartella delle mappe")
    ap.add_argument("--geo", default="/home/salute/data/ZONAWKCLIMATE2/geo/XYZ_mol02.csv", help="coordinate e quota dei pixel")
    ap.add_argument("--landmask", default=str(Path(__file__).with_name("landmask_data.rds")), help="maschera terra/mare")
    ap.add_argument("--no-maps", action="store_true", help="non produrre le mappe")
    ap.add_argument("--no-matrici", action="store_true", help="non produrre le matrici CSV")
    ap.add_argument("--keep", action="store_true", help="non cancellare i file temporanei")
    ap.add_argument("--no-compress", action="store_true", help="NetCDF non compressi (circa 60 MB per ora invece di ~15)")
    ap.add_argument("--keep-runs", type=int, default=4, help="run da tenere su disco (NetCDF e mappe); i piu' vecchi sono cancellati")
    ap.add_argument("--mail-on-error", action="store_true", help="mail con send_mail_nomodel.py se fallisce")
    a = ap.parse_args(argv)

    day = datetime.strptime(a.date, "%Y%m%d") if a.date else datetime.now(timezone.utc)
    run = datetime(day.year, day.month, day.day, int(a.run), tzinfo=timezone.utc)
    work = Path(a.workdir or f"/tmp/icon_work_{a.run}")
    outdir = Path(a.outdir) / f"{run:%Y%m%d%H}"
    t_start = time.time()
    try:
        work.mkdir(parents=True, exist_ok=True)
        outdir.mkdir(parents=True, exist_ok=True)
        shutil.rmtree(outdir / "matrici", ignore_errors=True)
        for f in outdir.glob("*"):
            f.unlink()
        griddes = Path(a.griddes) if a.griddes else work / "moloch_grid.txt"
        if not a.griddes:
            griddes.write_text(GRIDDES)

        if a.source_dir:
            gribdir = Path(a.source_dir)
        else:
            gribdir = work / "grib"
            gribdir.mkdir(exist_ok=True)
            wait_run(run, a.wait_min)
            download_all(run, gribdir, a.download_threads)

        log("remap sulla griglia MOLOCH")
        raw, lat, lon = {}, None, None
        for p in PARAMS:
            raw[p], lat, lon = remap_param(p, gribdir, work, griddes)
        fields = {PARAMS[p]: to_hourly(raw[p]) for p in PARAMS if PARAMS[p]}
        fields["rsds"] = radiation_hourly(raw["ASWDIR_S"] + raw["ASWDIFD_S"], run, lat, lon)
        del raw
        ds = build_dataset(fields, run, lat, lon)

        log("calcolo degli indici con salutepy")
        files = compute_and_write(ds, run, outdir, a.workers, min(a.n_files, 120), not a.no_compress)
        del ds, fields
        days = daily_products(outdir, run)
        if not a.no_maps:
            make_maps(outdir, Path(a.graphdir) / f"{run:%Y%m%d%H}", run, a.workers)
        if not a.no_matrici:
            write_matrices(outdir, run, a.geo, a.landmask, days)
        (outdir / "okicon.file").write_text("ok\n")
        for base in (Path(a.outdir), Path(a.graphdir)):                     # pulizia dei run vecchi
            runs = sorted(d for d in base.glob("??????????") if d.is_dir())
            for d in runs[:-a.keep_runs] if a.keep_runs > 0 else []:
                shutil.rmtree(d, ignore_errors=True)
                log(f"cancellato il run vecchio {d}")
        log(f"fatto: {len(files)} NetCDF in {outdir} in {(time.time() - t_start) / 60:.1f} minuti")
        if not a.keep and not a.source_dir:
            shutil.rmtree(work, ignore_errors=True)
        return 0
    except Exception as e:
        traceback.print_exc()
        if a.mail_on_error:
            mail_error(f"Catena ICON run {a.run} fallita",
                       f"icon_moloch.py, run ICON-EU {run:%Y%m%d%H} UTC: {e}. Verificare il log.")
        return 1


if __name__ == "__main__":
    sys.exit(main())
