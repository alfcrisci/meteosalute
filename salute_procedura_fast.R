#!/usr/bin/env Rscript
# ==========================================================================================
# salute_procedura_fast.R - ORCHESTRATORE della procedura (lanciato da italia_proc_23.sh).
# Esegue in ordine: NetCDF orari e giornalieri (salute_elab.r), mappe TGG35 e giorni di gelo,
# tutte le altre mappe (graph_fast.r), matrici CSV, invio dei file, estrazioni sulle stazioni,
# mail di esito, pulizia della cartella del modello.
# Ogni passo e' un Rscript separato: un errore in un passo non ferma i successivi, tranne il
# controllo su okfileprocedura.file dopo salute_elab.r.
# ==========================================================================================


###########################################################################
#
#                            IBE - Firenze
#
# Author  : Alfonso Crisci <alfonso.crisci@ibe.cnr.it>
# Date    : 2008-01-20
# Update  : 2015-01-19
# Update  : 2023-01-16
# Purpose : Moloch 02 Model Work Climate product generation
#
# Need ImageMagick and cdo installed and available at command line.
#
###########################################################################

# Go to work directory

message("##############################################################################################################\n")
message("##############################################################################################################\n")

message("Producing Moloch netcdf files\n")

# PASSO 1: attesa GRIB, 72 NetCDF orari, file giornalieri (max/min/escursione), soglie
system("Rscript /home/salute/wrf/scripts23/salute_elab.r")

# la mail per il modello mancante la manda gia' meteosalute_op_dir_mol01*.r: qui solo stop
# okfileprocedura.file e' scritto solo se i NetCDF sono stati prodotti: altrimenti stop
if (!file.exists("/home/salute/data/output/products23/okfileprocedura.file")) { stop("Mancano le previsioni del modello") }



# consumato il segnale: lo si rimuove per il run successivo
file.remove("/home/salute/data/output/products23/okfileprocedura.file")


message("##############################################################################################################\n")
message("##############################################################################################################\n")

message("Producing images for WORKCLIMATE\n")

# PASSO 2: 5 mappe TGG35_ita_1..5 (Tmax >= 34 C)
system("Rscript /home/salute/wrf/scripts23/graph_daily_max.r") # produzione mappe >35

# PASSO 3: 5 mappe t_dayice_ita_1..5 (giorni di gelo)
system("Rscript /home/salute/wrf/scripts23/graph_daily_t_dayice.r") # produzione giorni gelo

# system("Rscript /home/salute/wrf/scripts23/graph_fast.r") # TUTTE le mappe orarie e giornaliere + loghi, in parallelo

# PASSO 4: tutte le mappe orarie e giornaliere + logo e disclaimer, in parallelo (18 processi)
system("SALUTE_NCORES=18 Rscript /home/salute/wrf/scripts23/graph_fast.r")
message("##############################################################################################################\n")
message("##############################################################################################################\n")

# loghi gia' applicati da graph_fast.r

message("##############################################################################################################\n")
message("##############################################################################################################\n")

message("Create matrix!\n")

# PASSO 5: matrici CSV *_latest.csv per il sito e per Poste
system("Rscript /home/salute/wrf/scripts23/crea_matrici.r")

message("##############################################################################################################\n")
message("##############################################################################################################\n")

message("Send files\n")

# PASSO 6: invio FTP/SCP di mappe e CSV, archiviazione
system("Rscript /home/salute/wrf/scripts23/sendfile.R")

message("##############################################################################################################\n")
message("##############################################################################################################\n")


message("Lamma Images\n")


# mappe Lamma gia' prodotte da graph_fast.r PRIMA di sendfile.R


message("##############################################################################################################\n")
message("##############################################################################################################\n")
message("Estrazioni\n")

# PASSO 7: estrazione dei dati del modello sulle stazioni (validazione)
system("Rscript /home/salute/wrf/scripts23/estrai_dati_modelli.r")


# PASSO 8: mail di esito positivo
system("python3 /home/salute/wrf/scripts23/send_mail_okmodel.py")

message("##############################################################################################################\n")
message("##############################################################################################################\n")

source("/home/salute/wrf/scripts23/plot_aux23.r")

# PULIZIA: rimuove i GRIB del run dalla cartella del modello
setwd(model_dir)

message("Rimuovi tutti i files da lamma_models \n")

file.remove(list.files(pattern="00_")) # remove old files 00  
file.remove(list.files(pattern="gfs")) # remove old files   
file.remove(list.files(pattern="ecm")) # remove old files  

message("End\n")


message("##############################################################################################################\n")
message("##############################################################################################################\n")


