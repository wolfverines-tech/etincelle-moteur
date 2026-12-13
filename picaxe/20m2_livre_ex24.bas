; ==============================================================
; Exercice 24 - vert pieton clignotant — PICAXE-20M2
; produit par µStudio à partir des blocs et du grafcet (version complète : suivi en direct)
; Horloge : 16 MHz. Les durées se comptent en centièmes de seconde.
; ==============================================================
#picaxe 20M2
#no_data				; l'EEPROM n'est pas effacée au téléchargement

; ---- variables de travail de µStudio (ne pas les utiliser ailleurs)
; w13, w12, w5 : calculs     w11 : résultat du bloc en cours     b13 : octet de travail
; w10 : horloge en centièmes de seconde     w9, w8, w7, b12 : réglage de l'horloge
; variables libres pour du code écrit à la main : w2 à w4

; ---- étapes et transitions du grafcet (bits de b0 à b3)
symbol X0 = bit0		; étape 0 (initiale)
symbol X1 = bit1		; étape 1
symbol X2 = bit2		; étape 2
symbol X3 = bit3		; étape 3
symbol X4 = bit4		; étape 4
symbol F1 = bit5		; transition 1 franchie
symbol F2 = bit6		; transition 2 franchie
symbol F3 = bit7		; transition 3 franchie
symbol F4 = bit8		; transition 4 franchie
symbol F5 = bit9		; transition 5 franchie

; ---- valeurs des blocs, rangées en mémoire vive (2 octets : lire avec « peek adresse, word w… »)
symbol v_entree1 = 28		; Entrée (appel piéton · C.6)
symbol v_memo1 = 30		; Mémoire
symbol v_etape1 = 32		; Étape du grafcet (X2)
symbol v_etape2 = 34		; Étape du grafcet (X0)
symbol v_etape3 = 36		; Étape du grafcet (X1)
symbol v_signal1 = 38		; Signal du grafcet (« clignote »)
symbol v_clig1 = 40		; Clignotant (500 ms)
symbol v_ou1 = 42		; OU
symbol deb_X0 = 44		; début de l'étape 0
symbol t_X0 = 46		; temps de l'étape 0 (centièmes)
symbol deb_X1 = 48		; début de l'étape 1
symbol t_X1 = 50		; temps de l'étape 1 (centièmes)
symbol deb_X2 = 52		; début de l'étape 2
symbol t_X2 = 54		; temps de l'étape 2 (centièmes)
symbol deb_X3 = 56		; début de l'étape 3
symbol t_X3 = 58		; temps de l'étape 3 (centièmes)
symbol deb_X4 = 60		; début de l'étape 4
symbol t_X4 = 62		; temps de l'étape 4 (centièmes)
symbol d_entree1 = 64		; instant de départ de entree1
symbol d_clig1 = 66		; instant de départ de clig1
symbol suivi_t = 68		; dernier envoi du suivi

demarrage:
  setfreq m16
  pullup %0100000000000000	; résistances de tirage internes des entrées
  low B.4, B.2, B.3, B.1, B.0	; sorties à 0 au démarrage
  bptr = 28			; mémoire des blocs à zéro
  do
    @bptrinc = 0
  loop until bptr > 69
  w8 = 462		; durée estimée d'un tour, en seizièmes de ms (recalée chaque seconde)
  b12 = time & 255
  gosub grafcet_init

principal:
  ; ---- horloge en centièmes de seconde, recalée sur le compteur « time » du PICAXE
  w13 = time			; une seule lecture de time par tour (il peut changer à tout moment)
  if b26 <> b12 then	; nouvelle seconde (b26 = octet bas de w13)
    b12 = b26
    w8 = 16000 / w7 min 1	; durée d'un tour (seizièmes de ms)
    w7 = 0
    w9 = 0
  endif
  inc w7
  w12 = w9 / 160
  w10 = w13 * 100 + w12
  w9 = w9 + w8 max 15840	; temps écoulé dans la seconde (seizièmes de ms)

  ; --- Entrée (appel piéton · C.6) : entree1
  w11 = pinC.6 ^ 1	; état lu sur la broche
  peek v_entree1, word w13
  if w11 = w13 then
    poke d_entree1, word w10	; stable : on retient l'instant
  else
    peek d_entree1, word w12
    w12 = w10 - w12
    if w12 >= 3 then
      poke v_entree1, word w11
    endif
  endif

  ; --- Étape du grafcet (X2) : etape1
  w11 = X2
  poke v_etape1, word w11

  ; --- Étape du grafcet (X0) : etape2
  w11 = X0
  poke v_etape2, word w11

  ; --- Étape du grafcet (X1) : etape3
  w11 = X1
  poke v_etape3, word w11

  ; --- Signal du grafcet (« clignote ») : signal1
  w11 = 0
  if X4 = 1 then
    w11 = 1
  endif
  poke v_signal1, word w11

  ; --- Mémoire : memo1
  peek v_entree1, word w13
  if w13 <> 0 then
    w11 = 1
    poke v_memo1, word w11
  endif
  peek v_etape1, word w12
  if w12 <> 0 then
    w11 = 0
    poke v_memo1, word w11
  endif

  ; --- Clignotant (500 ms) : clig1
  peek v_signal1, word w13
  if w13 = 0 then
    poke d_clig1, word w10
    w11 = 0
  else
    peek d_clig1, word w12
    w12 = w10 - w12
    w12 = w12 // 50	; position dans la période (centièmes)
    w13 = w10 - w12
    poke d_clig1, word w13	; début de la période en cours
    w11 = 0
    if w12 < 25 then
      w11 = 1
    endif
  endif
  poke v_clig1, word w11

  ; --- OU : ou1
  peek v_etape1, word w13
  peek v_clig1, word w12
  w11 = 0
  if w13 <> 0 or w12 <> 0 then
    w11 = 1
  endif
  poke v_ou1, word w11

  ; --- Sortie (piétons vert · B.4) : sortie1
  peek v_ou1, word w13
  if w13 <> 0 then
    high B.4
  else
    low B.4
  endif

  ; === grafcet
  if X0 = 1 then
    peek deb_X0, word w12
    w12 = w10 - w12
    if w12 > 60000 then
      w12 = 60000
      w13 = w10 - 60000
      poke deb_X0, word w13
    endif
    poke t_X0, word w12
  endif
  if X1 = 1 then
    peek deb_X1, word w12
    w12 = w10 - w12
    if w12 > 60000 then
      w12 = 60000
      w13 = w10 - 60000
      poke deb_X1, word w13
    endif
    poke t_X1, word w12
  endif
  if X2 = 1 then
    peek deb_X2, word w12
    w12 = w10 - w12
    if w12 > 60000 then
      w12 = 60000
      w13 = w10 - 60000
      poke deb_X2, word w13
    endif
    poke t_X2, word w12
  endif
  if X3 = 1 then
    peek deb_X3, word w12
    w12 = w10 - w12
    if w12 > 60000 then
      w12 = 60000
      w13 = w10 - 60000
      poke deb_X3, word w13
    endif
    poke t_X3, word w12
  endif
  if X4 = 1 then
    peek deb_X4, word w12
    w12 = w10 - w12
    if w12 > 60000 then
      w12 = 60000
      w13 = w10 - 60000
      poke deb_X4, word w13
    endif
    poke t_X4, word w12
  endif
  ; transition 1
  F1 = X0	; étape(s) au-dessus actives ?
  if F1 = 1 then
    peek t_X0, word w12
    w5 = 0
    if X0 = 1 and w12 >= 800 then
      w5 = 1
    endif
    F1 = F1 & w5
    peek v_memo1, word w13
    w5 = 0
    if w13 <> 0 then
      w5 = 1
    endif
    F1 = F1 & w5
  endif
  ; transition 2
  F2 = X1	; étape(s) au-dessus actives ?
  if F2 = 1 then
    peek t_X1, word w12
    w5 = 0
    if X1 = 1 and w12 >= 200 then
      w5 = 1
    endif
    F2 = F2 & w5
  endif
  ; transition 3
  F3 = X2	; étape(s) au-dessus actives ?
  if F3 = 1 then
    peek t_X2, word w12
    w5 = 0
    if X2 = 1 and w12 >= 500 then
      w5 = 1
    endif
    F3 = F3 & w5
  endif
  ; transition 4
  F4 = X3	; étape(s) au-dessus actives ?
  if F4 = 1 then
    peek t_X3, word w12
    w5 = 0
    if X3 = 1 and w12 >= 200 then
      w5 = 1
    endif
    F4 = F4 & w5
  endif
  ; transition 5
  F5 = X4	; étape(s) au-dessus actives ?
  if F5 = 1 then
    peek t_X4, word w12
    w5 = 0
    if X4 = 1 and w12 >= 300 then
      w5 = 1
    endif
    F5 = F5 & w5
  endif
  ; évolution
  if F1 = 1 then
    X0 = 0
  endif
  if F2 = 1 then
    X1 = 0
  endif
  if F3 = 1 then
    X2 = 0
  endif
  if F4 = 1 then
    X3 = 0
  endif
  if F5 = 1 then
    X4 = 0
  endif
  if F1 = 1 then
    X1 = 1
    poke deb_X1, word w10
    w13 = 0
    poke t_X1, word w13
  endif
  if F2 = 1 then
    X2 = 1
    poke deb_X2, word w10
    w13 = 0
    poke t_X2, word w13
  endif
  if F3 = 1 then
    X4 = 1
    poke deb_X4, word w10
    w13 = 0
    poke t_X4, word w13
  endif
  if F4 = 1 then
    X0 = 1
    poke deb_X0, word w10
    w13 = 0
    poke t_X0, word w13
  endif
  if F5 = 1 then
    X3 = 1
    poke deb_X3, word w10
    w13 = 0
    poke t_X3, word w13
  endif
  ; action du grafcet sur B.2
  if X0 = 1 then
    high B.2
  else
    low B.2
  endif
  ; action du grafcet sur B.3
  if X0 = 1 or X1 = 1 or X3 = 1 then
    high B.3
  else
    low B.3
  endif
  ; action du grafcet sur B.1
  if X1 = 1 then
    high B.1
  else
    low B.1
  endif
  ; action du grafcet sur B.0
  if X2 = 1 or X3 = 1 or X4 = 1 then
    high B.0
  else
    low B.0
  endif

  ; ---- suivi en direct : µStudio lit cette trame par le câble de téléchargement
  peek suivi_t, word w13
  w12 = w10 - w13
  if w12 >= 30 then
    w13 = w10
    poke suivi_t, word w13
    sertxd(165, 90, 210, 4, b0, b1, b2, b3)	; en-tête, signature, bits du grafcet
    bptr = 28
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
  endif
  goto principal

grafcet_init:				; situation de départ du grafcet
  X0 = 1
  X1 = 0
  X2 = 0
  X3 = 0
  X4 = 0
  w13 = w10
  poke deb_X0, word w13
  w13 = 0
  poke t_X0, word w13
  w13 = w10
  poke deb_X1, word w13
  w13 = 0
  poke t_X1, word w13
  w13 = w10
  poke deb_X2, word w13
  w13 = 0
  poke t_X2, word w13
  w13 = w10
  poke deb_X3, word w13
  w13 = 0
  poke t_X3, word w13
  w13 = w10
  poke deb_X4, word w13
  w13 = 0
  poke t_X4, word w13
  return
