; ==============================================================
; Servo sur 08M2 — PICAXE-08M2
; produit par µStudio à partir des blocs et du grafcet (version complète : suivi en direct)
; Horloge : 16 MHz. Les durées se comptent en centièmes de seconde.
; ==============================================================
#picaxe 08M2
#no_data				; l'EEPROM n'est pas effacée au téléchargement

; ---- variables de travail de µStudio (ne pas les utiliser ailleurs)
; w13, w12, w5 : calculs     w11 : résultat du bloc en cours     b13 : octet de travail
; w10 : horloge en centièmes de seconde     w9, w8, w7, b12 : réglage de l'horloge
; variables libres pour du code écrit à la main : w2 à w4

; ---- valeurs des blocs, rangées en mémoire vive (2 octets : lire avec « peek adresse, word w… »)
symbol v_curseur1 = 28		; Curseur (Réglage)
symbol suivi_t = 30		; dernier envoi du suivi

demarrage:
  setfreq m16
  bptr = 28			; mémoire des blocs à zéro
  do
    @bptrinc = 0
  loop until bptr > 31
  w8 = 61		; durée estimée d'un tour, en seizièmes de ms (recalée chaque seconde)
  b12 = time & 255
  w13 = 90
  poke v_curseur1, word w13
  servo C.2, 150	; démarre les impulsions (toutes les 20 ms)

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

  ; --- Servomoteur (C.2) : servo1
  peek v_curseur1, word w13
  w11 = w13 max 180 * 100 / 180 + 100	; angle -> impulsion (centièmes de ms)
  servopos C.2, w11

  ; ---- suivi en direct : µStudio lit cette trame par le câble de téléchargement
  peek suivi_t, word w13
  w12 = w10 - w13
  if w12 >= 30 then
    w13 = w10
    poke suivi_t, word w13
    sertxd(165, 90, 3, 0, b0, b1, b2, b3)	; en-tête, signature, bits du grafcet
    bptr = 28
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc)
  endif
  goto principal
