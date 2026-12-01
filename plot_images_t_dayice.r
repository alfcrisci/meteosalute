#!/usr/bin/env Rscript
# ==========================================================================================
# plot_images_t_dayice.r - UNA MAPPA GIORNALIERA (chiamato da graph_daily_*.r).
# Argomenti: file NetCDF, indice variabile, giorno, data del run, data valida, indice output.
# GrADS disegna la mappa (<var>_<giorno>.png in scriptdir), poi magick aggiunge bordo,
# logo LaMMA/CNR, titolo e date e la scrive in graph23. Variabili e titoli in list_bio_t_dayice.r.
# ==========================================================================================

##########################################################################################
# define args

args = commandArgs(trailingOnly=TRUE)

##########################################################################################
# load libs

library(magick)


##########################################################################################
# define args && paths && workdir

source("/home/salute/wrf/scripts23/plot_aux23.r")
setwd(scriptdir)
source("list_bio_t_dayice.r")

##############################################################################################

system("rm t_dayice_*.png")

##############################################################################################
# argomenti 

# argomenti passati da graph_daily_*.r
file=args[1]
idvar=args[2]
idday=args[3]
dateinit=as.character(args[4])
dateval=as.character(args[5])
idout=as.character(args[6])
##############################################################################################
# set byfiles

var=plotted_daygelo_d[as.numeric(idvar)];
floatflag=cla_daygelo_d[as.numeric(idvar)]
fileout=outfiles_daygelo_d[as.numeric(idout)]
textvar=textvars_daygelo_d[as.numeric(idvar)]

message(paste(file,idvar,idday,var,fileout,dateinit,dateval,floatflag,"\n"))

##############################################################################################
# define functions

# lancia GrADS in modalita' batch con lo script .gs (classi o valori continui)
run_gradsbio=function(file,var,id,codegs) {
                     cmd=system("which grads", intern=TRUE)
                     system(paste0(cmd," -blc \"run ",codegs," ",file," ",var," ",id,"\""))
                     }




##############################################################################################

id=as.numeric(idday)

# classi -> biometeo_fig_class.gs, valori continui -> biometeo_fig_float.gs
codegrads=ifelse(floatflag =="cla","biometeo_fig_class.gs","biometeo_fig_float.gs") 

run_gradsbio(paste0(datadir,file),var,id,codegs=codegrads)

##############################################################################################
# Image management

# IMPAGINAZIONE: bordo bianco, ritaglio 580x700, logo, titolo e date
LogoLammaCNR <- image_read(logoimage)

tempimg<-image_read(paste0(scriptdir,var,"_",id,".png"))
tempimg <-image_border(tempimg, "white", "0x70")
tempimg<-image_crop(tempimg, "580x700")
tempimg<-image_composite(tempimg,LogoLammaCNR, offset = "+260+10")


tempimg<-image_annotate(tempimg,textvar, size = 18,
                        font="Palatino",
                        color = "black",
                        weight=500,
                        location = "+60+61")

run_annotation=paste0("Init.: ", dateinit," Valid.: ",dateval)

tempimg<-image_annotate(tempimg,run_annotation, size = 13,
                                        font="Sans",
                                        color = "black",
                                        weight=700,
                                        location = "+60+86")

# rimuove il PNG temporaneo di GrADS e salva la mappa finale
file.remove(paste0(var,"_",id,".png"))

image_write(tempimg, path =paste0(graphdir,fileout,".png"), format = "png")
##############################################################################################
