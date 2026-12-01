* ==========================================================================================
* biometeo_fig_float.gs - script GrADS: disegna una mappa A VALORI CONTINUI (barra colori automatica xcbar).
* Uso: grads -blc "run biometeo_fig_float.gs <file.nc> <variabile> <id>"  -> scrive <variabile>_<id>.png (730x600)
* nella cartella corrente, che deve essere scriptdir (i percorsi legend/ sono relativi).
* ==========================================================================================

function main(args)
         file = subwrd(args,1)
         variable = subwrd(args,2)
         id = subwrd(args,3) 

say 'file =' file
say 'variable = ' variable
say 'id = ' id

* apre il NetCDF e imposta area (Italia), stile e margini
'sdfopen 'file
'set mpt * off'
'set gxout shaded'
'set csmooth on'
'set map 1 1 1'
'set parea 0.95 8.04 0.95 8.04'
'set grads off'
'set grid off'
'set lon 6 19'
'set lat 36.5 47.5'
'd 'variable
* maschera: copre il mare con il colore di fondo
'sdfopen legend/mask/mask_0025.nc'
'set dfile 2'
'set lon 6 19'
'set lat 36.5 47.5'
'set gxout fgrid'
'set z 1'
'set t 1'
'set fgvals 1 0'
'd mask_rho.2'
'set dfile 1'
* confini di stati e regioni
'set mpdset legend/maps/freegis_countries legend/maps/regioni'
'set mpt * 1 1 1'
'draw map'
* barra dei colori; poi la variabile viene ridisegnata
'run legend/code/xcbar.gs 0.95 8.04 0.4 0.6 -dir h -line on -fc 1'
'd 'variable
'set font 0'
'set string 15 tl 4'
'set strsiz 0.13'
* salva il PNG ed esce
'printim 'variable'_'id'.png x730 y600 white'
'quit'
