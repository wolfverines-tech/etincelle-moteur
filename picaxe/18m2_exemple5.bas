; ==============================================================
; Feu tricolore en grafcet (PICAXE-18M2) — PICAXE-18M2
; produit par µStudio à partir des blocs et du grafcet (version complète : suivi en direct)
; Horloge : 16 MHz. Les durées se comptent en centièmes de seconde.
; ==============================================================
#picaxe 18M2
#no_data				; l'EEPROM n'est pas effacée au téléchargement

; ---- variables de travail de µStudio (ne pas les utiliser ailleurs)
; w13, w12, w5 : calculs     w11 : résultat du bloc en cours     b13 : octet de travail
; w10 : horloge en centièmes de seconde     w9, w8, w7, b12 : réglage de l'horloge
; variables libres pour du code écrit à la main : w2 à w4

; ---- étapes et transitions du grafcet (bits de b0 à b3)
symbol X0 = bit0		; étape 0 (initiale)
symbol X1 = bit1		; étape 1
symbol X2 = bit2		; étape 2
symbol F1 = bit3		; transition 1 franchie
symbol F2 = bit4		; transition 2 franchie
symbol F3 = bit5		; transition 3 franchie

; ---- valeurs des blocs, rangées en mémoire vive (2 octets : lire avec « peek adresse, word w… »)
symbol v_etape1 = 28		; Étape du grafcet (X0)
symbol v_etape2 = 30		; Étape du grafcet (X1)
symbol v_etape3 = 32		; Étape du grafcet (X2)
symbol deb_X0 = 34		; début de l'étape 0
symbol t_X0 = 36		; temps de l'étape 0 (centièmes)
symbol deb_X1 = 38		; début de l'étape 1
symbol t_X1 = 40		; temps de l'étape 1 (centièmes)
symbol deb_X2 = 42		; début de l'étape 2
symbol t_X2 = 44		; temps de l'étape 2 (centièmes)
symbol suivi_t = 46		; dernier envoi du suivi

demarrage:
  setfreq m16
  low B.1, B.2, B.3	; sorties à 0 au démarrage
  bptr = 28			; mémoire des blocs à zéro
  do
    @bptrinc = 0
  loop until bptr > 47
  w8 = 238		; durée estimée d'un tour, en seizièmes de ms (recalée chaque seconde)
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

  ; --- Étape du grafcet (X0) : etape1
  w11 = X0
  poke v_etape1, word w11

  ; --- Étape du grafcet (X1) : etape2
  w11 = X1
  poke v_etape2, word w11

  ; --- Étape du grafcet (X2) : etape3
  w11 = X2
  poke v_etape3, word w11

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
  ; transition 1
  F1 = X0	; étape(s) au-dessus actives ?
  if F1 = 1 then
    peek t_X0, word w12
    w5 = 0
    if X0 = 1 and w12 >= 500 then
      w5 = 1
    endif
    F1 = F1 & w5
  endif
  ; transition 2
  F2 = X1	; étape(s) au-dessus actives ?
  if F2 = 1 then
    peek t_X1, word w12
    w5 = 0
    if X1 = 1 and w12 >= 400 then
      w5 = 1
    endif
    F2 = F2 & w5
  endif
  ; transition 3
  F3 = X2	; étape(s) au-dessus actives ?
  if F3 = 1 then
    peek t_X2, word w12
    w5 = 0
    if X2 = 1 and w12 >= 150 then
      w5 = 1
    endif
    F3 = F3 & w5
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
    X0 = 1
    poke deb_X0, word w10
    w13 = 0
    poke t_X0, word w13
  endif
  ; action du grafcet sur B.1
  if X0 = 1 then
    high B.1
  else
    low B.1
  endif
  ; action du grafcet sur B.2
  if X1 = 1 then
    high B.2
  else
    low B.2
  endif
  ; action du grafcet sur B.3
  if X2 = 1 then
    high B.3
  else
    low B.3
  endif

  ; ---- suivi en direct : µStudio lit cette trame par le câble de téléchargement
  peek suivi_t, word w13
  w12 = w10 - w13
  if w12 >= 30 then
    w13 = w10
    poke suivi_t, word w13
    sertxd(165, 90, 77, 0, b0, b1, b2, b3)	; en-tête, signature, bits du grafcet
    bptr = 28
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
  endif
  goto principal

grafcet_init:				; situation de départ du grafcet
  X0 = 1
  X1 = 0
  X2 = 0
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
  return
