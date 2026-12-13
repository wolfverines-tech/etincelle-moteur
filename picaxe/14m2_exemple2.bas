; ==============================================================
; Bouton en télérupteur (PICAXE-14M2) — PICAXE-14M2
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
symbol v_entree1 = 28		; Entrée (bouton · C.3)
symbol v_telerupt1 = 30		; Télérupteur
symbol d_entree1 = 32		; instant de départ de entree1
symbol p_telerupt1 = 34		; valeur précédente de telerupt1
symbol suivi_t = 35		; dernier envoi du suivi

demarrage:
  setfreq m16
  pullup %0000100000000000	; résistances de tirage internes des entrées
  low B.1	; sorties à 0 au démarrage
  bptr = 28			; mémoire des blocs à zéro
  do
    @bptrinc = 0
  loop until bptr > 36
  w8 = 104		; durée estimée d'un tour, en seizièmes de ms (recalée chaque seconde)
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

  ; --- Télérupteur : telerupt1
  peek v_entree1, word w13
  w13 = w13 max 1
  peek p_telerupt1, b13
  if w13 = 1 and b13 = 0 then
    peek v_telerupt1, word w11
    w11 = w11 ^ 1	; front montant : on change d'état
    poke v_telerupt1, word w11
  endif
  poke p_telerupt1, b26

  ; --- Sortie (lampe · B.1) : sortie1
  peek v_telerupt1, word w13
  if w13 <> 0 then
    high B.1
  else
    low B.1
  endif

  ; ---- suivi en direct : µStudio lit cette trame par le câble de téléchargement
  peek suivi_t, word w13
  w12 = w10 - w13
  if w12 >= 30 then
    w13 = w10
    poke suivi_t, word w13
    sertxd(165, 90, 77, 0, b0, b1, b2, b3)	; en-tête, signature, bits du grafcet
    bptr = 28
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
  endif
  goto principal
