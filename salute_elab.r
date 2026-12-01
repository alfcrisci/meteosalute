#!/usr/bin/env Rscript
# ==========================================================================================
# salute_elab.r - PASSO 1 della procedura.
# 1) pulisce le cartelle di lavoro;
# 2) check_file4gfs.R: se manca il GRIB GFS usa quello ECMWF;
# 3) meteosalute_op_dir_mol01.r (R) o meteosalute_op_dir_mol01_py.r (Python): 72 NetCDF orari
#    mol01gfs12_AAAAMMGGHH.nc in products23 (ora locale, 00 del giorno run+1 .. 23 del terzo giorno);
# 4) file giornalieri day_AAAA-MM-GG.nc, massime/minime/escursione per 5 giorni, mappe soglia
#    Tmax >= 34 C e Tmin <= 0 C divise per giorno, archiviazione.
# Cartella di lavoro: work_dir = /home/salute/data/output/products23/
# ==========================================================================================


#################################################################################################################

library(terra)

#################################################################################################################
# setup directory

source("/home/salute/wrf/scripts23/plot_aux23.r") 

#################################################################################################################


# PULIZIA delle cartelle dei modelli (vecchi GRIB e file di topografia)
setwd(old_model_dir)

file.remove(list.files(pattern="mol05")) # clean  05 FILES
file.remove(list.files(pattern="mol01")) # clean  01 FILES
file.remove(list.files(pattern="native")) # clean  topo
file.remove(list.files(pattern="interp")) # clean  topo
file.remove(list.files(pattern="ecm")) # clean  05 FILES


#################################################################################################################
setwd(dir_forecast)

file.remove(list.files(pattern="mol05")) # clean  05 FILES
file.remove(list.files(pattern="native")) # clean  topo
file.remove(list.files(pattern="interp")) # clean  topo
file.remove(list.files(pattern="00_mol01")) # 


#################################################################################################################

# PULIZIA della cartella di uscita delle matrici (ZONAWKCLIMATE2)
setwd(dir_out)

file.remove(list.files()) # clean  dir out  "/home/salute/data/ZONAWKCLIMATE2/"

#################################################################################################################

# PULIZIA della cartella di lavoro products23 (da qui in poi si lavora qui)
setwd(work_dir)

file.remove(list.files()) # clean work dir "/home/salute/data/output/products23/"
 

#################################################################################################################

# se manca il GFS ma c'e' l'ECMWF, copia l'ECMWF con il nome GFS (e manda una mail)
system(paste0("Rscript ",scriptdir,"check_file4gfs.R"))

# CALCOLO dei 72 NetCDF orari: _py.r usa salutepy (Python), .r il calcolo in R. Scrive okfileprocedura.file
system(paste0("Rscript ",scriptdir,"meteosalute_op_dir_mol01.r"))

#################################################################################################################

# data del run dal nome del GRIB (AAAAMMGG12_mol01gfs.grb2)
mol01_name=list.files(path=work_dir,pattern="12_mol01gfs.*.grb2$")[1]


datemoldate=substr(mol01_name,1,8)
datemoldaterun=substr(mol01_name,1,10)


#######################################################################################################################

# giorni coperti dai NetCDF orari (3 giorni) e i 2 giorni successivi (4 e 5, dai DAILYVARS)
ls_files=list.files(path=work_dir,pattern="mol01gfs12_.*.nc")


datefiles=unique(format(as.Date(ls_files,format="mol01gfs12_%Y%m%d%H.nc"),"%Y%m%d"))
datefilesfomr=unique(format(as.Date(ls_files,format="mol01gfs12_%Y%m%d%H.nc"),"%Y-%m-%d"))
nextdates=c(as.Date(datefilesfomr[3])+1,as.Date(datefilesfomr[3])+2)

#######################################################################################################################
# check dirs

# archive: giorni completi da archiviare; spool: copia dei file del secondo giorno
dir.create("archive", showWarnings = FALSE)
dir.create("spool", showWarnings = FALSE)


#######################################################################################################################
# move today files 


# copia in spool i file orari del secondo giorno (domani serviranno come primo giorno)
system(paste0("cp *",datefiles[2],"*.nc spool/"))

#######################################################################################################################
# archive first day

# file giornaliero del primo giorno, spostato in archive
system(paste0("cdo cat *",datefiles[1],"*.nc day_",datefilesfomr[1],".nc"))
system(paste0("mv day_",datefilesfomr[1],"*.nc archive/day_",datefilesfomr[1],".nc"))


# se in spool c'e' il primo giorno completo (24 ore, dal run di ieri) lo si usa al posto di quello di oggi
if (length(grep(datefiles[1],dir("spool")))==24) { system(paste0("rm -f *",datefiles[1],"*.nc")) } #remove hourly day file only exixts
 
system(paste0("mv -f spool/*",datefiles[1],"*.nc .")) # retrieve yesterday files

#######################################################################################################################
# create day files

# un file day_AAAA-MM-GG.nc per ciascuno dei 3 giorni
for ( i in 1:length(datefiles[1:3])) {system(paste0("cdo cat *",datefiles[i],"*.nc day_",datefilesfomr[i],".nc"))} # cat days

#######################################################################################################################
# elab


for ( i in 1:length(datefiles[1:3])) {

                 
                      system(paste0("cdo -selvar,ta2m -timmax day_",datefilesfomr[i],".nc dmax_",datefilesfomr[i],".nc"))
                      system(paste0("cdo -selvar,ta2m -timmin day_",datefilesfomr[i],".nc dmin_",datefilesfomr[i],".nc"))
                      system(paste0("cdo -setdate,",datefilesfomr[i]," dmax_",datefilesfomr[i],".nc max_",datefilesfomr[i],".nc"))
                      system(paste0("cdo -setdate,",datefilesfomr[i]," dmin_",datefilesfomr[i],".nc min_",datefilesfomr[i],".nc"))
                      file.remove(c(paste0("dmin_",datefilesfomr[i],".nc"),paste0("dmax_",datefilesfomr[i],".nc")))
                      system(paste0("cdo sub max_",datefilesfomr[i],".nc min_",datefilesfomr[i],".nc excursion_",datefilesfomr[i],".nc"))

}

#######################################################################################################################
# ARCHIVIAZIONE dei file giornalieri su /worklimate e /DISCO4TB
message("Sposto i file in archivio....")

system("cp -f archive/day_*.nc /worklimate/archive_data/archivi_moloch/")
system("mv -f archive/day_*.nc /DISCO4TB/archivi/archivi_moloch_dati/")
system(paste0("cp -f day_",datefilesfomr[2],".nc"," /worklimate/archive_data/archivi_moloch/"))
system(paste0("cp -f day_",datefilesfomr[3],".nc"," /worklimate/archive_data/archivi_moloch/"))
system(paste0("mv -f day_",datefilesfomr[2],".nc"," /DISCO4TB/archivi/archivi_moloch_dati/"))
system(paste0("mv -f day_",datefilesfomr[3],".nc"," /DISCO4TB/archivi/archivi_moloch_dati/"))


message("....Fatto!\n")

#######################################################################################################################
#######################################################################################################################
# last 2 days

# GIORNI 4 e 5: massime e minime dal file DAILYVARS del modello (se manca: mail e stop)
mol01t2maxmin_name=list.files(pattern="12_mol01gfs.*.grb2.DAILYVARS$")[1]

start=Sys.time()

if ( is.na(mol01t2maxmin_name)){  
                                  message(paste("Mancano le previsioni del modello alle ",start));
                                  system(paste0("python3 ",scriptdir,"send_mail_notendenza.py"));
                                  stop("Codice interrotto mancanza dati dal modello!");

}



# layer del DAILYVARS: 2,3 = Tmax giorni 4,5 ; 5,6 = Tmin giorni 4,5
gribmaxmin=rast(mol01t2maxmin_name)

daymax_4=gribmaxmin[[2]]
daymin_4=gribmaxmin[[5]]
daymax_5=gribmaxmin[[3]]
daymin_5=gribmaxmin[[6]]

writeCDF(daymax_4,filename=paste0("nmax_",nextdates[1],".nc"),varname="tmax",overwrite=TRUE)
writeCDF(daymin_4,filename=paste0("nmin_",nextdates[1],".nc"),varname="tmin",overwrite=TRUE)
writeCDF(daymax_5,filename=paste0("nmax_",nextdates[2],".nc"),varname="tmax",overwrite=TRUE)
writeCDF(daymin_5,filename=paste0("nmin_",nextdates[2],".nc"),varname="tmin",overwrite=TRUE)


#################################################################################################################################

# rinomina la variabile in ta2m e imposta la data, come per i giorni 1-3
system(paste0("cdo -chname,tmax,ta2m -setdate,",nextdates[1]," nmax_",nextdates[1],".nc"," max_",nextdates[1],".nc"))
file.remove(paste0("nmax_",nextdates[1],".nc"))

system(paste0("cdo -chname,tmin,ta2m -setdate,",nextdates[1]," nmin_",nextdates[1],".nc"," min_",nextdates[1],".nc"))
file.remove(paste0("nmin_",nextdates[1],".nc"))

system(paste0("cdo -chname,tmax,ta2m -setdate,",nextdates[2]," nmax_",nextdates[2],".nc"," max_",nextdates[2],".nc"))
file.remove(paste0("nmax_",nextdates[2],".nc"))

system(paste0("cdo -chname,tmin,ta2m -setdate,",nextdates[2]," nmin_",nextdates[2],".nc"," min_",nextdates[2],".nc"))
file.remove(paste0("nmin_",nextdates[2],".nc"))

system(paste0("cdo sub max_",nextdates[1],".nc ","min_",nextdates[1],".nc"," excursion_",nextdates[1],".nc"))
system(paste0("cdo sub max_",nextdates[2],".nc ","min_",nextdates[2],".nc"," excursion_",nextdates[2],".nc"))


#######################################################################################################################
# perform treshshold map on 34

# SOGLIE: unisce le 5 massime e le 5 minime in un file ciascuno
system(paste0("cdo cat max_*.nc "," tempmol01daymax12.nc"))
system(paste0("cdo infov tempmol01daymax12.nc"))

system(paste0("cdo cat min_*.nc "," tempmol01daymin12.nc"))
system(paste0("cdo infov tempmol01daymin12.nc"))

# perform treshshold map day ice tmax >35 (34)

# maschera 1/0 Tmax >= 34 C (mappe TGG35), divisa in un file per giorno
system(paste("cdo -expr,\"ta2m=(ta2m>=34)?1:0;\"","tempmol01daymax12.nc","tmol01_f34_daymax12.nc"))
system(paste0("cdo chname,","ta2m",",t_gt34"," tmol01_f34_daymax12.nc"," mol01_f34_daymax12.nc"))
system(paste0("cdo splitday"," mol01_f34_daymax12.nc mol01_f34_daymax12_"))
file.copy("tempmol01daymax12.nc",paste0("mol01_daymax_12_",Sys.Date(),".nc"),overwrite=T)

# perform treshshold map day ice tmin <0

# maschera 1/0 Tmin <= 0 C (giorni di gelo), divisa in un file per giorno
system(paste("cdo -expr,\"ta2m=(ta2m<=0)?1:0;\"","tempmol01daymin12.nc","tmol01_t_dayice_daymin12.nc"))
system(paste0("cdo chname,","ta2m",",t_dayice"," tmol01_t_dayice_daymin12.nc"," mol01_t_dayice_daymin12.nc"))
system(paste0("cdo splitday"," mol01_t_dayice_daymin12.nc mol01_t_dayice_daymin12_"))
file.copy("tempmol01daymin12.nc",paste0("mol01_daymin_12_",Sys.Date(),".nc"),overwrite=T)


#######################################################################################################################

# rimozione dei file temporanei
file.remove(c("tempmol01daymax12.nc","tmol01_f34_daymax12.nc","mol01_f34_daymax12.nc"))
file.remove(c("tempmol01daymin12.nc","tmol01_t_dayice_daymin12.nc","mol01_t_dayice_daymin12.nc"))



#######################################################################################################################
#######################################################################################################################



