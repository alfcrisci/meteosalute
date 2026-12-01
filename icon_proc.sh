#!/bin/bash
# ==========================================================================================
# icon_proc.sh - AVVIO della catena parallela ICON-EU (lanciato da cron, run 00 e 12 UTC).
# Uso: icon_proc.sh 00   oppure   icon_proc.sh 12
# Lancia icon_moloch.py: scarica ICON-EU dal DWD, lo riporta sulla griglia MOLOCH e scrive
# 120 NetCDF orari in /home/salute/data/output/products_icon/<AAAAMMGGHH>/.
# Log: ~/wrf/log/icon_proc_<run>_AAAAMMGG.log
# I file del DWD restano pubblici circa 24 ore: il run va elaborato in giornata.
# ==========================================================================================

RUN=$1
if [ "$RUN" != "00" ] && [ "$RUN" != "12" ]; then
  echo "Uso: $0 00|12"
  exit 1
fi

WRF=$HOME/wrf
LOGS=$WRF/log
SCRIPTS=/home/salute/wrf/scripts23

# ambiente di sistema (cdo nel PATH)
source /etc/profile
source $HOME/.bashrc
export PATH=/usr/local/bin:$PATH

# tutto l'output nel log giornaliero del run
exec 1>>$LOGS/icon_proc_${RUN}_`date +"%Y%m%d"`.log
exec 2>&1

# credenziali per la mail di errore (stesso file della procedura MOLOCH)
ENVFILE=${SALUTE_ENV_FILE:-$SCRIPTS/salute_env.sh}
[ -f "$ENVFILE" ] && source "$ENVFILE"

PY=${SALUTEPY_PYTHON:-/home/salute/salute-env/bin/python}   # venv con salutepy
NCORES=${SALUTE_ICON_NCORES:-8}                              # core per il calcolo degli indici

echo "+++"`date +%c`"+++ START catena ICON-EU run $RUN"
initime=`date +%s`

$PY $SCRIPTS/icon_moloch.py --run $RUN -w $NCORES --wait-min 180 --mail-on-error
rc=$?

echo "+++"`date +%c`"+++ END catena ICON-EU run $RUN (codice $rc) in $((($(date +%s)-initime)/60+1)) minuti"
exit $rc
