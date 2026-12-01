#!/usr/bin/env Rscript
# ==========================================================================================
# estrai_dati_modelli.r - PASSO 7: ESTRAZIONE dei dati del modello sulle stazioni.
# Per ogni GRIB (run 00 e 12) nella cartella del modello lancia extract_samples_simple.R,
# che salva un .data.rds in dir_archive_extract; poi cancella i GRIB elaborati.
# ==========================================================================================


################################################################################################
# Reading useful functions and vars

library(openxlsx)
library(dplyr)
library(HeatStress)
library(rBiometeo)
library(terra)


##########################################################################################
# define paths && wkdir

source("/home/salute/wrf/scripts23/plot_aux23.r")

###############################################################################################

setwd(scriptdir)

#################################################################################################
# listing files in extraction  directories

# dir_archive_extract="/DISCO4TB/archivi/archivi_moloch_dati/extract_archive/"
# model_dir="/home/salute/data/output/lamma_models/workclimate2/"


# GRIB dei run 12 e 00 presenti nella cartella del modello
filesFmol12n=list.files(path=model_dir,pattern="^2.*12_mol01gfs.grb2$",recursive = F,full.names = F)
filesFmol00n=list.files(path=model_dir,pattern="^2.*00_mol01gfs.grb2$",recursive = F,full.names = F)


# in 
templistfilesFmol12n=paste0(model_dir,filesFmol12n)
templistfilesFmol00n=paste0(model_dir,filesFmol00n)

# out

# nomi dei file di uscita in archivio
templistfilesNFmol12n=paste0(dir_archive_extract,filesFmol12n)
templistfilesNFmol00n=paste0(dir_archive_extract,filesFmol00n)


###################################################################################################################################################
# resamples

# run 00: ore 1-48 ; run 12: ore 13-61
if ( length(filesFmol00n)>0) {

for ( i in seq_along(templistfilesFmol00n)) 

  {     message(paste("Rscript extract_samples_simple.R", templistfilesFmol00n[i],templistfilesNFmol00n[i],1,48,"MOLOCH02_GFS_00","\n"))  
        system(paste("Rscript extract_samples_simple.R", templistfilesFmol00n[i],templistfilesNFmol00n[i],1,48,"MOLOCH02_GFS_00"))
        Sys.sleep(1)
  }


}



if ( length(filesFmol12n)>0) {
for ( i in seq_along(templistfilesFmol12n)) 

  {      message(paste("Rscript extract_samples_simple.R", templistfilesFmol12n[i],templistfilesNFmol12n[i],13,61,"MOLOCH02_GFS_12","\n"))
         system(paste("Rscript extract_samples_simple.R", templistfilesFmol12n[i],templistfilesNFmol12n[i],13,61,"MOLOCH02_GFS_12"))
         Sys.sleep(1)
  }

}


#####################################################################################################

# cancella i GRIB gia' estratti
if ( length(templistfilesFmol00n)>0) {file.remove(templistfilesFmol00n)}

if ( length(templistfilesFmol12n)>0) {file.remove(templistfilesFmol12n)}


