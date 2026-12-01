# ==========================================================================================
# salute_aux.r - FUNZIONI DI SUPPORTO per meteosalute_op_dir_mol01.r
# (classi di windchill, modelli di radiazione, metabolismo, riduzione del vento a 2 m,
# posizione del sole).
# ==========================================================================================

msg_windchill=c("NESSUNO","BASSO","MODERATO","ALTO","ELEVATO","ESTREMO")

##########################################################################
# windchill secondo utci 

# classi di windchill (versione originale)
windchill_class=function(x) {
  res=ifelse(x>0,1,ifelse(x>-9.999,2,ifelse(x>-27.999,3, ifelse(x>-39.9999,4,ifelse(x>-47.9999,5, ifelse(x>-54.9999,6))))));
  return(res);
}                 


##########################################################################
# Debole: 5 <= WC < 10
# Moderato: 0 <= WC < 5
# Intenso: -10 <= WC < 0
# Estremo: WC < -10


# classi di windchill usate in Worklimate (variabile windcla)
windchill_class_wk=function(x) {
  res=ifelse(x>10,1,ifelse(x>5,2,ifelse(x>0,3,ifelse(x>-10.0,4,5))))
             return(res)
}

msg_windchill_class_wk=c("ASSENTE","DEBOLE","MODERATO","INTENSO","MOLTO INTENSO")

##########################################################################
# windchill secondo utci 



# classi di windchill (variante)
windchill_cla2=function(wind_c) {
wind_out=rep(NA,length(wind_c))
wind_out[which(wind_c > 0.0 & wind_c <= 10.0)]=1
wind_out[which(wind_c > -13.0 & wind_c <= 0)]=2
wind_out[which(wind_c > -27.0 & wind_c <= -13.0)]=3
wind_out[which(wind_c > -40.0 & wind_c <= -27.0)]=4
wind_out[which(wind_c <= -40.0)]=5
return(wind_out)
} 
##########################################################################

# radiazione diffusa = cielo sereno - globale (se positiva)
diffuse_model_giuliani=function(csdsf_sfc,dswrf_sfc){ ifelse(csdsf_sfc>0,csdsf_sfc-dswrf_sfc,0)}

# albedo = radiazione riflessa / incidente
albedo_model=function(dswrf_sfc,uswrf_sfc){
  albedo=uswrf_sfc/dswrf_sfc;
  return(ifelse(albedo <= 0.0,0.001, ifelse(albedo> 1,1,albedo)))
} 

# frazione diffusa della radiazione
rdiffuse <- function(radteoric, rshort) {
  kg = rshort/radteoric;
  kd = (0.365 - 0.25 * kg) * sin(pi * kg);
  rdiffuse = ifelse(kd * radteoric > 0 , kd * radteoric,0);
  rdiffuse = ifelse(rdiffuse > rshort, rshort,rdiffuse);
  return(rdiffuse)
}

# temperatura media radiante dai flussi radiativi del modello
temprad_model=function(uswrf_sfc,dswrf_sfc,csdsf_sfc,ulwrf_sfc,dlwrf_sfc,sunelev) 
{
  #  ulwrf_sfc     LONG Up from surface
  #  dlwrf_sfc     LONG Down from atmosphere
  #  uswrf_sfc    SHORT reflected from surface
  #  rdiff            SHORT diffuse
  #  uswrf_sfc    SHORT from above
  #  csdsf_sfc    SHORT clear sky from above used for diffuse.
  
  rdiff=diffuse_model(csdsf_sfc,dswrf_sfc)
  
  proj=projman(sunelev)
  
  sigr = 17636684.30; # Reverse Stefan Boltzmann constant.
  fa = 0.5;           # un-shadowed plain is assumed with solid angles  fa of the surface and the sky
  ep = 0.97;          # absorptance (dimensionless) of the body surface (clothing and skin).
  effsw = 0.7;        # Effective SW
  efflw = 1.0;        # Effective LW
  corr = 0.75;        # Correction for high reflection
  fs = effsw/ep;
  fl = efflw;
  return((sigr*(fl*(fa*ulwrf_sfc +fa*dlwrf_sfc)+fs*(fa*corr*uswrf_sfc+proj*(uswrf_sfc)))**0.25-273.16)) 
}

# metabolismo (W) in funzione della temperatura dell'aria
metabolism=function(t)
{
  return (-3.0909 * t + 203.64); 
}

# pressione alla quota del terreno
pheight=function(press,topo)
{
  pressalt= press * (1-(2.25577*(0.00001)*topo))**5.25588;
  return(pressalt)
}

# funzione di errore (da pnorm)
erf <- function(x) 2 * pnorm(x * sqrt(2)) - 1

# Estimating population heat exposure and impacts on working people in conjunction with climate change
# Tord Kjellstrom  & Chris Freyberg & Bruno Lemke & Matthias Otto & David Briggs
# Int J Biometeorol (2018) 62:291-306 DOI 10.1007/s00484-017-1407-0
# rBiometeo::lost_productivity

# vento da 10 m a 2 m con profilo logaritmico (rugosita' 0.01 m)
reducewind=function(x,ref=10,fin=2) (x*1/(log(ref/0.01)/log(fin/0.01)))

# utci vento ? a 10 m 
# wbgt vento a 2m ridotto see Brode et al, 2011

# posizione del sole (algoritmo completo)
sun_position <- function(year, month, day, hour=12, min=0, sec=0,
                        lat=46.5, long=6.5) {
  
  twopi <- 2 * pi
  deg2rad <- pi / 180
  
  # Get day of the year, e.g. Feb 1 = 32, Mar 1 = 61 on leap years
  month.days <- c(0,31,28,31,30,31,30,31,31,30,31,30)
  day <- day + cumsum(month.days)[month]
  leapdays <- year %% 4 == 0 & (year %% 400 == 0 | year %% 100 != 0) & 
    day >= 60 & !(month==2 & day==60)
  day[leapdays] <- day[leapdays] + 1
  
  # Get Julian date - 2400000
  hour <- hour + min / 60 + sec / 3600 # hour plus fraction
  delta <- year - 1949
  leap <- trunc(delta / 4) # former leapyears
  jd <- 32916.5 + delta * 365 + leap + day + hour / 24
  
  # The input to the Atronomer's almanach is the difference between
  # the Julian date and JD 2451545.0 (noon, 1 January 2000)
  time <- jd - 51545.
  
  # Ecliptic coordinates
  
  # Mean longitude
  mnlong <- 280.460 + .9856474 * time
  mnlong <- mnlong %% 360
  mnlong[mnlong < 0] <- mnlong[mnlong < 0] + 360
  
  # Mean anomaly
  mnanom <- 357.528 + .9856003 * time
  mnanom <- mnanom %% 360
  mnanom[mnanom < 0] <- mnanom[mnanom < 0] + 360
  mnanom <- mnanom * deg2rad
  
  # Ecliptic longitude and obliquity of ecliptic
  eclong <- mnlong + 1.915 * sin(mnanom) + 0.020 * sin(2 * mnanom)
  eclong <- eclong %% 360
  eclong[eclong < 0] <- eclong[eclong < 0] + 360
  oblqec <- 23.439 - 0.0000004 * time
  eclong <- eclong * deg2rad
  oblqec <- oblqec * deg2rad
  
  # Celestial coordinates
  # Right ascension and declination
  num <- cos(oblqec) * sin(eclong)
  den <- cos(eclong)
  ra <- atan(num / den)
  ra[den < 0] <- ra[den < 0] + pi
  ra[den >= 0 & num < 0] <- ra[den >= 0 & num < 0] + twopi
  dec <- asin(sin(oblqec) * sin(eclong))
  
  # Local coordinates
  # Greenwich mean sidereal time
  gmst <- 6.697375 + .0657098242 * time + hour
  gmst <- gmst %% 24
  gmst[gmst < 0] <- gmst[gmst < 0] + 24.
  
  # Local mean sidereal time
  lmst <- gmst + long / 15.
  lmst <- lmst %% 24.
  lmst[lmst < 0] <- lmst[lmst < 0] + 24.
  lmst <- lmst * 15. * deg2rad
  
  # Hour angle
  ha <- lmst - ra
  ha[ha < -pi] <- ha[ha < -pi] + twopi
  ha[ha > pi] <- ha[ha > pi] - twopi
  
  # Latitude to radians
  lat <- lat * deg2rad
  
  # Azimuth and elevation
  el <- asin(sin(dec) * sin(lat) + cos(dec) * cos(lat) * cos(ha))
  az <- asin(-cos(dec) * sin(ha) / cos(el))
  
  # For logic and names, see Spencer, J.W. 1989. Solar Energy. 42(4):353
  cosAzPos <- (0 <= sin(dec) - sin(el) * sin(lat))
  sinAzNeg <- (sin(az) < 0)
  az[cosAzPos & sinAzNeg] <- az[cosAzPos & sinAzNeg] + twopi
  az[!cosAzPos] <- pi - az[!cosAzPos]
  
  # if (0 < sin(dec) - sin(el) * sin(lat)) {
  #     if(sin(az) < 0) az <- az + twopi
  # } else {
  #     az <- pi - az
  # }
  
  
  el <- el / deg2rad
  az <- az / deg2rad
  lat <- lat / deg2rad
  
  return(list(elevation=el, azimuth=az))
}

# posizione del sole senza correzione per la rifrazione
sunposition_norefrac=function (timenow, lat, long) 
{
    time = as.POSIXlt(timenow, "GMT")
    year = as.numeric(format(time, "%Y"))
    hour = as.numeric(format(time, "%H"))
    day = as.numeric(format(time, "%d"))
    month = as.numeric(format(time, "%m"))
    min = as.numeric(format(time, "%M"))
    sec = as.numeric(format(time, "%S"))
    twopi <- 2 * pi
    deg2rad <- pi/180
    month.days <- c(0, 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 
        30)
    day <- day + cumsum(month.days)[month]
    leapdays <- year%%4 == 0 & (year%%400 == 0 | year%%100 != 
        0) & day >= 60 & !(month == 2 & day == 60)
    day[leapdays] <- day[leapdays] + 1
    hour <- hour + min/60 + sec/3600
    delta <- year - 1949
    leap <- trunc(delta/4)
    jd <- 32916.5 + delta * 365 + leap + day + hour/24
    time <- jd - 51545
    mnlong <- 280.46 + 0.9856474 * time
    mnlong <- mnlong%%360
    mnlong[mnlong < 0] <- mnlong[mnlong < 0] + 360
    mnanom <- 357.528 + 0.9856003 * time
    mnanom <- mnanom%%360
    mnanom[mnanom < 0] <- mnanom[mnanom < 0] + 360
    mnanom <- mnanom * deg2rad
    eclong <- mnlong + 1.915 * sin(mnanom) + 0.02 * sin(2 * mnanom)
    eclong <- eclong%%360
    eclong[eclong < 0] <- eclong[eclong < 0] + 360
    oblqec <- 23.439 - 4e-07 * time
    eclong <- eclong * deg2rad
    oblqec <- oblqec * deg2rad
    num <- cos(oblqec) * sin(eclong)
    den <- cos(eclong)
    ra <- atan(num/den)
    ra[den < 0] <- ra[den < 0] + pi
    ra[den >= 0 & num < 0] <- ra[den >= 0 & num < 0] + twopi
    dec <- asin(sin(oblqec) * sin(eclong))
    gmst <- 6.697375 + 0.0657098242 * time + hour
    gmst <- gmst%%24
    gmst[gmst < 0] <- gmst[gmst < 0] + 24
    lmst <- gmst + long/15
    lmst <- lmst%%24
    lmst[lmst < 0] <- lmst[lmst < 0] + 24
    lmst <- lmst * 15 * deg2rad
    ha <- lmst - ra
    ha[ha < -pi] <- ha[ha < -pi] + twopi
    ha[ha > pi] <- ha[ha > pi] - twopi
    lat <- lat * deg2rad
    el <- asin(sin(dec) * sin(lat) + cos(dec) * cos(lat) * cos(ha))
    az <- asin(-cos(dec) * sin(ha)/cos(el))
    cosAzPos <- (0 <= sin(dec) - sin(el) * sin(lat))
    sinAzNeg <- (sin(az) < 0)
    az[cosAzPos & sinAzNeg] <- az[cosAzPos & sinAzNeg] + twopi
    az[!cosAzPos] <- pi - az[!cosAzPos]
    el <- el/deg2rad
    az <- az/deg2rad
    te = tan(degtorad(el))
  #  refractionCorrection = 0
  #  refractionCorrection = ifelse(el > 85, 0, 58.1/te - 0.07/(te * 
  #      te * te) + 8.6e-05/(te * te * te * te * te))
  #  if (el < 5 && el > -0.575) {
  #      refractionCorrection = 1735 + el * (-518.2 + el * (103.4 + 
  #          el * (-12.79 + el * 0.711)))
  #  }
  #  refractionCorrection = refractionCorrection/3600
    solarZen = (90 - el) #- refractionCorrection
    return(list(elevation = el, azimuth = az, solarzen = solarZen))
}