#!/bin/bash
# ==========================================================================================
# italia_proc_23.sh - AVVIO della procedura Meteosalute/Worklimate (lanciato da cron).
# Uso: italia_proc_23.sh 12 72   (gli argomenti run e leadtime sono richiesti ma non usati)
# Imposta l'ambiente, scrive il log in ~/wrf/log/italia_proc_23_AAAAMMGG.log e lancia
# salute_procedura_fast.R, che esegue tutti i passi della procedura.
# ==========================================================================================


###########################################################################
#
#                            HIMET - L'Aquila
#
# Author  : Graziano Giuliani <graziano.giuliani@himet.it>
# Date    : 2008-02-13
# Update  : 2015-01-10
# Purpose : WRF Model for Meteosalute over italia
#
###########################################################################

# cartelle di base: modello, log, script
WRF=$HOME/wrf
LOGS=$WRF/log
SCRIPTS=$WRF/scripts23

# controllo argomenti: ne servono 2 (vedi Uso)
if [ $# -ne 2 ]
then
  echo "Not enough arguments"
  echo "Usage: $0 run leadtime"
  echo "Example: $0 00 72"
  exit 1
fi

TODAY="today"
RUN=$1
LEADTIME=$2

# ambiente di sistema e dell'utente (PATH di R, cdo, grads)
source /etc/profile
source $HOME/.bashrc
export PATH=/usr/local/bin:$PATH
export LD_LIBRARY_PATH=/usr/local/lib:$LD_LIBRARY_PATH
# interprete Python del venv con salutepy (usato da meteosalute_op_dir_mol01_py.r)
export SALUTEPY_PYTHON=/home/salute/salute-env/bin/python
# core per il calcolo dei NetCDF con salutepy (12 core fisici - 1)
export SALUTE_NCORES=11


# tutto l'output (stdout e stderr) va nel log giornaliero
exec 1>>$LOGS/`basename $0 .sh`_`date +"%Y%m%d"`.log
exec 2>&1

# --- credenziali e destinazioni: file salute_env.sh (escluso da git, chmod 600) ----------
# modello in salute_env.sh.example; il percorso si puo' cambiare con SALUTE_ENV_FILE
ENVFILE=${SALUTE_ENV_FILE:-/home/salute/wrf/scripts23/salute_env.sh}
if [ -f "$ENVFILE" ]; then
  source "$ENVFILE"
else
  echo "ATTENZIONE: $ENVFILE non trovato: mail e invii FTP/SCP non funzioneranno"
fi

echo "+++"`date +%c --date now`"+++START OF PROCEDURE"
initime=`date +%s`

# Postproc salute



# procedura completa (NetCDF, mappe, matrici, invii, mail)
Rscript /home/salute/wrf/scripts23/salute_procedura_fast.R



# durata totale in minuti, scritta nel log
elatime="$((($(date +%s)-initime)/60+1))"


echo "+++"`date +%c --date now`"+++END OF PROCEDURE IN ${elatime} MINUTES"

exit 0


