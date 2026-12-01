#!/usr/bin/env Rscript
##########################################################################################
# graph_fast.r  -  produzione di tutte le mappe orarie e giornaliere in UN solo processo R,
#                  con GrADS lanciato in parallelo e logo/disclaimer applicati in memoria.
#
# Sostituisce (stesse immagini, stessi nomi in graph23/):
#   graph_daily_wkclimate_mol01gfs.r + plot_images_wkclimate_mol01gfs.r   (rischio caldo rk*)
#   graph_daily_onlybio.r + plot_images_onlybio.r + plot_images_day.r     (indici orari e giornalieri)
#   plot_logo_wkclimate.r + plot_logo_wkclimate_onlybio.r                 (logo e disclaimer)
#
# Le mappe TGG35 e t_dayice restano prodotte da graph_daily_max.r e graph_daily_t_dayice.r:
# questo script si limita ad aggiungervi logo e disclaimer (una volta sola).
#
# Numero di processi: variabile d'ambiente SALUTE_NCORES (default: core disponibili - 1).
#
# Catena ICON (icon_moloch.py) - variabili d'ambiente facoltative; vuote = catena MOLOCH:
#   SALUTE_GRAPH_DATADIR  cartella dei NetCDF orari e giornalieri (con / finale)
#   SALUTE_GRAPH_OUTDIR   cartella delle mappe (con / finale)
#   SALUTE_GRAPH_PATTERN  prefisso dei file orari (es. icon12_)
#   SALUTE_GRAPH_MODEL    testo davanti all'annotazione (es. "ICON-EU ")
#   SALUTE_GRAPH_INIT     data e run nell'annotazione oraria (es. "2026-12-01 +12 UTC")
#   SALUTE_GRAPH_INITDAY  data del run nelle annotazioni giornaliere
#   SALUTE_GRAPH_HOUR0    scadenza (ore) del primo file orario, per "t :+ N h" (default 0)
#   SALUTE_GRAPH_DAILY_EXTRA=1  produce anche TGG35 e giorni di gelo (file tgt34_* e tdayice_*)
#   SALUTE_GRAPH_TAG      etichetta dei PNG temporanei di GrADS (default j): catene diverse
#                         possono girare insieme senza cancellarsi i file a vicenda
##########################################################################################

Sys.setenv(MAGICK_THREAD_LIMIT="1")   # un thread per processo: il parallelismo lo gestiamo noi
suppressMessages(library(magick))
library(parallel)

source("/home/salute/wrf/scripts23/plot_aux23.r")
setwd(scriptdir)

t0=Sys.time()
ncores=as.integer(Sys.getenv("SALUTE_NCORES",unset=max(1,detectCores()-1)))
grads_cmd=Sys.which("grads")
if (grads_cmd=="") stop("grads non trovato nel PATH")

##########################################################################################
# liste delle variabili (ognuna nel suo ambiente: usano gli stessi nomi plotted_h, outfiles_h, ...)

wk=new.env();  sys.source(paste0(scriptdir,"list_bio_wkclimate.r"),envir=wk)
bio=new.env(); sys.source(paste0(scriptdir,"list_bio_only.r"),envir=bio)
day=new.env(); sys.source(paste0(scriptdir,"list_bio_day.r"),envir=day)

##########################################################################################
# date e file di input

inidate=as.Date(substr(list.files(path=dir_products,pattern="grb2$")[1],1,8),format="%Y%m%d")

# override per la catena ICON (se le variabili sono vuote resta tutto come per MOLOCH)
env=function(k,def) { v=Sys.getenv(k,unset=""); if (v=="") def else v }
datadir=env("SALUTE_GRAPH_DATADIR",datadir)
graphdir=env("SALUTE_GRAPH_OUTDIR",graphdir)
patternmodel=env("SALUTE_GRAPH_PATTERN",patternmodel)
model_label=env("SALUTE_GRAPH_MODEL","")
init_label=env("SALUTE_GRAPH_INIT",paste(inidate,"+12 UTC"))
init_day=env("SALUTE_GRAPH_INITDAY",as.character(inidate))
hour0=as.integer(env("SALUTE_GRAPH_HOUR0","0"))
daily_extra=env("SALUTE_GRAPH_DAILY_EXTRA","0")=="1"
tag=env("SALUTE_GRAPH_TAG","j")

hourly_files=sort(list.files(path=datadir,pattern=paste0("^",patternmodel,"[0-9]{10}\\.nc$")))
d_files_max=sort(list.files(path=datadir,pattern="^max_.*\\.nc$"))
d_files_min=sort(list.files(path=datadir,pattern="^min_.*\\.nc$"))
d_files_esc=sort(list.files(path=datadir,pattern="^excursion_.*\\.nc$"))

if (length(hourly_files)==0) stop("Nessun file orario in ",datadir)
message(paste("File orari:",length(hourly_files)," giornalieri:",length(d_files_max)," core:",ncores))

invisible(file.remove(list.files(path=scriptdir,pattern=paste0("_",tag,"[0-9]+\\.png$"),full.names=TRUE)))   # png temporanei di run precedenti (solo di questa catena)

##########################################################################################
# tabella dei lavori: una riga = una mappa

timefile=function(f) sub("\\.nc$","",sub(patternmodel,"",f))   # "YYYYMMDDHH" (ora locale)

jobs_h=function(lst,init_lab) {
  do.call(rbind,lapply(seq_along(hourly_files),function(j) {
    f=hourly_files[j]; idhour=j-1
    tloc=as.POSIXct(timefile(f),format="%Y%m%d%H",tz="Europe/Rome")
    tzlab=format(tloc,"%Z"); if (is.na(tzlab)) tzlab="CET/CEST"
    valid=strftime(strptime(timefile(f),"%Y%m%d%H"),"%a, %d-%m-%Y %H")
    data.frame(ncfile=paste0(datadir,f),
               var=lst$plotted_h,
               codegs=ifelse(lst$float_class_h=="cla","biometeo_fig_class.gs","biometeo_fig_float.gs"),
               title=lst$textvars_h,
               annot=paste0(model_label,sprintf(init_lab,init_label,tzlab,valid,idhour+hour0)),
               aweight=300,tsize=21,aloc="+55+86",
               outfile=paste0(graphdir,lst$outfiles_h,"_",idhour,".png"),
               stringsAsFactors=FALSE)
  }))
}

jobs=rbind(
  jobs_h(wk, " Init.: %s   Valid. %s: %s t :+ %d h"),
  jobs_h(bio," Init. : %s   Valid. %s : %s t :+ %d h")
)

# giornalieri: per il giorno i, max/min/escursione con la data presa dal file max_
# (prima venivano prodotti 3 volte e l'ultima passata scriveva "excursion_AAAA-MM-GG" come data)
if (length(d_files_max)>0) {
  ndays=min(length(d_files_max),length(d_files_min),length(d_files_esc))
  jobs_d=do.call(rbind,lapply(seq_len(ndays),function(i) {
    dateval=sub("\\.nc$","",sub("^max_","",d_files_max[i]))
    data.frame(ncfile=paste0(datadir,c(d_files_max[i],d_files_min[i],d_files_esc[i])),
               var=day$plotted_d,
               codegs="biometeo_fig_float.gs",
               title=day$textvars_d,
               annot=paste0(model_label,"Init. : ",init_day," Valid. :   ",dateval),
               aweight=700,tsize=21,aloc="+55+86",
               outfile=paste0(graphdir,day$outfiles_d,"_",i,".png"),
               stringsAsFactors=FALSE)
  }))
  jobs=rbind(jobs,jobs_d)
}

# solo catena ICON: TGG35 (Tmax >= 34 C) e giorni di gelo, dai file tgt34_AAAA-MM-GG.nc e tdayice_AAAA-MM-GG.nc
if (daily_extra) {
  dm=new.env(); sys.source(paste0(scriptdir,"list_bio_daymax.r"),envir=dm)
  dg=new.env(); sys.source(paste0(scriptdir,"list_bio_t_dayice.r"),envir=dg)
  mk=function(prefix,var,title,outs) {
    f=sort(list.files(path=datadir,pattern=paste0("^",prefix,".*\\.nc$")))
    f=head(f,length(outs))
    if (length(f)==0) return(NULL)
    data.frame(ncfile=paste0(datadir,f),var=var,codegs="biometeo_fig_class.gs",title=title,
               annot=paste0(model_label,"Init.: ",init_day," Valid.: ",sub("\\.nc$","",sub(prefix,"",f))),
               aweight=700,tsize=18,aloc="+60+86",
               outfile=paste0(graphdir,outs[seq_along(f)],".png"),stringsAsFactors=FALSE)
  }
  jobs=rbind(jobs,
             mk("tgt34_",dm$plotted_dmax_d,dm$textvars_dmax_d,dm$outfiles_dmax_d),
             mk("tdayice_",dg$plotted_daygelo_d,dg$textvars_daygelo_d,dg$outfiles_daygelo_d))
}

jobs$uid=paste0(tag,seq_len(nrow(jobs)))   # id univoco: i png temporanei di GrADS non si sovrascrivono in parallelo
message(paste("Mappe da produrre:",nrow(jobs)))

##########################################################################################
# immagini fisse (lette una volta per processo)

img_cache=new.env()
get_img=function(path) { if (is.null(img_cache[[path]])) img_cache[[path]]=image_read(path); img_cache[[path]] }

add_logos=function(img) {
  img=image_composite(img,get_img(logoimagewk),gravity="northwest",offset="+58+8")
  image_composite(img,get_img(discimagewk),gravity="south",offset="+30-10")
}

##########################################################################################
# una mappa: GrADS + titolo/annotazione + loghi, scritta direttamente in graph23

make_map=function(k) {
  jb=jobs[k,]
  png_tmp=paste0(scriptdir,jb$var,"_",jb$uid,".png")
  res=tryCatch({
    system(paste0(grads_cmd," -blc \"run ",jb$codegs," ",jb$ncfile," ",jb$var," ",jb$uid,"\""),
           ignore.stdout=TRUE,ignore.stderr=TRUE)
    if (!file.exists(png_tmp)) stop("GrADS non ha prodotto ",basename(png_tmp))
    img=image_read(png_tmp)
    img=image_border(img,"white","0x70")
    img=image_crop(img,"580x700")
    img=image_composite(img,get_img(logoimage),offset="+260+10")
    img=image_annotate(img,jb$title,size=jb$tsize,font="Palatino",color="black",weight=500,location="+60+61")
    img=image_annotate(img,jb$annot,size=13,font="Sans",color="black",weight=jb$aweight,location=jb$aloc)
    img=add_logos(img)
    image_write(img,path=jb$outfile,format="png")
    "ok"
  },error=function(e) conditionMessage(e))
  if (file.exists(png_tmp)) file.remove(png_tmp)
  res
}

esiti=unlist(mclapply(seq_len(nrow(jobs)),make_map,mc.cores=ncores,mc.preschedule=FALSE))

##########################################################################################
# logo e disclaimer sulle mappe prodotte dagli altri script (TGG35, t_dayice, tmax_over)

other=if (daily_extra) character(0) else list.files(path=graphdir,pattern="^(TGG35|t_dayice|tmax_over).*\\.png$",full.names=TRUE)   # in ICON i loghi sono gia' messi da make_map
invisible(mclapply(other,function(f) image_write(add_logos(image_read(f)),path=f,format="png"),mc.cores=ncores))

##########################################################################################
# riepilogo

ko=which(esiti!="ok")
message(paste("Mappe prodotte:",sum(esiti=="ok"),"su",nrow(jobs),
              "- loghi aggiunti a",length(other),"mappe giornaliere -",
              round(as.numeric(difftime(Sys.time(),t0,units="mins")),1),"minuti"))
if (length(ko)>0) {
  message("Mappe NON prodotte:")
  for (k in ko) message(paste(" ",basename(jobs$outfile[k]),"->",esiti[k]))
}
##########################################################################################
