#!/usr/bin/env Rscript
##################################################################################################
# meteosalute_op_dir_mol01_py.r
#
# Stessa funzione di meteosalute_op_dir_mol01.r (NetCDF orari meteosalute da GRIB2 MOLOCH), ma
# il calcolo degli indici e' fatto in Python da salutepy (salutepy.pipeline.meteosalute_nc),
# vettoriale su tutta la griglia invece che pixel per pixel.
#
# Restano in R: ricerca e copia del GRIB, scelta del passo iniziale secondo l'ora legale,
# controllo dei file prodotti e okfileprocedura.file (letto da salute_procedura.R).
#
# Modalita' --time-mode valid = correzioni gia' in produzione nella versione _fix:
# tempo valido UTC reale (sole, WBGT hour=TRUE, tempo del NetCDF), globo 0.15 m, THI con RH_fhg.
#
# Variabili d'ambiente (facoltative):
#   SALUTEPY_PYTHON  interprete Python con salutepy installato (default: python3)
#   SALUTE_NCORES    numero di thread/processi per il calcolo (default: core disponibili - 1)
##################################################################################################

library(parallel)

##################################################################################################
# directory e pattern (come meteosalute_op_dir_mol01.r)

model_dir="/home/salute/data/output/lamma_models/workclimate2/"
work_dir="/home/salute/data/output/products23/"
script_dir="/home/salute/wrf/scripts23/"

model_pattern="12_mol01gfs.grb2$"
model_pattern_tmaxmin="12_mol01gfs.grb2.DAILYVARS"

python_bin=Sys.getenv("SALUTEPY_PYTHON",unset="python3")
ncores=as.integer(Sys.getenv("SALUTE_NCORES",unset=max(1,detectCores()-1)))
n_files=72

##################################################################################################

setwd(work_dir)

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

dateboldate=substr(moloch_name,1,8)
dateboldaterun=substr(moloch_name,1,10)

##################################################################################################
# ORA LEGALE (come meteosalute_op_dir_mol01.r): il primo file vale alle 00 locali del giorno run+1.
# CEST (UTC+2) -> passo 11 (22 UTC) ; CET (UTC+1) -> passo 12 (23 UTC). Offset fisso per tutto il run.

start_local=as.POSIXct(paste(format(as.Date(dateboldate,format="%Y%m%d")+1,"%Y-%m-%d"),"00:00:00"),tz="Europe/Rome")
offset_h=as.numeric(format(start_local,"%z"))/100
if (!(offset_h %in% c(1,2))) stop(paste("Offset ora locale inatteso:",offset_h))
first_step=13-offset_h

message(paste("Ora locale",format(start_local,"%Z"),"(UTC+",offset_h,") -> passo iniziale",first_step,"\n"))

##################################################################################################
# copia dei GRIB in products23 (il DAILYVARS serve a salute_elab.r)

file.copy(moloch_namepath,moloch_name,overwrite=TRUE)
file.copy(moloch_namepath_tmaxmin,moloch_name_tmaxmin,overwrite=TRUE)

invisible(file.remove(list.files(pattern="\\.nc$")))   # NetCDF di run precedenti

##################################################################################################
# calcolo dei NetCDF con salutepy

cmd=paste(python_bin,"-m salutepy.pipeline.meteosalute_nc",shQuote(moloch_name),
          "-d",shQuote(work_dir),
          "--time-mode valid",
          "--first-step",first_step,
          "-n",n_files,
          "-w",ncores)

message(paste("Eseguo:",cmd,"\n"))
status=system(cmd)

##################################################################################################
# controllo: 72 file con i nomi attesi (giorno run+1 alle 00 + 0..71 ore)

expected=paste0("mol01gfs12_",
                format(as.POSIXct(dateboldate,format="%Y%m%d",tz="GMT")+86400+(0:(n_files-1))*3600,"%Y%m%d%H"),
                ".nc")
missing=expected[!file.exists(expected)]

if (status!=0 || length(missing)>0) {
  message(paste("salutepy terminato con codice",status,"- file mancanti:",length(missing)))
  if (length(missing)>0) message(paste(head(missing,10),collapse=" "))
  body=paste0("salutepy terminato con codice ",status,", NetCDF mancanti: ",length(missing)," su ",n_files,
              " (run ",dateboldaterun,"). Verificare il log della procedura.")
  system(paste0("python3 ",script_dir,"send_mail_nomodel.py ",shQuote("Produzione NetCDF incompleta")," ",shQuote(body)))
  stop("Produzione NetCDF incompleta: okfileprocedura.file NON scritto")
}

message(paste("Prodotti",length(expected),"NetCDF in",
              round(as.numeric(difftime(Sys.time(),start,units="mins")),1),"minuti\n"))

##################################################################################################

cat("ok",file="okfileprocedura.file")
