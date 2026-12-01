#!/usr/bin/env Rscript
# ==========================================================================================
# meteosalute_op_dir_mol01.r - CALCOLO IN R dei 72 NetCDF orari (chiamato da salute_elab.r).
# Input : AAAAMMGG12_mol01gfs.grb2 (+ .DAILYVARS) in lamma_models/workclimate2/
# Output: mol01gfs12_AAAAMMGGHH.nc in products23 (42 variabili, ora locale nel nome),
#         okfileprocedura.file a fine lavoro.
# Passi: attesa del GRIB, scelta del passo iniziale (ora legale), split del GRIB con cdo,
#        per ogni ora: posizione del sole, WBGT (Liljegren), MRT, PMV, UTCI, Steadman, rischio
#        caldo, perdita di produttivita', windchill, THI; scrittura del NetCDF.
# Alternativa piu' veloce: meteosalute_op_dir_mol01_py.r (salutepy).
# ==========================================================================================

# Versione corretta (_fix) di meteosalute_op_dir_mol01.r - modifiche marcate con "FIX":
#  - tempo valido UTC reale per wbgt.Liljegren (hour=TRUE), sunposition e tempo del NetCDF
#  - mrt_globe con diametro in metri (0.15 m come prima; richiede rBiometeo >= 0.4.2)
#  - THI con RH_fhg (prima partial matching di datafile$RH)
#  - opzione wbgt_shade_norad per il Tnwb all'ombra senza radiazione

##################################################################################################
## Load libraries
# librerie: lettura GRIB (terra), scrittura NetCDF (ncdf4), unita' (udunits2), indici (rBiometeo, HeatStress), parallelismo (future.apply), sole (suntools)
library(terra)
library(ncdf4)
library(udunits2)
library(rBiometeo)
library(HeatStress)
library("future.apply")
library(suntools)
library(stringr)

##################################################################################################
# directory declaring

# cartelle: modello (input), lavoro (output), script
model_dir="/home/salute/data/output/lamma_models/workclimate2/"
work_dir="/home/salute/data/output/products23/"
script_dir="/home/salute/wrf/scripts23/"

##################################################################################################
# file patterns


# pattern dei file del run delle 12 UTC (GFS e ECMWF)
model_pattern="12_mol01gfs.grb2$"
model_pattern_ecm="12_mol01ecm.grb2$"
model_pattern_tmaxmin="12_mol01gfs.grb2.DAILYVARS"
model_pattern_tmaxmin_ecm="12_mol01ecm.grb2.DAILYVARS"

##################################################################################################
# Waiting

# non usato (l'attesa e' gestita da SALUTE_WAIT_MAX_MIN)
Nminwait=30*1200

##################################################################################################
# Parametri della versione corretta (_fix)

# first_step / last_step (timestep estratti da cdo, 1 = analisi +0h del run delle 12 UTC) sono calcolati
# piu' avanti in base all'ora legale: 11 con CEST (UTC+2), 12 con CET (UTC+1). Vedi "ORA LEGALE".
globe_diam=0.15              # diametro (m) del globo per mrt_globe (150 mm, come i NetCDF operativi)
wbgt_shade_norad=FALSE       # TRUE: Tnwb all'ombra ricalcolato con radiazione nulla (raddoppia i tempi)

##################################################################################################
## Run in parallel on local computer

# future_lapply usa piu' processi R in parallelo
plan(multisession) # to work in parallel for future_apply

##################################################################################################
# set up directory and load auxillary files

source(paste0(script_dir,"wbgt_aux.r"))

source(paste0(script_dir,"salute_aux.r"))

##################################################################################################
# set up working directory 

setwd(work_dir)

# vettore (1 o 2) per evitare il bug di GrADS con una sola classe nella mappa
fillrkmoloch=readRDS(paste0(script_dir,"fillrkmoloch02.rds")) # length 358701 missing data vector modified to avoid grads bugs

##############################################################################################
# naming files in products23 

###############################################################################################################################
# ATTESA DEL GRIB: controllo ogni SALUTE_WAIT_STEP_MIN minuti (default 5) fino a SALUTE_WAIT_MAX_MIN minuti (default 180).
# Il GRIB e' considerato completo quando esiste e la sua dimensione non cambia per 1 minuto.
# Scaduto il tempo: mail con send_mail_nomodel.py e stop.

wait_max=as.numeric(Sys.getenv("SALUTE_WAIT_MAX_MIN",unset="180"))
wait_step=as.numeric(Sys.getenv("SALUTE_WAIT_STEP_MIN",unset="5"))

grib_ready=function() {
  f=list.files(path=model_dir,pattern=model_pattern,full.names=TRUE)[1]
  if (is.na(f)) return(NA)
  s1=file.size(f); Sys.sleep(60); s2=file.size(f)
  if (is.na(s1) || is.na(s2) || s1!=s2 || s2==0) return(NA)
  f
}

start=Sys.time()

repeat {
  moloch_namepath=grib_ready()
  if (!is.na(moloch_namepath)) break
  waited=as.numeric(difftime(Sys.time(),start,units="mins"))
  if (waited>=wait_max) {
    message(paste("GRIB non arrivato (o incompleto) dopo",round(waited),"minuti, alle",format(Sys.time(),"%Y-%m-%d %H:%M")))
    system(paste0("python3 ",script_dir,"send_mail_nomodel.py"))
    stop("Codice interrotto mancanza dati dal modello!")
  }
  message(paste("GRIB non ancora disponibile alle",format(Sys.time(),"%H:%M"),"- riprovo tra",wait_step,"minuti"))
  Sys.sleep(wait_step*60)
}

moloch_name=basename(moloch_namepath)
moloch_namepath_tmaxmin=list.files(path=model_dir,pattern=model_pattern_tmaxmin,full.names=T)[1]
moloch_name_tmaxmin=list.files(path=model_dir,pattern=model_pattern_tmaxmin)[1]

message(paste("GRIB trovato:",moloch_name,"dopo",round(as.numeric(difftime(Sys.time(),start,units="mins"))),"minuti\n"))



# data (AAAAMMGG) e run (AAAAMMGGHH) dal nome del GRIB
dateboldate=substr(moloch_name,1,8)
dateboldaterun=substr(moloch_name,1,10)

##################################################################################################################################
# ORA LEGALE: il primo file deve valere alle 00 locali (Europe/Rome) del giorno run+1.
# CEST (UTC+2): 00 locali = 22 UTC = timestep 11 ; CET (UTC+1): 00 locali = 23 UTC = timestep 12.
# L'offset e' fissato all'inizio del run e resta costante per le 72 ore.

start_local=as.POSIXct(paste(format(as.Date(dateboldate,format="%Y%m%d")+1,"%Y-%m-%d"),"00:00:00"),tz="Europe/Rome")
offset_h=as.numeric(format(start_local,"%z"))/100   # 1 (CET) o 2 (CEST)
if (!(offset_h %in% c(1,2))) stop(paste("Offset ora locale inatteso:",offset_h))
first_step=13-offset_h       # 11 d'estate, 12 d'inverno
last_step=first_step+71      # 72 timestep = 72 file orari

message(paste("Ora locale",format(start_local,"%Z"),"(UTC+",offset_h,") -> timestep",first_step,"/",last_step,"\n"))


##################################################################################################################################
# copy files in products23 


# copia GRIB e DAILYVARS nella cartella di lavoro
file.copy(moloch_namepath,moloch_name)
file.copy(moloch_namepath_tmaxmin,moloch_name_tmaxmin)

message(paste("Working on :",moloch_name,"and",moloch_name_tmaxmin,"in",getwd(),"!\n"))

#######################################################################################################################################################
#######################################################################################################################################################

##################################################################################################################################
# Starting procesures



# un file GRIB per ogni ora (moloch_000001.grb2 ...), dal passo first_step al last_step
cmdsplit=paste0('cdo -f grb2 -splitsel,1 -seltimestep,',first_step,'/',last_step,' ', moloch_name,' moloch_')

message(paste("working on :",moloch_name," divinding  in",getwd(),"!\n"))

message(paste("#######################################################################################\n"))



system(cmdsplit)

# rimuove i NetCDF del run precedente
file.remove(list.files(pattern=".nc"))
ls_files=list.files(pattern="moloch_")

# ordine delle variabili nel GRIB MOLOCH (posizionale!)
names_meteos=c("pmsl","N_atm","dswrf_sfc","lapr","T_fhg","TD_fhg","u_fhg","v_fhg","gust_sfc")


# CICLO SULLE 72 ORE: un NetCDF per ogni file orario
for ( i in seq_along(ls_files)) {
  
fname=ls_files[i]

# NB: il nome del file e' l'ora locale (Europe/Rome) del tempo valido: giorno run +1 alle 00 + (i-1) ore,
# grazie a first_step scelto in base all'ora legale (vedi ORA LEGALE).
posixtimefile=as.POSIXct(dateboldate,format="%Y%m%d",tz="GMT")+24*60*60+((i-1))*3600 # run 12 date model +1 
outfilename=paste0("mol01gfs12_",format(posixtimefile,"%Y%m%d%H"),".nc")


message(paste("Processing", outfilename , i, "..."))

########################################################################################################################################################
# read grib and naming variables


# lettura dei campi dell'ora: una colonna per variabile, una riga per pixel (358701)
grib_r=rast(fname)
datafile=as.data.frame(grib_r)
names(datafile)=names_meteos

########################################################################################################################################################
# retrieve coords informations from raster

# coordinate dei pixel (per il sole e per il NetCDF)
lon=unique(crds(grib_r)[,1])
lat=unique(crds(grib_r)[,2])
lonvect=crds(grib_r)[,1]
latvect=crds(grib_r)[,2]

#########################################################################################################################################################
# time definition for day

# FIX: tempo valido reale (UTC) dello step i: run delle 12 UTC + (first_step-1+i-1) ore.
# Prima si usava la data del run alle 00 UTC + (i-1) ore (+1 s), sbagliato di 22 ore,
# e nel tempo del NetCDF si sommavano (i-1) secondi invece di ore.
posixrun=as.POSIXct(dateboldaterun,format="%Y%m%d%H",tz="GMT")
posixtimefile=posixrun+(first_step-1+i-1)*3600

grib_time=try(terra::time(grib_r)[1],silent=TRUE)  # controllo con il tempo scritto nel GRIB, se disponibile
if (!inherits(grib_time,"try-error") && !is.na(grib_time) && abs(as.numeric(difftime(grib_time,posixtimefile,units="mins")))>1) {
  warning(paste("Tempo GRIB",format(grib_time,tz="GMT"),"diverso dal tempo calcolato",format(posixtimefile,tz="GMT")))
}

# tempo del NetCDF in ore dal 1992-01-01
timefile=ud.convert(as.numeric(posixtimefile),"seconds since 1970-1-1 00:00:00","hours since 1992-1-1 00:00:00")

idmoloch=as.list(1:nrow(datafile)) # index of vector


#########################################################################################################################################################
# variables definition

# posizione del sole per ogni pixel all'ora valida (elevazione, azimut, zenit)
sunposls=future_lapply(idmoloch,function(x) sunposition(posixtimefile,latvect[x],lonvect[x]))

sunpos=list(elevation=unlist(lapply(sunposls,function(x) x$elevation)),
            azimuth=unlist(lapply(sunposls,function(x) x$azimuth)),
            solarzen=unlist(lapply(sunposls,function(x) x$solarzen))) 

# Alternative computation of suns
# sunpos=suntools::solarpos(matrix(latvect,lonvect,ncol=2),posixtimefile)
# sunpos=as.data.frame(bb)
# names(sunpos)=c("azimuth","elevation")


# valori fissi: pressione 1013 hPa, albedo 0.3; vettori vuoti da riempire
plocal=rep(1013,length(datafile$N_atm))
albedo=rep(0.3,length(datafile$N_atm))
tglob=rep(NA,length(datafile$N_atm))
wbgtsha_var=rep(NA,length(datafile$N_atm))
wbgtsun_var=rep(NA,length(datafile$N_atm))



wind_speed=sqrt((datafile$u_fhg**2)+(datafile$v_fhg**2)) # velocita' a 10 m
wind_speed2m=reducewind(wind_speed) # velocita' a 2 m


datafile$RH_fhg=dewp2hurs(datafile$T_fhg,datafile$TD_fhg)   # calculate RH 

timeh=rep(posixtimefile,length(datafile$N_atm))

# WBGT di Liljegren per ogni pixel (parte piu' lenta del calcolo)
wbgt.outdoors.ls<-future_lapply(idmoloch,function(x) wbgt.Liljegren(datafile$T_fhg[x], 
                                                                    datafile$TD_fhg[x],  
                                                                    wind_speed2m[x], 
                                                                    datafile$dswrf_sfc[x],  
                                                                    dates=timeh[x],
                                                                    lon=lonvect[x],
                                                                    lat=latvect[x],
                                                                    hour=TRUE)) # FIX: zenit all'ora valida (prima sempre 12 UTC)



# indice di disagio di Thom
thi_index=rBiometeo::THI(datafile$T_fhg,datafile$RH_fhg)
tglob=unlist(lapply(wbgt.outdoors.ls,function(x) x$Tg))

# WBGT all'ombra = 0.7 Tnwb + 0.3 Ta (Tnwb con o senza radiazione, vedi wbgt_shade_norad)
if (wbgt_shade_norad) {
  # Tnwb all'ombra: stessa procedura con radiazione nulla
  wbgt.shade.ls<-future_lapply(idmoloch,function(x) wbgt.Liljegren(datafile$T_fhg[x],
                                                                   datafile$TD_fhg[x],
                                                                   wind_speed2m[x],
                                                                   0,
                                                                   dates=timeh[x],
                                                                   lon=lonvect[x],
                                                                   lat=latvect[x],
                                                                   hour=TRUE))
  wbgtsha_var=unlist(lapply(wbgt.shade.ls,function(x) x$Tnwb))*0.7+0.3*datafile$T_fhg
} else {
  wbgtsha_var=unlist(lapply(wbgt.outdoors.ls,function(x) x$Tnwb))*0.7+0.3*datafile$T_fhg
}
# WBGT al sole
wbgtsun_var=unlist(lapply(wbgt.outdoors.ls,function(x) x$data))

# FIX: la Tg di HeatStress e' calcolata per un globo da 0.05 m. Il vecchio biometeo.js voleva il diametro
# in mm (150 = 0.15 m, cosi' sono stati prodotti i NetCDF operativi); rBiometeo >= 0.4.2 lo vuole in metri.
MRT=mrt_globe(datafile$T_fhg,tglob,wind_speed2m,globe_diam)

# vettore di mancanti per le variabili non calcolate
missvar=rep(NA,length(datafile$N_atm))

#################################################################################################################################################
# variabili legate a indici di comfort

# metabolismo (W/m2) dipendente dalla temperatura, minimo 70
met_data=metabolism(datafile$T_fhg)/1.8
met_data=ifelse(met_data>58.1*1.1,met_data,70)   
    
# comfort ISO 7730: PMV all'ombra e isolamento del vestiario minimo/massimo
pmv_sha=PMV_ISO7730(datafile$T_fhg,datafile$RH_fhg,wind_speed,datafile$T_fhg,met_data,0,1.1)
clomin_var=clomin_7730(datafile$T_fhg,datafile$RH_fhg,wind_speed,datafile$T_fhg,met_data,0)
clomax_var=clomax_7730(datafile$T_fhg,datafile$RH_fhg,wind_speed,datafile$T_fhg,met_data,0)

# UTCI al sole (con MRT) e all'ombra (MRT = Ta), valori e classi
utci_var=utci(datafile$T_fhg,datafile$RH_fhg,wind_speed,MRT)
utci_shade_var=utci(datafile$T_fhg,datafile$RH_fhg,wind_speed,datafile$T_fhg)
utci_cla_var=utci_class(datafile$T_fhg,datafile$RH_fhg,wind_speed,MRT)
utci_shade_cla_var=utci_class(datafile$T_fhg,datafile$RH_fhg,wind_speed,datafile$T_fhg)

# temperatura apparente di Steadman al sole, all'ombra, indoor e classi
stosun_var=steadman_outdoor_sun(datafile$T_fhg,datafile$RH_fhg,wind_speed,datafile$dswrf_sfc,sunpos$elevation)
stosha_var=steadman_outdoor_shade(datafile$T_fhg,datafile$RH_fhg,wind_speed)
stoind_var=steadman_indoor(datafile$T_fhg,datafile$RH_fhg)
stosuncla_var=steadman_class(stosun_var)
stoshacla_var=steadman_class(stosha_var)
stosun_var[which(is.na(stosun_var))]=stosha_var[which(is.na(stosun_var))]

deficitsat_var=deficitsat(datafile$T_fhg,datafile$RH_fhg) # deficit di saturazione


# classi di rischio caldo da WBGT: soglia 23.5 (attivita' intensa) e 25.3 (moderata)
heat_risk_int_class=heat_risk_level(wbgtsun_var,cav=0,tresh=23.5)
heat_risk_nint_class=heat_risk_level(wbgtsun_var,cav=0,tresh=25.3)
heat_risksha_int_class=heat_risk_level(wbgtsha_var,cav=0,tresh=23.5)
heat_risksha_nint_class=heat_risk_level(wbgtsha_var,cav=0,tresh=25.3)

# forza alcuni pixel in classe 2 per evitare il bug GrADS della classe unica
heat_risk_int_class[which(fillrkmoloch==2)]=2 # prevent grads bugs of unique class
heat_risk_nint_class[which(fillrkmoloch==2)]=2 # prevent grads bugs of unique class
heat_risksha_int_class[which(fillrkmoloch==2)]=2 # prevent grads bugs of unique class
heat_risksha_nint_class[which(fillrkmoloch==2)]=2 # prevent grads bugs of unique class

# perdita di produttivita' (%) al sole e all'ombra
lostproductivity=lost_productivity(wbgtsun_var)
lostproductivityshade=lost_productivity(wbgtsha_var)

################################################################################################
# new functions for work productivity losses

wbgtTIWTLsha=mean_wbgtTI_WTL(wbgtsha_var) # Temperature-Induced Work Time Loss ( % of time) 
wbgtTWTLsha=mean_wbgtWTL(wbgtsha_var) #  Total Work Time Loss ( H hours) 
wbgtTIWTLsun=mean_wbgtTI_WTL(wbgtsun_var) # Temperature-Induced Work Time Loss ( % of time) 
wbgtTWTLsun=mean_wbgtWTL(wbgtsun_var) #  Total Work Time Loss ( H hours) 
airTIWTL=mean_airTI_WTL(datafile$T_fhg) # Temperature-Induced Work Time Loss (% of time) 
airTWTL=mean_airTWTL(datafile$T_fhg) #Total Work Time Loss ( H hours) 

####################################################################################################


# windchill (solo sotto 10 C), classi e tempo di congelamento
windchill_var=windchill(datafile$T_fhg,wind_speed2m)
windchill_var=ifelse(windchill_var>10,-999.9,windchill_var)
windchill_cla_var=windchill_class_wk(windchill_var)
windchill_cla_var=ifelse(windchill_cla_var>5.1,-999.9,windchill_cla_var)

frostime_var=frostime(datafile$T_fhg,wind_speed2m)

# frostime_var=ifelse(frostime_var>60,60,frostime_var)

if (length(which(windchill_cla_var>1))<2) {windchill_cla_var=fillrkmoloch} # prevent grads bugs of unique class

#############################################################################################################
# Nedtcdf creation

##############################################################################################
# Define meteosalute dimensions

# dimensioni del NetCDF: tempo (record), longitudine, latitudine
timedim <- ncdim_def("record","hours since 1992-1-1 00:00:00",as.double(timefile),unlim=T)
londim <- ncdim_def("longitude","degrees_east",as.double(lon)) 
latdim <- ncdim_def("latitude","degrees_north",as.double(lat)) 

##############################################################################################
# Define meteosalute variables

# valore dei dati mancanti nel NetCDF
fillvalue <- -999.9

time_def=ncvar_def("time","hours since 1992-01-01 00:00:00 UTC",timedim, missval=NULL, prec="float")
lat_def=ncvar_def("lat","degrees_north",latdim,longname="latitude",missval=NULL, prec="float")
lon_def=ncvar_def("lon","degrees_east",londim,longname="longitude",missval=NULL, prec="float")

# topo_def=ncvar_def("topo","degC",list(londim,latdim),missval=fillvalue, prec="float")

ta2m_def=ncvar_def("ta2m","degC",list(londim,latdim,timedim),missval=fillvalue, prec="float")
urel_def=ncvar_def("urel","%",list(londim,latdim,timedim),missval=fillvalue, prec="float")
v10m_def=ncvar_def("v10m","m/s",list(londim,latdim,timedim),missval=fillvalue, prec="float")
gust_def=ncvar_def("gust","m/s",list(londim,latdim,timedim),missval=fillvalue, prec="float")
pmsl_def=ncvar_def("pmsl","hPa",list(londim,latdim,timedim),missval=fillvalue, prec="float")
pvap_def=ncvar_def("pvap","hPa",list(londim,latdim,timedim),missval=fillvalue, prec="float")
defsat_def=ncvar_def("defsat","hPa",list(londim,latdim,timedim),missval=fillvalue, prec="float")
prec_def=ncvar_def("prec","mm",list(londim,latdim,timedim),missval=fillvalue, prec="float")
csky_def=ncvar_def("csky","dimensionless",list(londim,latdim,timedim),missval=fillvalue, prec="float")
pmvsha_def=ncvar_def("pmvsha","dimensionless",list(londim,latdim,timedim),missval=fillvalue, prec="float")
clomin_def=ncvar_def("clomin","dimensionless",list(londim,latdim,timedim),missval=fillvalue, prec="float")
clomax_def=ncvar_def("clomax","dimensionless",list(londim,latdim,timedim),missval=fillvalue, prec="float")
utci_def=ncvar_def("utci","degC",list(londim,latdim,timedim),missval=fillvalue, prec="float")
thi_def=ncvar_def("thi","degC",list(londim,latdim,timedim),missval=fillvalue, prec="float")
lapr_def=ncvar_def("lapr","dimensionless",list(londim,latdim,timedim),missval=fillvalue, prec="float")

#########################################################################################?
# replacing tapp & bencla

utci_shade_def=ncvar_def("utcisha","degC",list(londim,latdim,timedim),missval=fillvalue, prec="float")
utci_shade_cla_def=ncvar_def("utciclasha","dimensionless",list(londim,latdim,timedim),missval=fillvalue, prec="float")

#########################################################################################

stosun_def=ncvar_def("stosun","degC",list(londim,latdim,timedim),missval=fillvalue, prec="float")
stosha_def=ncvar_def("stosha","degC",list(londim,latdim,timedim),missval=fillvalue, prec="float")
stoind_def=ncvar_def("stoind","degC",list(londim,latdim,timedim),missval=fillvalue, prec="float")
temprad_def=ncvar_def("temprad","degC",list(londim,latdim,timedim),missval=fillvalue, prec="float")
rcorte_def=ncvar_def("rcorte","W m-2",list(londim,latdim,timedim),missval=fillvalue, prec="float")
stosuncla_def=ncvar_def("stosuncla","dimensionless",list(londim,latdim,timedim),missval=fillvalue, prec="float")
stoshacla_def=ncvar_def("stoshacla","dimensionless",list(londim,latdim,timedim),missval=fillvalue, prec="float")
utcicla_def=ncvar_def("utcicla","dimensionless",list(londim,latdim,timedim),missval=fillvalue, prec="float")
wbgtsha_def=ncvar_def("wbgtsha","degC",list(londim,latdim,timedim),missval=fillvalue, prec="float")
wbgtsun_def=ncvar_def("wbgtsun","degC",list(londim,latdim,timedim),missval=fillvalue, prec="float")
windchill_def=ncvar_def("windchill","degC",list(londim,latdim,timedim),missval=fillvalue, prec="float")
windchill_cla_def=ncvar_def("windcla","dimensionless",list(londim,latdim,timedim),missval=fillvalue, prec="float")
frostime_def=ncvar_def("frostime","minutes",list(londim,latdim,timedim),missval=fillvalue, prec="float")

#########################################################################################

tglob_def=ncvar_def("tglob","degC",list(londim,latdim,timedim),missval=fillvalue, prec="float")

lossproductivity_def=ncvar_def("lprod","perc",list(londim,latdim,timedim),missval=fillvalue, prec="float")
lossproductivityshade_def=ncvar_def("lprodsha","perc",list(londim,latdim,timedim),missval=fillvalue, prec="float")

wbgtTIWTLsha_def=ncvar_def("wbgttiwtlsha","perc",list(londim,latdim,timedim),missval=fillvalue, prec="float") # fillvalue <- -999.9
wbgtTWTLsha_def=ncvar_def("wbgttwtlsha","hours",list(londim,latdim,timedim),missval=fillvalue, prec="float")
wbgtTIWTLsun_def=ncvar_def("wbgttiwtlsun","perc",list(londim,latdim,timedim),missval=fillvalue, prec="float")
wbgtTWTLsun_def=ncvar_def("wbgttwtlsun","hours",list(londim,latdim,timedim),missval=fillvalue, prec="float")
airTIWTL_def=ncvar_def("airtiwtl","perc",list(londim,latdim,timedim),missval=fillvalue, prec="float")
airTWTL_def=ncvar_def("airtwtl","hours",list(londim,latdim,timedim),missval=fillvalue, prec="float")

riskindexclass_int_def=ncvar_def("rkcla_int","class",list(londim,latdim,timedim),missval=fillvalue, prec="float")
riskindexclass_nint_def=ncvar_def("rkcla_nint","class",list(londim,latdim,timedim),missval=fillvalue, prec="float")

riskindexshadeclass_int_def=ncvar_def("rkshacla_int","class",list(londim,latdim,timedim),missval=fillvalue, prec="float")
riskindexshadeclass_nint_def=ncvar_def("rkshacla_nint","class",list(londim,latdim,timedim),missval=fillvalue, prec="float")

################################################################################################################

                   # creazione del NetCDF e scrittura delle 42 variabili
                   ncout <- nc_create(outfilename,list(ta2m_def,
                                                       urel_def,
                                                       v10m_def,
                                                       gust_def,
                                                       pmsl_def,
                                                       pvap_def,
                                                       defsat_def,
                                                       csky_def,
                                                       pmvsha_def,
                                                       clomin_def,
                                                       clomax_def,
                                                       utci_def,
                                                       utci_shade_def,
                                                       utci_shade_cla_def,
                                                       stosun_def,
                                                       stosha_def,
                                                       stoind_def,
                                                       temprad_def,
                                                       rcorte_def,
                                                       stosuncla_def,
                                                       stoshacla_def,
                                                       utcicla_def,
                                                       wbgtsha_def,
                                                       wbgtsun_def,
                                                       tglob_def,
                                                       riskindexclass_int_def,
                                                       riskindexclass_nint_def,
                                                       riskindexshadeclass_int_def,
                                                       riskindexshadeclass_nint_def,
                                                       lossproductivityshade_def,                                                       
                                                       lossproductivity_def,
                                                       wbgtTIWTLsha_def,
                                                       wbgtTWTLsha_def,
                                                       wbgtTIWTLsun_def,
                                                       wbgtTWTLsun_def,
                                                       airTIWTL_def,
                                                       airTWTL_def,
                                                       windchill_def,
                                                       windchill_cla_def,
                                                       frostime_def,
                                                       thi_def,
                                                       lapr_def),
                                                       force_v4=T)
 


################################################################################################################
# Put variables

ncvar_put(ncout,ta2m_def,datafile$T_fhg)
ncvar_put(ncout,urel_def,datafile$RH_fhg)
ncvar_put(ncout,v10m_def,wind_speed)
ncvar_put(ncout,gust_def,datafile$gust_sfc)
ncvar_put(ncout,pvap_def,pvap(datafile$T_fhg,datafile$RH_fhg))
ncvar_put(ncout,defsat_def,deficitsat_var)
ncvar_put(ncout,csky_def,datafile$N_atm)
ncvar_put(ncout,pmvsha_def,pmv_sha)
ncvar_put(ncout,clomin_def,clomin_var)
ncvar_put(ncout,clomax_def,clomax_var)
ncvar_put(ncout,utci_def,utci_var)
ncvar_put(ncout,utcicla_def,utci_cla_var)
ncvar_put(ncout,utci_shade_def,utci_shade_var)
ncvar_put(ncout,utci_shade_cla_def,utci_shade_cla_var)
ncvar_put(ncout,stosun_def,stosun_var)
ncvar_put(ncout,stosha_def,stosha_var)
ncvar_put(ncout,stoind_def,stoind_var)
ncvar_put(ncout,temprad_def,MRT)
ncvar_put(ncout,rcorte_def,datafile$dswrf_sfc)
ncvar_put(ncout,stosuncla_def,stosuncla_var)
ncvar_put(ncout,stoshacla_def,stoshacla_var)
ncvar_put(ncout,wbgtsha_def,wbgtsha_var)
ncvar_put(ncout,wbgtsun_def,wbgtsun_var)
ncvar_put(ncout,tglob_def,tglob)
ncvar_put(ncout,riskindexclass_int_def,heat_risk_int_class)
ncvar_put(ncout,riskindexclass_nint_def,heat_risk_nint_class)
ncvar_put(ncout,riskindexshadeclass_int_def,heat_risksha_int_class)
ncvar_put(ncout,riskindexshadeclass_nint_def,heat_risksha_nint_class)
ncvar_put(ncout,lossproductivityshade_def,lostproductivityshade)
ncvar_put(ncout,lossproductivity_def,lostproductivity)
ncvar_put(ncout,wbgtTIWTLsha_def,wbgtTIWTLsha)
ncvar_put(ncout,wbgtTWTLsha_def,wbgtTWTLsha)
ncvar_put(ncout,wbgtTIWTLsun_def,wbgtTIWTLsun)
ncvar_put(ncout,wbgtTWTLsun_def,wbgtTWTLsun)
ncvar_put(ncout,airTIWTL_def,airTIWTL)
ncvar_put(ncout,airTWTL_def,airTWTL)
ncvar_put(ncout,windchill_def,windchill_var)
ncvar_put(ncout,windchill_cla_def,windchill_cla_var)
ncvar_put(ncout,frostime_def,frostime_var)
ncvar_put(ncout,thi_def,thi_index)
ncvar_put(ncout,pmsl_def,datafile$pmsl/100)
ncvar_put(ncout,lapr_def,datafile$lapr)

################################################################################################################
# close file metesalute
nc_sync(ncout)

nc_close(ncout)
# chiusura del file dell'ora

################################################################################################################
# close loop

message("...done!\n")

}

################################################################################################################
# remove files

# rimuove i GRIB orari temporanei
file.remove(ls_files)

################################################################################################################

# SEGNALE di fine: letto da salute_procedura_fast.R
cat("ok",file="okfileprocedura.file")
