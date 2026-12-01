# ==========================================================================================
# plot_aux23.r - CONFIGURAZIONE COMUNE: percorsi, pattern dei file, loghi.
# Letto (source) da quasi tutti gli script. Cambiare qui un percorso lo cambia ovunque.
# ==========================================================================================

##########################################################################################
# define args && paths && workdir

# loghi e disclaimer applicati alle mappe
logoimagewk="/home/salute/wrf/logo/Logo_wkclimate_img.png";
discimagewk="/home/salute/wrf/logo/disclaimer_img.png";
logoimage="/home/salute/wrf/logo/LogoLammaCNR_bis.png";
# cartelle: mappe (graph23), NetCDF di lavoro (products23), script, modelli
graphdir="/home/salute/wrf/graph23/";
datadir="/home/salute/data/output/products23/";
scriptdir="/home/salute/wrf/scripts23/";
model_dir="/home/salute/data/output/lamma_models/workclimate2/"
work_dir="/home/salute/data/output/products23/"


old_model_dir="/home/salute/data/output/lamma_models/"
model_dir2=old_model_dir
######################################################################################################

# prefissi e pattern dei file del run delle 12 UTC
patternmodel="mol01gfs12_"
model_pattern="12_mol01gfs.grb2$"
model_pattern_ecm="12_mol01ecm.grb2$"
model_pattern_tmaxmin="12_mol01gfs.grb2.DAILYVARS"
model_pattern_tmaxmin_ecm="12_mol01ecm.grb2.DAILYVARS"


# stessi pattern per il run delle 00 UTC (non usato in produzione)
patternmodel_00="mol01gfs00_"
model_pattern_00="00_mol01gfs.grb2$"
model_pattern_ecm_00="00_mol01ecm.grb2$"
model_pattern_tmaxmin_00="00_mol01gfs.grb2.DAILYVARS"
model_pattern_tmaxmin_ecm_00="00_mol01ecm.grb2.DAILYVARS"


# file giornalieri delle soglie (gelo, Tmax >= 34)
pattern_dayice="mol01_t_dayice_daymin12_"
pattern_dayice_00="mol01_t_dayice_daymin00_"
pattern_tgmax="mol01_f34_daymax12_"
pattern_tgmax_00="mol01_f34_daymax00_"


######################################################################################################


# cartelle di uscita e di archivio
dir_out="/home/salute/data/ZONAWKCLIMATE2/"
dir_products="/home/salute/data/output/products23/"
dir_forecast="/home/salute/data/output/lamma_models/workclimate2"
dir_archive_extract="/DISCO4TB/archivi/archivi_moloch_dati/extract_archive/"
dir_archive="/DISCO4TB/archivi/archivi_moloch_dati"
dir_archive_extract_old="/media/8TBTEST/archive_wklimate/extract_archive/"
dir_archive_old="/media/8TBTEST/archive_wklimate/moloch_archive"
dir_archive_current="/home/salute/data/ZONAWKCLIMATE2/archive/"
dir_archive_current_images="/home/salute/data/ZONAWKCLIMATE2/archive/images_archive/"
dir_archive_current_forecast="/home/salute/data/ZONAWKCLIMATE2/archive/forecast_archive/"
######################################################################################################

# stato HTTP di un URL (httr2)
check_fileweb=function(weblink) {
                                 req<-httr2::request(weblink)   
                                 resp <- req |> req_perform() |> resp_status();
                                }