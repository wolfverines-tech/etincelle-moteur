; Voltmètre sur la carte AXE401 (PICAXE-28X2)
#picaxe 28X2

symbol LED      = S.13         ; LED de la carte (cavalier H4)
symbol mesure   = w0           ; b0 et b1
symbol mv       = w1           ; b2 et b3
symbol fraction = w2           ; b4 et b5

  adcsetup = %0000000000000001 ; S.A0 (canal 0) en entrée analogique

principal:
  readadc10 0, mesure          ; 0 à 1023 pour 0 à 5 V
  ; mV = mesure x 4,888 : 4 fois la mesure, plus 0,888 fois grâce à **
  mv = mesure * 4
  fraction = mesure ** 58170   ; mesure x 58170 / 65536 = mesure x 0,888
  mv = mv + fraction
  sertxd("Tension : ", #mv, " mV", 13, 10)
  if mv > 2500 then
    high LED
  else
    low LED
  endif
  pause 500                    ; 0,5 s à 8 MHz
  goto principal
