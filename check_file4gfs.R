#!/usr/bin/env Rscript
# ==========================================================================================
# check_file4gfs.R - RIPIEGO GFS -> ECMWF (chiamato da salute_elab.r).
# Se il run GFS non e' completo (manca il suo OKFILE) ma quello ECMWF si', copia il GRIB e il
# DAILYVARS ECMWF con il nome GFS, scrive l'OKFILE GFS e manda send_mail_model_ecm.py.
# Il controllo e' fatto una volta sola, prima dell'attesa del GRIB.
# ==========================================================================================


##################################################################################################
## Load libraries
library(stringr)

##################################################################################################
# directory declaring

model_dir="/home/salute/data/output/lamma_models/workclimate2/"
script_dir="/home/salute/wrf/scripts23/"
work_dir="/home/salute/data/output/products23/"

##################################################################################################
# file patterns


model_pattern="12_mol01gfs.grb2$"
model_pattern_ecm="12_mol01ecm.grb2$"
model_pattern_tmaxmin="12_mol01gfs.grb2.DAILYVARS"
model_pattern_tmaxmin_ecm="12_mol01ecm.grb2.DAILYVARS"


##################################################################################################
# set up working directory 

setwd(work_dir)


##############################################################################################
# naming files in products23 

# nomi (con e senza percorso) dei GRIB GFS e ECMWF presenti nella cartella del modello
moloch_namepath=list.files(path=model_dir,pattern=model_pattern,full.names=T)[1]
moloch_namepath_tmaxmin=list.files(path=model_dir,pattern=model_pattern_tmaxmin,full.names=T)[1]
moloch_name=list.files(path=model_dir,pattern=model_pattern)[1]
moloch_name_tmaxmin=list.files(path=model_dir,pattern=model_pattern_tmaxmin)[1]


moloch_namepath_ecm=list.files(path=model_dir,pattern=model_pattern_ecm,full.names=T)[1]
moloch_namepath_tmaxmin_ecm=list.files(path=model_dir,pattern=model_pattern_tmaxmin_ecm,full.names=T)[1]
moloch_name_ecm=list.files(path=model_dir,pattern=model_pattern_ecm)[1]
moloch_name_tmaxmin_ecm=list.files(path=model_dir,pattern=model_pattern_tmaxmin_ecm)[1]


# data del run dal nome del file (la seconda riga usa l'ECMWF, utile se manca il GFS)
dateboldate=try(substr(moloch_name,1,8))
dateboldate=try(substr(moloch_name_ecm,1,8))

#######################################################################################################

# file di segnale che il modello scrive a trasferimento completato
okfile=paste0(model_dir,paste0("OKFILE.WORKCLIMATE2.",dateboldate,"12_mol01gfs.grb2"))

okfile_ecm=paste0(model_dir,paste0("OKFILE.WORKCLIMATE2.",dateboldate,"12_mol01ecm.grb2"))

# GFS non pronto ma ECMWF pronto: si usa l'ECMWF rinominato
if (!file.exists(okfile) && file.exists(okfile_ecm)) { file.copy(moloch_namepath_ecm, str_replace_all(moloch_namepath_ecm,pattern = "ecm", "gfs"),overwrite=T)
                                                       file.copy(moloch_namepath_tmaxmin_ecm, str_replace_all(moloch_namepath_tmaxmin_ecm,pattern = "ecm", "gfs"),overwrite=T)
                                                       message("##################################################################\n usiamo ECM \n\n ####################################")
                                                       system(paste0("python3 ",script_dir,"send_mail_model_ecm.py"));
                                                       write(format(Sys.Date(),"%d-%m-%Y"),file=okfile);

}


