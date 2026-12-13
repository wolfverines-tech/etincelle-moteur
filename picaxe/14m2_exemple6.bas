; LED qui clignote de plus en plus vite à chaque appui
#picaxe 14M2

symbol LED = B.1
symbol BOUTON = pinC.3	; bouton vers la masse
symbol demi = w1		; demi-période en ms (w1 = b3:b2)

  pullup %0000100000000000	; tirage interne sur C.3
  demi = 500

principal:
  toggle LED
  pause demi
  if BOUTON = 0 then		; appui
    demi = demi * 3 / 4 min 50	; plus rapide, sans descendre sous 50 ms
    sertxd("demi-periode : ", #demi, " ms", 13, 10)
    do : loop while BOUTON = 0	; attendre le relâchement
  endif
  goto principal
