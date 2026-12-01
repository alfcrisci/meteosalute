# LISTA per le 19 mappe orarie degli INDICI BIOMETEOROLOGICI (UTCI, WBGT, windchill...), usata da graph_fast.r.
# I quattro vettori vanno letti in parallelo (stessa posizione = stessa mappa):
# plotted_h = variabile nel NetCDF; outfiles_h = nome del file (+ _<ora>.png);
# float_class_h = "cla" legenda a classi / "float" legenda continua; textvars_h = titolo.

##########################################################################################################
# hourly 


# variabili del NetCDF da disegnare
plotted_h=c("utcicla",
            "utciclasha",
            "clomin",
            "lprod",
            "lprodsha",
            "wbgttiwtlsha",
            "wbgttwtlsha",
            "wbgttiwtlsun",
            "wbgttwtlsun",
            "airtiwtl",
            "airtwtl",
            "utci",
            "windchill",
            "windcla",
            "wbgtsha",
            "wbgtsun",
            "tglob",
            "thi",
            "frostime")

# nomi dei file di output (senza _<ora>.png)
outfiles_h=c("utcicla_ita",
             "utciclasha_ita",
             "clomin_ita",
             "lprod_ita",
             "lprodsha_ita",
             "wbgttiwtlsha_ita",
             "wbgttwtlsha_ita",
             "wbgttiwtlsun_ita",
             "wbgttwtlsun_ita",
             "airtiwtl_ita",
             "airtwtl_ita",
             "utci_ita",
             "windchill_ita",
             "windchill_cla_ita",
             "wbgtsha_ita",
             "wbgtsun_ita",
             "tglob_ita",
             "thi_ita",
             "frostime_ita")  

# tipo di legenda: cla = classi, float = valori continui
float_class_h=c("cla",
                "cla",
                "float",
                "float",
                "float",
                "float",
                "float",
                "float",
                "float",
                "float",
                "float",
                "float",
                "float",
                "cla",
                "float",
                "float",
                "float",
                "float",
                "float")      


# titoli delle mappe
textvars_h=c( "Disagio termico al sole (Classi UTCI)",
              "Disagio termico in ombra (Classi UTCI)", # cla
              "Resistenza termica minima outdoor (clo)",
              "Potenziale perdita di produttivita' al sole (%)",
              "Potenziale perdita di produttivita' in ombra (%)",
              "Work Time Loss wbgt shade (%)", 
              "Total Work Time Loss wbgt shade (hours)", 
              "Work Time Loss wbgtsun (%)",
              "Total Work Time Loss wbgt sun (hours)", 
              "Work Time Loss Tair (%)",
              "Total Work Time Loss Tair(hours)",
              "UTCI (Universal Thermal Climate Index) ",
              "Windchill  index", #float
              "Classi di rischio congelamento", #cla
              "WBGT ( Wet Bulb Globe Temperature) in ombra",
              "WBGT ( Wet Bulb Globe Temperature)  al sole",                    
              "Temperatura Globometrica",
              "THI Temperature humidity index",
              "Tempo di congelamento (min)")

##########################################################################################################





