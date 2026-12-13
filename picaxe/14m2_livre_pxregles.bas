; Les règles du calcul sur un PICAXE
#picaxe 14M2

  w1 = 3 + 4 * 5              ; de gauche à droite : (3 + 4) * 5
  sertxd("3 + 4 * 5 = ", #w1, 13, 10)

  b4 = 200
  b5 = 100
  w4 = b4 + b5                ; un mot va jusqu'à 65535
  b6 = b4 + b5                ; un octet repart de 0 après 255
  sertxd("dans un mot : ", #w4, "   dans un octet : ", #b6, 13, 10)

  w0 = 1000                   ; w0 est fait de b1 (poids fort) et b0
  sertxd("w0 = 1000, donc b1 = ", #b1, " et b0 = ", #b0, 13, 10)

  w5 = 7 - 9                  ; pas de nombres négatifs
  sertxd("7 - 9 = ", #w5, 13, 10)
  end
