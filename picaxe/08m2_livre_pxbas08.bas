; Minuterie d'escalier écrite à la main (PICAXE-08M2)
#picaxe 08M2

symbol BOUTON  = pinC.3        ; bouton entre C.3 et la masse
symbol LUMIERE = C.2           ; transistor ou LED + 330 ohms
symbol reste   = w1            ; secondes restantes (b2 et b3)
symbol avant   = w2            ; dernière valeur de time (b4 et b5)

  pullup %00001000             ; résistance de tirage interne sur C.3

principal:
  if BOUTON = 0 then           ; appui : on (re)part pour 30 s
    reste = 30
  endif
  if time <> avant then        ; une seconde vient de passer
    avant = time
    if reste > 0 then
      dec reste
    endif
  endif
  if reste > 0 then
    high LUMIERE
  else
    low LUMIERE
  endif
  goto principal
