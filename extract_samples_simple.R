#!/usr/bin/env Rscript
# ==========================================================================================
# extract_samples_simple.R - ESTRAZIONE DI UN GRIB sulle stazioni (chiamato da estrai_dati_modelli.r).
# Argomenti: GRIB, file di uscita (senza estensione), prima ora, ultima ora, nome del modello.
# Per ogni stazione di location/wk_staz_obs_61.rds estrae T, Td, u, v, nuvolosita', radiazione
# e calcola umidita' relativa e velocita' del vento. Output: <file>.data.rds
# ==========================================================================================

##########################################################################################
# define args

args = commandArgs(trailingOnly=TRUE)

################################################################################
# load libraries
################################################################################



library(HeatStress) # devtools::install_github("anacv/HeatStress")
library(rBiometeo)  # devtools::install_github("alfcrisci/rBiometeo")
library(lubridate)
library(terra)

###########################################################################################################
# vettoriale

# stazioni: coordinate, nome, quota
stations=terra::unwrap(readRDS("location/wk_staz_obs_61.rds"))
stations=data.frame(terra::crds(stations),as.data.frame(stations))
names(stations)=c("lon","lat","nome","elev")
stazioni=sort(stations$nome)
cat("\014")
###########################################################################################################

# argomenti
filegrb=args[1]
fileout=paste0(args[2],".data.rds")
intervalini=args[3]
intervalfin=args[4]
model=args[5]
l_interval=length(intervalini:intervalfin)

###########################################################################################################
mol_grbfile=rast(filegrb)

message("Fatto...")


# variabili cercate per nome nel GRIB
vars=c("Temperature","Dew point temperature","u-component of wind","v-component of wind","Total cloud cover","Downward short-wave radiation")
vars_name=c("stazione","lon","lat","Data","hour","X2t","X2d","X10u","X10v","clct","dswrf")

ls_ex=list()

# CICLO SULLE STAZIONI: valori del punto per le ore richieste
for ( i in 1:nrow(stations))  {
  
temp_staz_all=terra::extract(mol_grbfile,stations[i,1:2])

ls_vars=list()

for ( j in 1:length(vars)) {
  ls_vars[[j]]=as.numeric(temp_staz_all[grep(vars[j],names(temp_staz_all))[intervalini:intervalfin]])
  
}

var_df=do.call("cbind",ls_vars)
data_list_df=data.frame(rep(stations$nome[i],l_interval),rep(stations[i,1],l_interval),rep(stations[i,2],l_interval),format(time(mol_grbfile)[intervalini:intervalfin],"%Y-%m-%d"),format(time(mol_grbfile)[intervalini:intervalfin],"%H"),var_df)
names(data_list_df)=vars_name
data_list_df$dayindex=data_list_df$Data
levels(data_list_df$dayindex)=1:length(levels(data_list_df$dayindex))
data_list_df$dayindex=as.character(data_list_df$dayindex)
data_list_df$Data=as.character(data_list_df$Data)
data_list_df$hour=as.character(data_list_df$hour)
# umidita' relativa da T e Td (in K -> C) e velocita' del vento
data_list_df$RH=dewp2hurs(data_list_df$'X2t'-273.16, data_list_df$'X2d'-273.16)
data_list_df$wind_speed=sqrt(data_list_df$'X10u'**2+data_list_df$'X10v'**2)
data_list_df$model=model
ls_ex[[i]]=data_list_df
}

res=do.call("rbind",ls_ex)



# salvataggio di tutte le stazioni
saveRDS(res,fileout)


message(paste(filegrb),"  in  ",fileout)
message("!\n")
