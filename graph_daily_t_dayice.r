#!/usr/bin/env Rscript
# ==========================================================================================
# graph_daily_t_dayice.r - MAPPE GIORNALIERE dei giorni di gelo (Tmin <= 0 C), PASSO 2/3 della procedura.
# Per i 5 giorni dal giorno run+1 lancia plot_images_*.r sul file giornaliero
# pattern_dayice<GG>.nc prodotto da salute_elab.r. Output in graph23: t_dayice_ita_1..5.png
# Logo e disclaimer sono aggiunti dopo, da graph_fast.r.
# ==========================================================================================


##########################################################################################
# define paths && wkdir

source("/home/salute/wrf/scripts23/plot_aux23.r")

setwd(scriptdir)


##########################################################################################

source("list_bio_t_dayice.r")

##########################################################################################
# remove eventually images

file.remove(dir(pattern=".png"))

##########################################################################################
# listing files

# data del run dal nome del GRIB; today = primo giorno di previsione
inidate=as.Date(substr(list.files(path=dir_products,pattern="grb2$"),1,8),format="%Y%m%d")
today=inidate+1
prev_days=today+0:4

d_files_t_dayice=paste0(pattern_dayice,substr(prev_days,9,10),".nc")


##########################################################################################
# plotting  fron 12 

day_2=today+1
day_3=today+2
day_4=today+3
day_5=today+4

# una mappa per giorno: file, variabile, giorno, data run, data valida, indice output
system(paste("Rscript plot_images_t_dayice.r",d_files_t_dayice[1],1,1,inidate,today,1))
system(paste("Rscript plot_images_t_dayice.r",d_files_t_dayice[2],1,2,inidate,day_2,2))
system(paste("Rscript plot_images_t_dayice.r",d_files_t_dayice[3],1,3,inidate,day_3,3))
system(paste("Rscript plot_images_t_dayice.r",d_files_t_dayice[4],1,4,inidate,day_4,4))
system(paste("Rscript plot_images_t_dayice.r",d_files_t_dayice[5],1,5,inidate,day_5,5))

Sys.sleep(2)


##########################################################################################
