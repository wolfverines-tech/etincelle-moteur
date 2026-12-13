; Exercice 25 : voltmètre avec alarme (PICAXE-28X2, carte AXE401)
#picaxe 28X2

symbol LED      = S.13
symbol mesure   = w0
symbol mv       = w1
symbol fraction = w2
symbol tours    = b6

  adcsetup = %0000000000000001

principal:
  readadc10 0, mesure
  mv = mesure * 4
  fraction = mesure ** 58170
  mv = mv + fraction
  if mv > 4000 then            ; alarme : clignotement rapide
    toggle LED
  elseif mv > 2500 then        ; tension haute : allumée
    high LED
  else
    low LED
  endif
  inc tours
  if tours >= 5 then           ; un message toutes les 5 mesures (0,5 s)
    tours = 0
    sertxd("Tension : ", #mv, " mV", 13, 10)
  endif
  pause 100                    ; 0,1 s : la LED clignote à 5 Hz
  goto principal
