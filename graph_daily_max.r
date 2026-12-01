#!/usr/bin/env Rscript
# ==========================================================================================
# graph_daily_max.r - MAPPE GIORNALIERE TGG35 (aree con Tmax >= 34 C), PASSO 2/3 della procedura.
# Per i 5 giorni dal giorno run+1 lancia plot_images_*.r sul file giornaliero
# pattern_tgmax<GG>.nc prodotto da salute_elab.r. Output in graph23: TGG35_ita_1..5.png
# Logo e disclaimer sono aggiunti dopo, da graph_fast.r.
# ==========================================================================================


##########################################################################################
# define paths && wkdir

source("/home/salute/wrf/scripts23/plot_aux23.r")
setwd(scriptdir)


##########################################################################################

source("list_bio_daymax.r")

##########################################################################################
# remove eventually images

file.remove(dir(pattern=".png"))

##########################################################################################
# listing files

# data del run dal nome del GRIB; today = primo giorno di previsione
inidate=as.Date(substr(list.files(path=dir_products,pattern="grb2$"),1,8),format="%Y%m%d")
today=inidate+1
prev_days=today+0:4
d_files_daymax=paste0(pattern_tgmax,substr(prev_days,9,10),".nc")


##########################################################################################
# plotting  fron 12 

day_2=today+1
day_3=today+2
day_4=today+3
day_5=today+4

# una mappa per giorno: file, variabile, giorno, data run, data valida, indice output
system(paste("Rscript plot_images_daymax.r",d_files_daymax[1],1,1,inidate,today,1))
system(paste("Rscript plot_images_daymax.r",d_files_daymax[2],1,2,inidate,day_2,2))
system(paste("Rscript plot_images_daymax.r",d_files_daymax[3],1,3,inidate,day_3,3))
system(paste("Rscript plot_images_daymax.r",d_files_daymax[4],1,4,inidate,day_4,4))
system(paste("Rscript plot_images_daymax.r",d_files_daymax[5],1,5,inidate,day_5,5))

Sys.sleep(2)


##########################################################################################
