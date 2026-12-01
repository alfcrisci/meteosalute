# meteosalute-worklimate

Procedura operativa **Meteosalute / Worklimate** (CNR-IBE, Firenze): dal run delle 12 UTC del
modello MOLOCH (griglia 0.02°, Italia) produce ogni giorno indici biometeorologici e di rischio
da caldo sul lavoro, mappe, matrici CSV per il sito e per Poste, e li invia ai server di
destinazione.

- 72 NetCDF orari (00–23 locali del giorno dopo il run e dei due seguenti) con 42 variabili:
  WBGT al sole e all'ombra, UTCI, Steadman, PMV, classi di rischio caldo, perdita di
  produttività e di tempo di lavoro, windchill, THI…
- circa 1.700 mappe PNG (GrADS + ImageMagick) con logo e disclaimer;
- matrici CSV `*_latest.csv`, invio FTP/SCP, mail di esito.

Il calcolo dei NetCDF può essere fatto in R (`rBiometeo`, `HeatStress`) o in Python con
[salutepy](https://github.com/alfcrisci/salutepy).

## Catena parallela ICON-EU

`icon_proc.sh 00|12` + `icon_moloch.py`: ogni run ICON-EU (00 e 12 UTC) viene scaricato dal DWD,
riportato sulla griglia MOLOCH 0.02° e trasformato negli stessi 42 indici per **5 giorni orari**
(120 NetCDF `icon<HH>_AAAAMMGGHH.nc`). Dettagli nella sezione 12 del manuale.

## Installazione

```bash
cd /home/salute/wrf
git clone https://github.com/alfcrisci/meteosalute-.git scripts23
cd scripts23
cp salute_env.sh.example salute_env.sh     # credenziali e destinazioni da riempire sul server
chmod 600 salute_env.sh
nano salute_env.sh                          # inserire i valori reali
```

Requisiti: R (`terra`, `ncdf4`, `udunits2`, `rBiometeo` ≥ 0.4.2, `HeatStress`, `future.apply`,
`suntools`, `stringr`, `magick`, `RCurl`, `naturalsort`, `raster`, `ClimateOperators`), `cdo`,
`grads`, ImageMagick, `curl`, `sshpass`, `python3`. Per la versione Python: un venv con
`salutepy[fast]` (vedi il manuale).

I percorsi del server (`/home/salute/...`) sono in `plot_aux23.r` e in testa agli script.

## Avvio

Da cron, ogni giorno dopo l'arrivo del run delle 12 UTC:

```bash
/home/salute/wrf/scripts23/italia_proc_23.sh 12 72
```

Il log è in `~/wrf/log/italia_proc_23_AAAAMMGG.log`.

## Configurazione

| Dove | Cosa |
|---|---|
| `salute_env.sh` (da `salute_env.sh.example`, escluso da git) | account e destinatari delle mail, server FTP e SCP con le credenziali |
| `italia_proc_23.sh` | interprete Python di salutepy, numero di core, tempi di attesa del GRIB |
| `salute_elab.r`, riga 50 | calcolo dei NetCDF in R (`meteosalute_op_dir_mol01.r`) o in Python (`meteosalute_op_dir_mol01_py.r`) |

## Documentazione

[MANUALE_PROCEDURA.md](MANUALE_PROCEDURA.md): sequenza dei passi, ora legale, mail, controlli
dopo un run, elenco dei file. Ogni script ha in testa un commento che spiega cosa fa, input,
output e chi lo chiama.

## Licenza

GPL-3.0-or-later (vedi [LICENSE](LICENSE)), come `salutepy` e `biometeo.js`.
