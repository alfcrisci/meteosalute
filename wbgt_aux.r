# ==========================================================================================
# wbgt_aux.r - FUNZIONI PER IL RISCHIO DA CALDO SUL LAVORO (da WBGT o temperatura dell'aria)
# Superficie corporea, metabolismo, limiti di esposizione, perdita di produttivita' e
# perdita di tempo di lavoro (Kjellstrom et al.): UP/mean/LP = curva superiore/media/inferiore.
# ==========================================================================================

man_h=175; 
man_w=75;

wman_h=163; 
wman_w=60;

# Ipotizziamo che i soggetti siano acclimatati al caldo, vestiti “normalmente” 
# (cotone, senza indossare abbigliamento protettivo) 
# e che siano impegnati in una attività moderata.
# Quindi il valore soglia per l’uomo è:


Soglia_M = 28.5; # °C
Soglia_F = 29.2; #°C


# Le soglie di criticità possono essere calcolate e quindi personalizzate 
# sulla base delle caratteristiche antropometriche e dell’attività fisica, 
# differenziando tra soggetto acclimatato o non al caldo,
# sulla base di una serie di algoritmi che ho e che se vuoi possiamo implementare. 
# In sostanza potremmo pensare a un qualcosa che l'utente può personalizzarsi.
# Ad es. nella pagina iniziale si può chiedere all’utente di inserire altezza, peso e sforzo, 
# dopo di che viene fuori la previsione …
# Nel caso questo fosse possibile allora le formule da applicare sono le seguenti:
# We assessed the personalized MET by using the following formula: 

# 

Soglia_M = 28.5; # °C
Soglia_F = 29.2; #°C

# superficie corporea (m2) da altezza (cm) e peso (kg)
BSA=function(h,w) { return( (h/100)**0.725*(0.20247*(w**0.425))) }           
             
# metabolismo per livello di attivita'
met_rate=function(BSA,isolevel=1) {return(BSA*(isolevel*50))}
# limite di esposizione raccomandato (lavoratori acclimatati)
rel_acclimatized=function(met,clolevel=0) {return(56.7-(11.5*log10(met))-clolevel)}
ral_unacclimatized=function(met,clolevel=0) {return(59.9-(14.1*log10(met))-clolevel)}

# classe di rischio da WBGT
heat_risk =function(wbgt,tresh=28.5) { 
                             risk =(wbgt/tresh)
                             level_list=c("NESSUN RISCHIO","ATTENZIONE","ALLARME","EMERGENZA")  
                             colorcode_list=c("green","yellow","orange","red")   
                             colorcode_hex=c("#00ff00","#ffff00","#ffa500","#ff0000")
                             class=ifelse(risk<=0.8,1,ifelse(risk<=1,2,ifelse(risk<=1.2,3,4))) 
                             return(list(risk=risk*100,
            class=class,
            level=level_list[class],
            colorcode=colorcode_list[class],
            colorhex=colorcode_hex[class]
            ))           
              
            # RISCHIO = 80% NESSUN RISCHIO (GREEN)
            # 80% < RISCHIO = 100% ATTENZIONE (YELLOW)
            # 100% < RISCHIO = 120% ALLARME (ORANGE)
            # RISCHIO > 120% EMERGENZA (RED)
}

# mappe orarie del livello di rischio  uomo e donna standard, 
# giornaliere (06,7-12,13-18,19-24 max livello) e perdita media / massima
# mappe orarie produttività  
# numero ore ALLARME


#################################################################
# https://stackoverflow.com/questions/29067916/error-function-erfz
# (see Abramowitz and Stegun 29.2.29) and 
#   the so-called 'complementary error function'
# erfc <- function(x) 2 * pnorm(x * sqrt(2), lower = FALSE)
# ## and the inverses
# erfinv <- function (x) qnorm((1 + x)/2)/sqrt(2)
# erfcinv <- function (x) qnorm(x/2, lower = FALSE)/sqrt(2)

# funzione di errore (da pnorm)
erf <- function(x) 2 * pnorm(x * sqrt(2)) - 1

# Estimating population heat exposure and impacts on working people in conjunction with climate change
# Tord Kjellstrom  & Chris Freyberg & Bruno Lemke & Matthias Otto & David Briggs
# Int J Biometeorol (2018) 62:291-306 DOI 10.1007/s00484-017-1407-0

# perdita di produttivita' (%) da WBGT
lost_productivity =function(wbgt,tresh=33.5) {  
                  return(0.5*(1+ erf((wbgt-tresh)/(3.75*sqrt(2))))*100)
}

# https://www.r-bloggers.com/interactive-bmi-chart/


# indice di massa corporea
BMI =function(h,w) {w/((h/100)^2)}      


# BMI<18.5 : Underweight
# BMI [18.5-24.9] : Normal Weight
# BMI [25-29.9] : Overweight
# BMI >=30 : Obese
# BMI >=40 : Extremely Obese


################################################################################################
# WELL functions

################################################################################################
# Temperature-Induced Work Time Loss ( % of time) 
####################################################################################################

# perdita di tempo di lavoro indotta dalla temperatura (% del tempo), da WBGT
UP_wbgtTI_WTL=function(wbgtsun) {(57.166071-4.752305*wbgtsun+0.091365*wbgtsun^2+0.001403*wbgtsun^3)-9.4}
mean_wbgtTI_WTL=function(wbgtsun) {(29.147402-2.584945*wbgtsun+0.072177*wbgtsun^2+0.000434*wbgtsun^3)-8.0}
LP_wbgtTI_WTL=function(wbgtsun)   {(1.128733-0.417585*wbgtsun+0.052989*wbgtsun^2-0.000535*wbgtsun^3)-0.3}


################################################################################################
#  Total Work Time Loss
####################################################################################################


# perdita totale di tempo di lavoro (ore), da WBGT
UP_wbgtWTL=function(wbgtsun) {(57.166071-4.752305*wbgtsun+0.091365*wbgtsun^2+0.001403*wbgtsun^3)}
mean_wbgtWTL=function(wbgtsun) {(29.147402-2.584945*wbgtsun+0.072177*wbgtsun^2+0.000434*wbgtsun^3)}
LP_wbgtWTL=function(wbgtsun) {(1.128733-0.417585*wbgtsun+0.052989*wbgtsun^2-0.000535*wbgtsun^3)}

####################################################################################################
# Temperature-Induced Work Time Loss (h) 
####################################################################################################


# perdita di tempo di lavoro indotta dalla temperatura (% del tempo), da Ta
UP_airTI_WTL=function(tair) {( 68.127638-6.020764*tair+0.161794*tair^2-0.000382*tair^3)-9.4}
mean_airTI_WTL=function(tair) {( 42.385043-4.134546*tair+0.130371*tair^2-0.000531*tair^3)-7.1}
LP_airTI_WTL=function(tair) {(16.642447-2.248328*tair+0.098947*tair^2-0.000679*tair^3)-2.6}

####################################################################################################
# Total Work Time Loss
####################################################################################################


# perdita totale di tempo di lavoro (ore), da Ta
UP_airTWTL=function(tair) {(68.127638-6.020764*tair+0.161794*tair^2-0.000382*tair^3)}
mean_airTWTL=function(tair) {(42.385043-4.134546*tair+0.130371*tair^2-0.000531*tair^3)}
LP_airTWTL=function(tair) {(16.642447-2.248328*tair+0.098947*tair^2-0.000679*tair^3)}

####################################################################################################

