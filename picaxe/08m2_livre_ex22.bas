; ==============================================================
; Exercice 22 - preavis dextinction — PICAXE-08M2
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
symbol v_entree1 = 28		; Entrée (bouton · C.3)
symbol v_minut1 = 30		; Minuterie (30 s)
symbol v_minut1_reste = 32		; Minuterie (30 s) : Reste (s)
symbol v_cmp1 = 34		; Comparer (A <= 5)
symbol v_et1 = 36		; ET
symbol v_clig1 = 38		; Clignotant (500 ms)
symbol v_aiguil1 = 40		; Aiguillage
symbol d_entree1 = 42		; instant de départ de entree1
symbol d_minut1 = 44		; instant de départ de minut1
symbol p_minut1 = 46		; valeur précédente de minut1
symbol d_clig1 = 47		; instant de départ de clig1
symbol suivi_t = 49		; dernier envoi du suivi

demarrage:
  setfreq m16
  pullup %00001000	; résistances de tirage internes des entrées
  low C.2	; sorties à 0 au démarrage
  bptr = 28			; mémoire des blocs à zéro
  do
    @bptrinc = 0
  loop until bptr > 50
  w8 = 207		; durée estimée d'un tour, en seizièmes de ms (recalée chaque seconde)
  b12 = time & 255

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

  ; --- Entrée (bouton · C.3) : entree1
  w11 = pinC.3 ^ 1	; état lu sur la broche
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

  ; --- Minuterie (30 s) : minut1
  peek v_entree1, word w13
  w13 = w13 max 1
  peek p_minut1, b13
  poke p_minut1, b26
  peek v_minut1, word w11
  if w13 = 1 and b13 = 0 then
    poke d_minut1, word w10	; déclenchement
    w11 = 1
  endif
  w5 = 0
  if w11 = 1 then
    peek d_minut1, word w12
    w12 = w10 - w12
    if w12 >= 3000 then
      w11 = 0
    else
      w5 = 3000 - w12 + 99 / 100
    endif
  endif
  poke v_minut1, word w11
  poke v_minut1_reste, word w5

  ; --- Comparer (A <= 5) : cmp1
  peek v_minut1_reste, word w13
  w11 = 0
  if w13 <= 5 then
    w11 = 1
  endif
  poke v_cmp1, word w11

  ; --- ET : et1
  peek v_cmp1, word w13
  peek v_minut1, word w12
  w11 = 0
  if w13 <> 0 and w12 <> 0 then
    w11 = 1
  endif
  poke v_et1, word w11

  ; --- Clignotant (500 ms) : clig1
  peek v_et1, word w13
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

  ; --- Aiguillage : aiguil1
  peek v_et1, word w13
  if w13 <> 0 then
    peek v_clig1, word w12
    w11 = w12
  else
    peek v_minut1, word w12
    w11 = w12
  endif
  poke v_aiguil1, word w11

  ; --- Sortie (lumière · C.2) : sortie1
  peek v_aiguil1, word w13
  if w13 <> 0 then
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
    sertxd(165, 90, 210, 4, b0, b1, b2, b3)	; en-tête, signature, bits du grafcet
    bptr = 28
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
  endif
  goto principal
