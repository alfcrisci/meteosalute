#!/usr/bin/env Rscript
# ==========================================================================================
# sendfile.R - PASSO 6: INVIO E ARCHIVIAZIONE dei prodotti.
# - archivia con la data le mappe TGG35 e dei giorni di gelo;
# - FTP (curl) verso il server zonazero (Worklimate2 e UTCI);
# - 48 mappe di rischio (4 variabili x ore 8/12/16/20 x 3 giorni) rinominate O/D/DD<ora>_<data>;
# - SCP (sshpass) delle mappe verso il server LaMMA;
# - elenco finale dei file presenti sul server FTP.
# Credenziali e destinazioni dalle variabili d'ambiente SALUTE_FTP_HOST, SALUTE_FTP_USERPWD,
# SALUTE_SCP_DEST e SSHPASS (impostate in italia_proc_23.sh).
# ==========================================================================================

##########################################################################################
# define paths && wkdir

source("/home/salute/wrf/scripts23/plot_aux23.r") 


############################################################################################################
# data modello run 12 del gfs quindi ieri

# data del run (DATERUN.txt) dal nome del GRIB
mol01_name=list.files(path=dir_products,pattern="12_mol01gfs.*.grb2$")[1]
model_date=as.Date(mol01_name,format="%Y%m%d12_mol01gfs.grb2")
model_daterun=substr(mol01_name,0,10)


###############################################################################################################

library(RCurl)
library(naturalsort) # molto importante per fare sorting con numeri interi naturali

#############################################################################################
setwd(graphdir)
write(model_daterun, 'DATERUN.txt')

#############################################################################################
setwd(dir_out)
write(model_daterun, 'DATERUN.txt')


# server FTP e credenziali
url <- paste0("ftp://",Sys.getenv("SALUTE_FTP_HOST"),"/httpdocs/Worklimate2/")
userpwd <- Sys.getenv("SALUTE_FTP_USERPWD")   # "utente:password"

url_UTCI <- paste0("ftp://",Sys.getenv("SALUTE_FTP_HOST"),"/httpdocs/UTCI/")
scp_dest <- Sys.getenv("SALUTE_SCP_DEST")   # utente@server LaMMA; la password e' in SSHPASS (sshpass -e)
if (any(c(Sys.getenv("SALUTE_FTP_HOST"),userpwd,scp_dest,Sys.getenv("SSHPASS"))=="")) {
  stop("Variabili SALUTE_FTP_HOST, SALUTE_FTP_USERPWD, SALUTE_SCP_DEST o SSHPASS non impostate (vedi italia_proc_23.sh)")
}
#####################################################################################################################
# invio giorni di gelo e massime sopra 35

# elenchi delle mappe da inviare, per tipo
fileutci_lamma=list.files(path=graphdir,pattern='utci',full.names=F)
filewind_lamma=list.files(path=graphdir,pattern='wind',full.names=F)
filewbgt_lamma=list.files(path=graphdir,pattern='wbgt',full.names=F)

filedayice=list.files(path=graphdir,pattern='t_dayice',full.names=F)
filetmaxsup=list.files(path=graphdir,pattern='TGG35',full.names=F)

# copia in archivio delle mappe giornaliere con la data nel nome
filetmaxsup_archive=paste0(dir_archive_current_images,sub("\\.png$",paste0("_",model_date,".png"),filetmaxsup))
filedayice_archive=paste0(dir_archive_current_images,sub("\\.png$",paste0("_",model_date,".png"),filedayice))

for ( i in 1:length(filetmaxsup)) {file.copy(paste0(graphdir,filetmaxsup[i]),filetmaxsup_archive[i],overwrite=TRUE)}
for ( i in 1:length(filedayice)) {file.copy(paste0(graphdir,filedayice[i]),filedayice_archive[i],overwrite=TRUE)}

for ( i in 1:length(filetmaxsup)) {file.copy(paste0(graphdir,filetmaxsup[i]),filetmaxsup[i],overwrite=TRUE)}
for ( i in 1:length(filedayice)) {file.copy(paste0(graphdir,filedayice[i]),filedayice[i],overwrite=TRUE)}

for ( i in 1:length(fileutci_lamma)) {file.copy(paste0(graphdir,fileutci_lamma[i]),fileutci_lamma[i],overwrite=TRUE)}
for ( i in 1:length(filewind_lamma)) {file.copy(paste0(graphdir,filewind_lamma[i]),filewind_lamma[i],overwrite=TRUE)}
for ( i in 1:length(filewbgt_lamma)) {file.copy(paste0(graphdir,filewbgt_lamma[i]),filewbgt_lamma[i],overwrite=TRUE)}

##################################################################################################################################
# invio file immagini


for ( i in 1:length(filetmaxsup)) {
                                          system(paste("curl -T ",filetmaxsup[i],"-u", shQuote(userpwd) ,url))
}

for ( i in 1:length(filedayice)) {
                                          system(paste("curl -T ",filedayice[i],"-u", shQuote(userpwd) ,url))
}

for ( i in 1:length(fileutci_lamma)) {
                                          system(paste("curl -T ",fileutci_lamma[i],"-u", shQuote(userpwd) ,url_UTCI))
}




#####################################################################################################################
# invio file latest

# invio dei CSV *_latest prodotti da crea_matrici.r
filetoupload=list.files(pattern='latest')

for ( i in 1:length(filetoupload)) {
                                          system(paste("curl -T ",filetoupload[i],"-u", shQuote(userpwd) ,url))
}



#####################################################################################################################
# invio immagini del rischio

# MAPPE DI RISCHIO per il sito: O = oggi, D = domani, DD = dopodomani, alle 8, 12, 16, 20
var_risk=c('rkcla_int',
           'rkcla_nint',
           'rkshacla_int',
           'rkshacla_nint')

nfiles=c('O8','O12','O16','O20','D8','D12','D16','D20','DD8','DD12','DD16','DD20')
nfiles=paste0(nfiles,"_",gsub("-","",model_date+1))
# indice della mappa nell'elenco ordinato (ora + 1): ore 8,12,16,20 di ciascun giorno
idfig=c(c(7, 11, 15, 19)+2,c(7, 11, 15, 19)+26,c(7, 11, 15, 19)+50)

filerksun_int=naturalsort(list.files(path=graphdir,pattern=var_risk[1]))[idfig]
filerksun_nint=naturalsort(list.files(path=graphdir,pattern=var_risk[2]))[idfig]
filerksha_int=naturalsort(list.files(path=graphdir,pattern=var_risk[3]))[idfig]
filerksha_nint=naturalsort(list.files(path=graphdir,pattern=var_risk[4]))[idfig]

filemapzonazero=c(filerksun_int,filerksun_nint,filerksha_int,filerksha_nint)

name_files=apply(expand.grid(nfiles,var_risk),1,function(x) paste0(x[1],'_',x[2],'.png'))

for ( i in 1:length(filemapzonazero)) {file.copy(paste0(graphdir,filemapzonazero[i]),name_files[i],overwrite=TRUE)}
for ( i in 1:length(filemapzonazero)) {file.copy(paste0(graphdir,filemapzonazero[i]),filemapzonazero[i],overwrite=TRUE)}

#############################################################################################
# send

for ( i in 1:length(name_files)) {
 
                                           system(paste("curl -T ",name_files[i],"-u", shQuote(userpwd) ,url))

}

#############################################################################################

# data dell'ultimo invio
write(gsub("-","",Sys.Date()), 'date_last_send.txt')

#############################################################################################

system(paste("curl -T ","date_last_send.txt","-u", shQuote(userpwd) ,url))
system(paste("curl -T ","date_latest.txt","-u", shQuote(userpwd) ,url))


#############################################################################################


for ( i in 1:length(fileutci_lamma)) {
                                      filegrbsend=paste0("sshpass -e scp ", fileutci_lamma[i]," ",scp_dest,":/home/salute/wrf/graph/",fileutci_lamma[i])
                                      system(filegrbsend)

                                     }





for ( i in 1:length(filewind_lamma)) {
                                      filegrbsend=paste0("sshpass -e scp ", filewind_lamma[i]," ",scp_dest,":/home/salute/wrf/graph/",filewind_lamma[i])
                                      system(filegrbsend)

                                     }


for ( i in 1:length(filetmaxsup)) {
                                      filegrbsend=paste0("sshpass -e scp ", filetmaxsup[i]," ",scp_dest,":/home/salute/wrf/graph/",filetmaxsup[i])
                                      system(filegrbsend)

                                     }



for ( i in 1:length(filedayice)) {
                                      filegrbsend=paste0("sshpass -e scp ", filedayice[i]," ",scp_dest,":/home/salute/wrf/graph/",filedayice[i])
                                      system(filegrbsend)

                                     }



for ( i in 1:length(filewbgt_lamma)) {
                                      filegrbsend=paste0("sshpass -e scp ", filewbgt_lamma[i]," ",scp_dest,":/home/salute/wrf/graph/",filewbgt_lamma[i])
                                      system(filegrbsend)

                                     }



for ( i in 1:length(filemapzonazero)) {
                                      filegrbsend=paste0("sshpass -e scp ", filemapzonazero[i]," ",scp_dest,":/home/salute/wrf/graph/",filemapzonazero[i])
                                      system(filegrbsend)

                                     }




#############################################################################################
# check in ...

# CONTROLLO: elenco dei file presenti sul server FTP
filenames <- getURL(url, userpwd = userpwd,ftp.use.epsv = FALSE,dirlistonly = TRUE) 

fileexisting <-strsplit(filenames, split='\n')

message('Nel server di zonazero ci sono...\n')

lapply(fileexisting,function(x) message(paste(x,'\n') )) 

message(Sys.time())

message("#############################################################################################")

################################################################################################


