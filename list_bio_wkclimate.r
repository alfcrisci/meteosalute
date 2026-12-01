# LISTA per le 4 mappe orarie di RISCHIO CALDO (rkcla_*, rkshacla_*), usata da graph_fast.r.
# I quattro vettori vanno letti in parallelo (stessa posizione = stessa mappa):
# plotted_h = variabile nel NetCDF; outfiles_h = nome del file (+ _<ora>.png);
# float_class_h = "cla" legenda a classi / "float" legenda continua; textvars_h = titolo.

##########################################################################################################
# hourly 22 variables from moloch model 02 km # 


# variabili del NetCDF da disegnare
plotted_h=c("rkcla_int",
            "rkcla_nint",
            "rkshacla_int",
            "rkshacla_nint"
)

# nomi dei file di output (senza _<ora>.png)
outfiles_h=c("rkcla_int_ita",
             "rkcla_nint_ita",
             "rkshacla_int_ita",
             "rkshacla_nint_ita"
)

# tipo di legenda: cla = classi, float = valori continui
float_class_h=c("cla",
                "cla",
                "cla", 
                "cla"
)

# titoli delle mappe
textvars_h=c( "Rischio caldo al sole con attivita' fisica intensa",
              "Rischio caldo al sole con attivita' fisica moderata",
              "Rischio caldo in ombra con attivita' fisica intensa",
              "Rischio caldo in ombra con attivita' fisica moderata"
)


# length(outfiles_h)==length(textvars_h) 
# length(float_class_h)==length(plotted_h)


