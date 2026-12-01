# Procedura Meteosalute / Worklimate — manuale operativo

Versione del 01/12/2026. Contenuto dello zip `procedura_meteosalute_20261201.zip`.

## 1. Cosa fa la procedura

Ogni giorno, dal run delle **12 UTC** del modello MOLOCH (griglia 0.02°, Italia), la procedura:

1. aspetta il GRIB del modello e lo copia nella cartella di lavoro;
2. calcola **72 NetCDF orari** di indici biometeorologici (WBGT, UTCI, Steadman, rischio caldo, produttività…), dalle **00 alle 23 locali** del giorno successivo al run e dei due seguenti;
3. calcola i campi giornalieri (massime, minime, escursione, soglie Tmax ≥ 34 °C e giorni di gelo);
4. produce circa **1.700 mappe PNG** con logo e disclaimer;
5. crea le matrici CSV per il sito e per Poste;
6. invia mappe e CSV via FTP/SCP e manda una mail di esito.

## 2. Installazione sul server

Gli script vanno in `/home/salute/wrf/scripts23/`. I percorsi sono scritti negli script (vedi `plot_aux23.r`).

```bash
cd /home/salute/wrf
cp -a scripts23 scripts23_bak_$(date +%Y%m%d)      # backup della versione precedente
unzip -o procedura_meteosalute_20261201.zip -d scripts23
chmod +x scripts23/*.sh
cp scripts23/salute_env.sh.example scripts23/salute_env.sh   # poi inserire i valori reali
chmod 600 scripts23/salute_env.sh
```

Requisiti: R con `terra`, `ncdf4`, `udunits2`, `rBiometeo` (≥ 0.4.2), `HeatStress`, `future.apply`, `suntools`, `stringr`, `magick`, `RCurl`, `naturalsort`, `raster`, `ClimateOperators`; `cdo`; `grads`; ImageMagick; `python3` (per le mail).

Il cron deve lanciare `italia_proc_23.sh 12 72` (gli argomenti non sono usati, ma sono richiesti).

## 3. Sequenza della procedura

`italia_proc_23.sh` → `salute_procedura_fast.R`, che lancia in ordine:

| Passo | Script | Cosa fa |
|---|---|---|
| 1 | `salute_elab.r` | pulisce le cartelle di lavoro, chiama `check_file4gfs.R` (ripiego su ECMWF se manca GFS) e `meteosalute_op_dir_mol01.r` (NetCDF orari), poi crea file giornalieri, max/min/escursione e soglie con `cdo` |
| — | controllo | se manca `okfileprocedura.file` la procedura si ferma (nessuna mappa, nessun invio) |
| 2 | `graph_daily_max.r` + `plot_images_daymax.r` | 5 mappe TGG35 (Tmax ≥ 34 °C) |
| 3 | `graph_daily_t_dayice.r` + `plot_images_t_dayice.r` | 5 mappe dei giorni di gelo |
| 4 | `graph_fast.r` | **tutte** le mappe orarie (rischio caldo + 19 indici) e giornaliere (max/min/escursione), in parallelo, con logo e disclaimer; aggiunge logo e disclaimer anche alle mappe dei passi 2–3 |
| 5 | `crea_matrici.r` | CSV `*_latest.csv` in `ZONAWKCLIMATE2` e per Poste |
| 6 | `sendfile.R` | invio FTP (zonazero, UTCI) e SCP (LaMMA), archiviazione |
| 7 | `estrai_dati_modelli.r` + `extract_samples_simple.R` | estrazioni sulle stazioni (`location/wk_staz_obs_61.rds`) |
| 8 | `send_mail_okmodel.py` | mail "Sembra tutto bene!" |

## 4. Calcolo dei NetCDF: R o Python

Ci sono due versioni intercambiabili del passo che produce i 72 NetCDF; la scelta è alla **riga 50 di `salute_elab.r`**.

* **`meteosalute_op_dir_mol01.r`** (R, attiva di default): calcolo pixel per pixel con `rBiometeo`/`HeatStress`. Lenta.
* **`meteosalute_op_dir_mol01_py.r`** (Python): stessa preparazione in R, calcolo con `salutepy` (`python -m salutepy.pipeline.meteosalute_nc --time-mode valid`), circa **9 minuti** con 11 core. Controlla che i 72 file esistano prima di dare l'ok.

Per passare a Python, dopo averlo confrontato con R sullo stesso GRIB:

```bash
cd /home/salute/wrf/scripts23
cp salute_elab.r no_operative/salute_elab_preR2py_backup.r
sed -i 's/meteosalute_op_dir_mol01\.r"/meteosalute_op_dir_mol01_py.r"/' salute_elab.r
```

Per tornare a R: ripristinare il backup.

### Installazione di salutepy (solo per la versione Python)

```bash
uv venv ~/salute-env --python 3.12          # oppure python3.12 -m venv ~/salute-env
source ~/salute-env/bin/activate
pip install -U pip setuptools wheel
pip install --only-binary=:all: "rasterio>=1.3" netCDF4
pip install "salutepy[fast] @ git+https://github.com/alfcrisci/salutepy"
python -m salutepy.pipeline.meteosalute_nc --help
```

Sul server attuale (Ubuntu con GDAL 3.0 ed ecCodes 2.6) `rasterio` e `netCDF4` vanno installati **solo da wheel**, altrimenti pip li compila contro le librerie di sistema troppo vecchie. L'avviso "ecCodes 2.39.0 or higher is recommended" è innocuo (lettura del GRIB più lenta di circa un minuto).

## 5. Configurazione (variabili d'ambiente)

Impostate in `italia_proc_23.sh`, tranne le credenziali che stanno in `salute_env.sh` (escluso da git, letto da `italia_proc_23.sh`).

| Variabile | Default | Uso |
|---|---|---|
| `SALUTEPY_PYTHON` | `python3` | interprete del venv con salutepy (es. `/home/salute/salute-env/bin/python`) |
| `SALUTE_NCORES` | core − 1 | thread di salutepy (consigliato 11: core fisici − 1) e processi di `graph_fast.r` |
| `SALUTE_WAIT_MAX_MIN` | 180 | minuti massimi di attesa del GRIB |
| `SALUTE_WAIT_STEP_MIN` | 5 | minuti tra due controlli del GRIB |
| `SALUTE_SMTP_USER`, `SALUTE_SMTP_PASSWORD` | — (obbligatorie) | account per l'invio delle mail |
| `SALUTE_SMTP_SERVER`, `SALUTE_SMTP_PORT` | outlook.office365.com, 587 | server SMTP |
| `SALUTE_MAIL_TO` | — (obbligatoria) | destinatari delle mail, separati da virgola |
| `SALUTE_FTP_HOST`, `SALUTE_FTP_USERPWD` | — (obbligatorie) | server FTP zonazero e `utente:password` |
| `SALUTE_SCP_DEST`, `SSHPASS` | — (obbligatorie) | `utente@server` LaMMA e password per `sshpass -e` |

Le credenziali stanno in `salute_env.sh`, creato da `salute_env.sh.example` e protetto con `chmod 600`; non va mai messo su git (e' in `.gitignore`). Per lanciare uno script a mano: `source salute_env.sh` prima del comando.

`salute_procedura_fast.R` lancia `graph_fast.r` con `SALUTE_NCORES=18` (le mappe aspettano soprattutto GrADS e il disco). Se il server ha meno di 16 GB di RAM, scendere a 12.

## 6. Ora legale

Il primo NetCDF deve valere sempre alle **00 locali** del giorno dopo il run:

* CEST (estate, UTC+2): 00 locali = 22 UTC = passo **11** del GRIB;
* CET (inverno, UTC+1): 00 locali = 23 UTC = passo **12**.

Il passo è scelto in automatico; nel log compare `Ora locale CET (UTC+ 1 ) -> passo iniziale 12`. I nomi dei file (`mol01gfs12_AAAAMMGGHH.nc`) e le mappe sono in ora locale; sulle mappe compare "Valid. CET" o "Valid. CEST". L'offset è fisso per tutto il run: nei 2–3 run a cavallo del cambio d'ora le ore dopo il cambio restano sfasate di un'ora.

## 7. Mail

| Quando | Script | Oggetto |
|---|---|---|
| GRIB non arrivato (o incompleto) entro `SALUTE_WAIT_MAX_MIN` | `send_mail_nomodel.py` | Procedura worklimate |
| Calcolo NetCDF fallito (solo versione Python) | `send_mail_nomodel.py "<oggetto>" "<testo>"` | Produzione NetCDF incompleta |
| Mancano i massimi/minimi dei giorni 4–5 | `send_mail_notendenza.py` | Procedura worklimate |
| Usato ECMWF al posto di GFS | `send_mail_model_ecm.py` | Procedura worklimate |
| Procedura completata | `send_mail_okmodel.py` | Procedura workclimate |

Destinatari: variabile `SALUTE_MAIL_TO` in `salute_env.sh`.

## 8. Controlli dopo un run

Nel log `~/wrf/log/italia_proc_23_AAAAMMGG.log`:

* `Ora locale … passo iniziale 11|12`
* `GRIB trovato: … dopo N minuti`
* (Python) `Prodotti 72 NetCDF in … minuti`
* `Mappe prodotte: 1671 su 1671` — se meno, segue l'elenco delle mappe mancanti con il motivo.

Sui file:

```bash
cd /home/salute/data/output/products23
ls mol01gfs12_*.nc | wc -l                           # 72
cdo showtimestamp $(ls mol01gfs12_*.nc | head -1)    # 23:00 UTC d'inverno, 22:00 UTC d'estate
```

## 9. Modifiche del 01/12/2026

* **Tempo valido** (WBGT, posizione del sole, tempo del NetCDF) corretto: prima sbagliato di 22 ore; WBGT con `hour=TRUE`; THI con `RH_fhg`; globo 0.15 m.
* **Ora legale**: passo iniziale 11/12 automatico, etichetta CET/CEST sulle mappe.
* **Attesa del GRIB** fino a 3 ore, con controllo che il file sia completo.
* **`windchill_latest.csv`** ora viene scritto (prima no, per un errore di copia-incolla).
* `mat_date_acclim_latest.csv` con 10 date, come i dati di acclimatazione.
* Variabile `script_dir` non definita in `salute_elab.r` (mail "notendenza" mai partita).
* **`graph_fast.r`** sostituisce `graph_daily_wkclimate_mol01gfs.r`, `graph_daily_onlybio.r`, `plot_images_wkclimate_mol01gfs.r`, `plot_images_onlybio.r`, `plot_images_day.r` e i due `plot_logo_*.r`: un solo processo R, parallelo, immagini identiche.
  - le mappe UTCI/WBGT/wind ora sono prodotte **prima** dell'invio (prima LaMMA riceveva quelle del giorno precedente);
  - le mappe max/min/escursione sono prodotte una volta sola e con la data giusta (prima riportavano "excursion_AAAA-MM-GG").
* Mail con oggetto e testo personalizzabili, nessuna mail doppia.
* **Commenti nel codice**: ogni script ha in testa un blocco che spiega cosa fa, input, output e chi lo chiama, e commenti sui passi principali. Solo righe di commento aggiunte: il codice non e' cambiato (originali in `no_operative/precommenti/`).

I backup delle versioni precedenti sono in `no_operative/` sul PC di sviluppo, con suffisso `_prefix_backup`, `_preora_backup`, `_prewait_backup`, `_premail_backup`.

## 10. Da fare / attenzione

* **Credenziali**: non sono piu' negli script ma in `salute_env.sh` (sezione 5), escluso da git. Proteggerlo con `chmod 600`. `sshpass -e` legge la password da `SSHPASS`, quindi non compare piu' nella lista dei processi. Restano con credenziali in chiaro `send_mail_serverout.py` e `checkers/` (non fanno parte di questa procedura). Conviene comunque cambiare la password della mail, che e' stata a lungo in chiaro negli script.
* `meteosalute_op_dir_mol01_fix.r` è superato e non incluso.
* `check_file4gfs.R` controlla il ripiego su ECMWF una sola volta, prima dell'attesa del GRIB.
* Se il cron lancia altri script (es. `cleanup23.sh`), verificare che non si sovrappongano alle possibili 3 ore di attesa.

## 11. Elenco dei file

| File | Ruolo |
|---|---|
| `italia_proc_23.sh` | avvio da cron, variabili d'ambiente, log |
| `salute_procedura_fast.R` | orchestratore |
| `salute_elab.r` | NetCDF orari + giornalieri |
| `check_file4gfs.R` | ripiego GFS → ECMWF |
| `meteosalute_op_dir_mol01.r` | NetCDF orari in R |
| `meteosalute_op_dir_mol01_py.r` | NetCDF orari con salutepy |
| `salute_aux.r`, `wbgt_aux.r` | funzioni per il calcolo R |
| `fillrkmoloch02.rds` | vettore anti-bug GrADS per le classi di rischio |
| `plot_aux23.r` | percorsi, pattern, loghi |
| `graph_fast.r` | mappe orarie e giornaliere, loghi |
| `graph_daily_max.r`, `plot_images_daymax.r`, `list_bio_daymax.r` | mappe TGG35 |
| `graph_daily_t_dayice.r`, `plot_images_t_dayice.r`, `list_bio_t_dayice.r` | mappe giorni di gelo |
| `list_bio_wkclimate.r`, `list_bio_only.r`, `list_bio_day.r` | variabili, titoli e nomi delle mappe |
| `biometeo_fig_class.gs`, `biometeo_fig_float.gs`, `legend/` | script e risorse GrADS (palette, legende, maschera, confini) |
| `crea_matrici.r`, `landmask_data.rds` | matrici CSV |
| `sendfile.R` | invii FTP/SCP |
| `estrai_dati_modelli.r`, `extract_samples_simple.R`, `location/wk_staz_obs_61.rds` | estrazioni sulle stazioni |
| `send_mail_*.py` | mail di esito |
| `icon_proc.sh`, `icon_moloch.py` | catena parallela ICON-EU (sezione 12) |

## 12. Catena parallela ICON-EU (5 giorni orari)

Indipendente dalla procedura MOLOCH: non ne usa i file e non ne cambia i prodotti.

* **`icon_proc.sh 00|12`** (cron) lancia **`icon_moloch.py`**, che per il run ICON-EU indicato:
  1. aspetta che il run sia completo sul server open data del DWD (fino a 3 ore) e scarica
     T_2M, TD_2M, U_10M, V_10M, VMAX_10M, PMSL, CLCT, ASWDIR_S, ASWDIFD_S
     (passi +1..+78 orari, +81..+120 triorari; circa 830 file, ~0.9 GB);
  2. li riporta con `cdo remapbil` sulla griglia MOLOCH 651x551 (0.02 gradi);
  3. ricostruisce la serie oraria +1..+120: oltre +78 h le ore mancanti sono interpolate
     linearmente; la radiazione (media dall'inizio del run) e' convertita in media oraria e, nei
     blocchi triorari, distribuita sulle tre ore con il coseno dell'angolo zenitale;
  4. calcola con salutepy le stesse 42 variabili dei NetCDF MOLOCH e scrive **120 file**
     `icon<HH>_AAAAMMGGHH.nc` (ora italiana nel nome, compressi);
  5. per i **giorni locali completi** (24 ore, di solito 4): `day_`, `max_`, `min_`, `excursion_`,
     `tgt34_` (Tmax >= 34 C) e `tdayice_` (Tmin <= 0 C) `AAAA-MM-GG.nc`;
  6. **mappe** con `graph_fast.r` (stesse mappe MOLOCH: 23 orarie per ora, max/min/escursione,
     TGG35, giorni di gelo; annotazione "ICON-EU Init.: ... +12 UTC") in
     `/home/salute/wrf/graph_icon/<AAAAMMGGHH del run>/` (circa 2.770 PNG per run);
  7. **matrici CSV** in `<run>/matrici/`: `icon<HH>_{wbgtsun,wbgtsha,utci,utcisha,rkcla_int,rkcla_nint,windchill}_latest.csv`
     (ID, X, Y, Z, P e una colonna per ora) e `icon<HH>_tmax_latest.csv` (una colonna per giorno).
* Cartelle: NetCDF e matrici in `/home/salute/data/output/products_icon/<AAAAMMGGHH del run>/`,
  `okicon.file` a fine lavoro. Restano su disco gli ultimi 4 run (`--keep-runs`).
* Ore coperte: dal run +1 h al run +120 h (run 12: dalle 13/14 locali del giorno del run alle
  12/13 locali del quinto giorno; run 00: dalle 01/02 locali alle 00/01 locali del quinto giorno).
* Variabili non disponibili in ICON-EU: `lapr` (valori mancanti). Pressione: dal livello del mare.
* `graph_fast.r` legge le variabili `SALUTE_GRAPH_*` impostate da `icon_moloch.py`; senza di esse
  funziona come prima per MOLOCH. I PNG temporanei di GrADS hanno un'etichetta diversa per catena,
  quindi le mappe ICON e MOLOCH possono essere prodotte anche contemporaneamente.
* Mappe e matrici non vengono inviate ai server. Opzioni: `--no-maps`, `--no-matrici`, `--no-compress`.
* In caso di errore: mail con oggetto "Catena ICON run <HH> fallita" (stesso `salute_env.sh`).
* Cron consigliato (ora del server): run 00 verso le 04:30 UTC, run 12 verso le 16:30 UTC.
  Il DWD pubblica il run in circa 2h40'-3h30' e lo tiene online circa 24 ore. Evitare di farla
  girare insieme al calcolo dei NetCDF MOLOCH (stessi core): `SALUTE_ICON_NCORES` (default 8).
* Prova senza download, con file gia' scaricati: `python icon_moloch.py --run 12 --date AAAAMMGG
  --source-dir <cartella con PARAM_fff.grib2> -n 36`.
