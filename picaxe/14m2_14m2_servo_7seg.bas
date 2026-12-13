; ==============================================================
; Essai — PICAXE-14M2
; produit par µStudio à partir des blocs et du grafcet (version complète : suivi en direct)
; Horloge : 16 MHz. Les durées se comptent en centièmes de seconde.
; ==============================================================
#picaxe 14M2
#no_data				; l'EEPROM n'est pas effacée au téléchargement

; ---- variables de travail de µStudio (ne pas les utiliser ailleurs)
; w13, w12, w5 : calculs     w11 : résultat du bloc en cours     b13 : octet de travail
; w10 : horloge en centièmes de seconde     w9, w8, w7, b12 : réglage de l'horloge
; variables libres pour du code écrit à la main : w2 à w4

; ---- valeurs des blocs, rangées en mémoire vive (2 octets : lire avec « peek adresse, word w… »)
symbol v_curseur1 = 28		; Curseur (Réglage)
symbol v_clig1 = 30		; Clignotant (1000 ms)
symbol v_cpt1 = 32		; Compteur (objectif 9)
symbol v_cpt1_atteint = 34		; Compteur (objectif 9) : Atteint
symbol d_clig1 = 36		; instant de départ de clig1
symbol p_cpt1_plus = 38		; valeur précédente de « Compter »
symbol p_cpt1_moins = 39		; valeur précédente de « Décompter »
symbol suivi_t = 40		; dernier envoi du suivi

demarrage:
  setfreq m16
  low B.1, B.3, B.4, B.5, C.0, C.1, C.2	; sorties à 0 au démarrage
  bptr = 28			; mémoire des blocs à zéro
  do
    @bptrinc = 0
  loop until bptr > 41
  w8 = 221		; durée estimée d'un tour, en seizièmes de ms (recalée chaque seconde)
  b12 = time & 255
  w13 = 90
  poke v_curseur1, word w13
  servo B.2, 150	; démarre les impulsions (toutes les 20 ms)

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

  ; --- Curseur (Réglage) : curseur1
  ; valeur commandée par le tableau de bord dans la simulation (ici : 90)

  ; --- Clignotant (1000 ms) : clig1
  peek d_clig1, word w12
  w12 = w10 - w12
  w12 = w12 // 100	; position dans la période (centièmes)
  w13 = w10 - w12
  poke d_clig1, word w13	; début de la période en cours
  w11 = 0
  if w12 < 50 then
    w11 = 1
  endif
  poke v_clig1, word w11

  ; --- Servomoteur (B.2) : servo1
  peek v_curseur1, word w13
  w11 = w13 max 180 * 150 / 180 + 75	; angle -> impulsion (centièmes de ms)
  servopos B.2, w11

  ; --- Compteur (objectif 9) : cpt1
  peek v_cpt1, word w11
  peek v_clig1, word w13
  w13 = w13 max 1
  peek p_cpt1_plus, b13
  if w13 = 1 and b13 = 0 and w11 < 65535 then
    inc w11
  endif
  poke p_cpt1_plus, b26
  w5 = 0
  if w11 >= 9 then
    w11 = 0
    w5 = 1	; objectif atteint : impulsion
  endif
  poke v_cpt1, word w11
  poke v_cpt1_atteint, word w5

  ; --- Afficheur 7 segments (1 chiffre) : seg1
  peek v_cpt1, word w13
  b13 = %01000000	; tiret si le nombre dépasse 9
  if w13 < 10 then
    lookup w13, (%00111111, %00000110, %01011011, %01001111, %01100110, %01101101, %01111101, %00000111, %01111111, %01101111), b13
  endif
  w11 = b13 & 1
  if w11 <> 0 then
    high B.1
  else
    low B.1
  endif
  w11 = b13 & 2
  if w11 <> 0 then
    high B.3
  else
    low B.3
  endif
  w11 = b13 & 4
  if w11 <> 0 then
    high B.4
  else
    low B.4
  endif
  w11 = b13 & 8
  if w11 <> 0 then
    high B.5
  else
    low B.5
  endif
  w11 = b13 & 16
  if w11 <> 0 then
    high C.0
  else
    low C.0
  endif
  w11 = b13 & 32
  if w11 <> 0 then
    high C.1
  else
    low C.1
  endif
  w11 = b13 & 64
  if w11 <> 0 then
    high C.2
  else
    low C.2
  endif

  ; ---- suivi en direct : µStudio lit cette trame par le câble de téléchargement
  peek suivi_t, word w13
  w12 = w10 - w13
  if w12 >= 30 then
    w13 = w10
    poke suivi_t, word w13
    sertxd(165, 90, 1, 0, b0, b1, b2, b3)	; en-tête, signature, bits du grafcet
    bptr = 28
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc)
  endif
  goto principal
