# ==========================================================================================
# crea_matrici.r - PASSO 5: MATRICI CSV per il sito (ZONAWKCLIMATE2) e per Poste.
# Una riga per pixel MOLOCH (358701): ID, X, Y, Z (quota), P (terra/mare), poi una colonna
# per ogni ora (72) o per ogni giorno. Archivia anche una copia datata.
# Usa i file giornalieri day_AAAA-MM-GG.nc in archivio (10 giorni passati e 3 di previsione).
# ==========================================================================================

library(raster)
library(ncdf4)
library(ClimateOperators)
library(RCurl)
library(terra)
##########################################################################################################
# imagematrix moloch 02

#dimensions  : 551, 651, 1  (nrow, ncol, nlyr)
#resolution  : 0.02, 0.02  (x, y)
#extent      : 5.99, 19.01, 36.49, 47.51  (xmin, xmax, ymin, ymax)


# numero di pixel della griglia MOLOCH 0.02 gradi
pixelnumber_mol01=358701

##########################################################################################################

# arrotonda le colonne numeriche di un data.frame
round_df <- function(df, digits) {
  nums <- vapply(df, is.numeric, FUN.VALUE = logical(1))

  df[,nums] <- round(df[,nums], digits = digits)

  (df)
}

# massimo giornaliero del WBGT al sole da un file day_ (-999 se il file manca)
estrai_acclimdays=function(x) {
  if ( file.exists(x)==FALSE) { return(rep(-999,358701))}
  system(paste("cdo -selvar,wbgtsun -daymax",x,"temp_acclimdays.nc"));
  res=getValues(raster("temp_acclimdays.nc"))
  res=round(res,1) 
  file.remove("temp_acclimdays.nc")
  return(res)
}

# valori orari (24 colonne) di una variabile da un file day_ (-999 se il file manca)
estrai_param=function(x,par="wbgtsun") {
  if ( file.exists(x)==FALSE) { return(rep(-999,358701))}
  system(paste0("cdo -selvar,",par," ",x," temp_par.nc"));
  res=as.data.frame(brick("temp_par.nc"))
  res=round(res,1)  
  file.remove("temp_par.nc")
  return(res)
}


##########################################################################################################?
# paths & dirs

source("/home/salute/wrf/scripts23/plot_aux23.r")

setwd(scriptdir)

# maschera terra/mare dei pixel
landmask=readRDS("landmask_data.rds")

############################################################################################################
# data modello 12 quindi ieri

# data del run dal nome del GRIB
mol01_name=list.files(path=work_dir,pattern="12_mol01gfs.*.grb2$")[1]
model_date=as.Date(mol01_name,format="%Y%m%d12_mol01gfs.grb2")

# etichette delle 72 ore (ora locale) per le colonne delle matrici orarie
time_ls=list()
j=1
for ( i in 0:71) {
  temp=as.POSIXct(model_date+1,format="%Y%m%d")+3600*(i)

  time_ls[[j]]=format(temp,format="%Y-%m-%d %H:%M")
  j=j+1
}

time_models=unlist(time_ls)
############################################################################################################

file.remove(list.files(path=dir_out,pattern="csv"))  

############################################################################################################


# file dei 10 giorni passati (acclimatazione) e dei giorni di previsione
pp_dates=paste0("day_",as.character(seq.Date(model_date-9,model_date,1)),".nc")
ff_dates_prev=paste0("day_",as.character(seq.Date(model_date+1,model_date+3,1)),".nc")
pp_dates_nam=paste0("day_",as.character(seq.Date(model_date-9,model_date,1)))
ff_dates_nam=paste0("day_",as.character(seq.Date(model_date+1,model_date+3,1)))
ff_dates_max_nam=paste0("day_",as.character(seq.Date(model_date+1,model_date+5,1)))

############################################################################################
setwd(dir_archive)

message("Controllo previsioni archiviate ultimi 10 gg\n")


# giorni mancanti in archivio: sostituiti con l'ultimo disponibile
missing_files=pp_dates[which(sapply(pp_dates,FUN=function(x) file.exists(x))==F)] 
message("Missing files in archive...\n")
message(paste(missing_files," "))
message("fatto!\n")

ready_files_archive=pp_dates[which(sapply(pp_dates,FUN=function(x) file.exists(x))==T)] 
message("Ready files in archive...\n")
message(paste(ready_files_archive," "))
message("\n")

if( length(missing_files)>0) {sapply(missing_files,FUN=function(x) file.copy(tail(ready_files_archive,1),x))}


############################################################################################

message("Controllo previsioni archiviate\n")

ready_for_files=ff_dates_prev[which(sapply(ff_dates_prev,FUN=function(x) file.exists(x))==T)] 
message("Ready forecast files in archive...\n")
message(paste(ready_for_files," "))
message("\n")

# if( length(ready_for_files)!=3) {stop("Non ci sono previsioni.")}

############################################################################################
# coordinate

# coordinate e quota dei pixel
geoXYZmol01=read.csv(paste0(dir_out,"geo/XYZ_mol02.csv"))

###################################################################################################################

setwd(dir_products)


# MATRICE delle massime dei 5 giorni (moloch02_tmax_latest.csv)
tmaxmol=list.files(pattern="mol01_daymax_12_")[1]

if ( !is.na(tmaxmol)) {
                       moltmax=data.frame(ID=1:nrow(geoXYZmol01),geoXYZmol01,landmask,round_df(as.data.frame(brick(tmaxmol)),1))
                       names(moltmax)=c("ID","X","Y","Z","P",ff_dates_max_nam)
                       write.csv(moltmax,paste0(dir_out,"moloch02_tmax_latest.csv"),row.names=F)

                        #############
                        # archiving

                        file_max_archive=gsub("_latest.csv", paste0("_",model_date,".csv"),"moloch02_tmax_latest.csv")
                        write.csv(moltmax,paste0(dir_archive_current_forecast,file_max_archive),row.names=F)
}

###################################################################################################################

setwd(dir_archive)

# MATRICE di acclimatazione: WBGT massimo dei 10 giorni passati
acclim_data=lapply(pp_dates,function(x) estrai_acclimdays(x))
acclim_data_df=data.frame(ID=1:nrow(geoXYZmol01),geoXYZmol01,landmask,do.call("cbind",acclim_data))
names(acclim_data_df)=c("ID",c("X","Y","Z","P"),pp_dates_nam)
write.csv( acclim_data_df,paste0(dir_out,"acclim_data_latest.csv"),row.names=F)
rm(acclim_data_df)
rm(acclim_data)

message(ff_dates_prev)


# MATRICI orarie dei 3 giorni di previsione (WBGT, rischio, UTCI, windchill)
wbgtsun_data=lapply(ff_dates_prev,function(x) estrai_param(x,"wbgtsun"))
wbgtsun_df=data.frame(ID=1:nrow(geoXYZmol01),geoXYZmol01,landmask,do.call("cbind",wbgtsun_data))

message(length(wbgtsun_df))


rkcla_int_data=lapply(ff_dates_prev,function(x) estrai_param(x,"rkcla_int"))
rkcla_int_df=data.frame(ID=1:nrow(geoXYZmol01),geoXYZmol01,landmask,do.call("cbind",rkcla_int_data))


rkcla_nint_data=lapply(ff_dates_prev,function(x) estrai_param(x,"rkcla_nint"))
rkcla_nint_df=data.frame(ID=1:nrow(geoXYZmol01),geoXYZmol01,landmask,do.call("cbind",rkcla_nint_data))




wbgtsha_data=lapply(ff_dates_prev,function(x) estrai_param(x,"wbgtsha"))
wbgtsha_df=data.frame(ID=1:nrow(geoXYZmol01),geoXYZmol01,landmask,do.call("cbind",wbgtsha_data))

message(length(wbgtsha_df))


utci_data=lapply(ff_dates_prev,function(x) estrai_param(x,"utci"))
utci_df=data.frame(ID=1:nrow(geoXYZmol01),geoXYZmol01,landmask,do.call("cbind",utci_data))

message(length(utci_df))


utcisha_data=lapply(ff_dates_prev,function(x) estrai_param(x,"utcisha"))
utcisha_df=data.frame(ID=1:nrow(geoXYZmol01),geoXYZmol01,landmask,do.call("cbind",utcisha_data))

message(length(utcisha_df))

windchill_data=lapply(ff_dates_prev,function(x) estrai_param(x,"windchill"))
windchill_df=data.frame(ID=1:nrow(geoXYZmol01),geoXYZmol01,landmask,do.call("cbind",windchill_data))

message(length(windchill_df))



###################################################################################################################
# write


# SCRITTURA delle matrici orarie *_latest.csv
message("fatto adattamento !\n")

names(wbgtsun_df)=c("ID",c("X","Y","Z","P"),time_models)
write.csv(wbgtsun_df,paste0(dir_out,"wbgtsun_latest.csv"),row.names=F)

message("fatto wbgtsun !\n")

names(wbgtsha_df)=c("ID",c("X","Y","Z","P"),time_models)
write.csv(wbgtsha_df,paste0(dir_out,"wbgtsha_latest.csv"),row.names=F)

message("fatto wbgtsha !\n")


names(utci_df)=c("ID",c("X","Y","Z","P"),time_models)
write.csv(utci_df,paste0(dir_out,"utci_latest.csv"),row.names=F)

message("fatto utci !\n")


names(utcisha_df)=c("ID",c("X","Y","Z","P"),time_models)
write.csv(utcisha_df,paste0(dir_out,"utcisha_latest.csv"),row.names=F)

message("fatto utcisha !\n")

message("Inizio a lavorare su poste ....\n")
# dim(wbgtsha_df)  358701     77

# POSTE: livelli di rischio caldo (soglia WBGT 25.3) all'ombra e al sole
dataposte_risk_sha=apply(wbgtsha_df[,6:77],2,function(x) rBiometeo::heat_risk_level(x, 0, tresh=25.3)-1)
dataposte_risk_sha_df=data.frame(wbgtsha_df[,1:5],dataposte_risk_sha)

dataposte_risk_sun=apply(wbgtsun_df[,6:77],2,function(x) rBiometeo::heat_risk_level(x, 0, tresh=25.3)-1)
dataposte_risk_sun_df=data.frame(wbgtsun_df[,1:5],dataposte_risk_sun)

write.csv(dataposte_risk_sha_df,paste0("/home/salute/data/POSTE_RISK/","hrisksha_latest.csv"),row.names=F)
write.csv(dataposte_risk_sun_df,paste0("/home/salute/data/POSTE_RISK/","hrisksun_latest.csv"),row.names=F)

message("Fatto!\n")

#############
# archiving

file_risk_archive=gsub("_latest.csv", paste0("_",model_date,".csv"),"hrisksha_latest.csv")
write.csv(dataposte_risk_sha_df,paste0(dir_archive_current_forecast,file_risk_archive),row.names=F)

write(gsub("-","",as.character(model_date+1)),"/home/salute/data/POSTE_RISK/date_latest.txt")

message("fatto heat risk level poste !\n")


names(windchill_df)=c("ID",c("X","Y","Z","P"),time_models)
write.csv(windchill_df,paste0(dir_out,"windchill_latest.csv"),row.names=F)

message("fatto windchill !\n")

names(rkcla_int_df)=c("ID",c("X","Y","Z","P"),time_models)
write.csv(rkcla_int_df,paste0(dir_out,"rkcla_int_latest.csv"),row.names=F)

message("fatto rkcla_int !\n")

names(rkcla_nint_df)=c("ID",c("X","Y","Z","P"),time_models)
write.csv(rkcla_nint_df,paste0(dir_out,"rkcla_nint_latest.csv"),row.names=F)

message("fatto rkcla_nint !\n")

###################################################################################################################

setwd(dir_out)

# data del primo giorno di previsione, letta dal sito
write(gsub("-","",as.character(model_date+1)),"date_latest.txt")


#for ( i in 0:71) {
#  temp=as.POSIXct(model_date+1,format="%Y%m%d")+3600*(i)
#  write(format(temp,format="%Y-%m-%d %H:%M"),"mat_times_models_latest.csv",append =TRUE)
#}

# elenco delle 10 date di acclimatazione
pp_dates=as.character(seq.Date(model_date-9,model_date,1))

for ( i in 1:length(pp_dates)) {
   write(pp_dates[i],"mat_date_acclim_latest.csv",append =TRUE)
}

setwd(dir_products)



###################################################################################################################
