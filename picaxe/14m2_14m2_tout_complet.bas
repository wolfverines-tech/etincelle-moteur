; ==============================================================
; Essai — PICAXE-14M2
; produit par µStudio à partir des blocs et du grafcet (version complète : suivi en direct)
; Horloge : 16 MHz. Les durées se comptent en centièmes de seconde.
; ==============================================================
#picaxe 14M2

; ---- variables de travail de µStudio (ne pas les utiliser ailleurs)
; w13, w12, w5 : calculs     w11 : résultat du bloc en cours     b13 : octet de travail
; w10 : horloge en centièmes de seconde     w9, w8, w7, b12 : réglage de l'horloge
; variables libres pour du code écrit à la main : w2 à w4

; ---- étapes et transitions du grafcet (bits de b0 à b3)
symbol X1 = bit0		; étape 1 (initiale)
symbol X2 = bit1		; étape 2
symbol X3 = bit2		; étape 3
symbol F1 = bit3		; transition 1 franchie
symbol F2 = bit4		; transition 2 franchie
symbol F3 = bit5		; transition 3 franchie

; ---- valeurs des blocs, rangées en mémoire vive (2 octets : lire avec « peek adresse, word w… »)
symbol v_entree1 = 28		; Entrée (C.3)
symbol v_ana1 = 30		; Entrée analogique (B.3)
symbol v_clig1 = 32		; Clignotant (600 ms)
symbol v_et1 = 34		; ET
symbol v_ou1 = 36		; OU
symbol v_non1 = 38		; NON
symbol v_oux1 = 40		; OU exclusif
symbol v_telerupt1 = 42		; Télérupteur
symbol v_memo1 = 44		; Mémoire
symbol v_fmont1 = 46		; Front montant
symbol v_fdesc1 = 48		; Front descendant
symbol v_retardon1 = 50		; Retard à l'allumage (1.5 s)
symbol v_retardon1_reste = 52		; Retard à l'allumage (1.5 s) : Reste (s)
symbol v_retardoff1 = 54		; Retard à l'extinction (2.5 s)
symbol v_minut1 = 56		; Minuterie (4 s)
symbol v_minut1_reste = 58		; Minuterie (4 s) : Reste (s)
symbol v_cmp1 = 60		; Comparer (A <= 300)
symbol v_cpt1 = 62		; Compteur (objectif 4)
symbol v_cpt1_atteint = 64		; Compteur (objectif 4) : Atteint
symbol v_calc1 = 66		; Opération (+ 1)
symbol v_calc2 = 68		; Opération (÷ 1)
symbol v_calc3 = 70		; Opération (min 1)
symbol v_calc4 = 72		; Opération (× 1)
symbol v_echelle1 = 74		; Mise à l'échelle (100…900 → 200…0)
symbol v_echelle2 = 76		; Mise à l'échelle (0…1023 → 0…2000)
symbol v_aiguil1 = 78		; Aiguillage
symbol v_bouton1 = 80		; Bouton poussoir (Bouton)
symbol v_inter1 = 82		; Interrupteur (Marche)
symbol v_curseur1 = 84		; Curseur (Réglage)
symbol v_eeprom1 = 86		; Mémoire EEPROM (adresse 10)
symbol v_etape1 = 88		; Étape du grafcet (X2)
symbol v_etape1_t = 90		; Étape du grafcet (X2) : Temps (s)
symbol v_signal1 = 92		; Signal du grafcet (« fin »)
symbol v_code1 = 94		; Code BASIC (6 ligne(s))
symbol deb_X2 = 96		; début de l'étape 2
symbol t_X2 = 98		; temps de l'étape 2 (centièmes)
symbol prec_g1 = 100		; valeur précédente pour un front
symbol d_entree1 = 101		; instant de départ de entree1
symbol d_clig1 = 103		; instant de départ de clig1
symbol p_fmont1 = 105		; valeur précédente de fmont1
symbol p_fdesc1 = 106		; valeur précédente de fdesc1
symbol d_retardon1 = 107		; instant de départ de retardon1
symbol d_retardoff1 = 109		; instant de départ de retardoff1
symbol p_telerupt1 = 111		; valeur précédente de telerupt1
symbol d_minut1 = 112		; instant de départ de minut1
symbol p_minut1 = 114		; valeur précédente de minut1
symbol p_cpt1_plus = 115		; valeur précédente de « Compter »
symbol p_cpt1_moins = 116		; valeur précédente de « Décompter »
symbol p_ginit1 = 117		; valeur précédente de ginit1
symbol p_eeprom1 = 118		; valeur précédente de eeprom1
symbol suivi_t = 119		; dernier envoi du suivi

demarrage:
  setfreq m16
  pullup %0000100000000000	; résistances de tirage internes des entrées
  low B.1, B.2, B.5, C.1	; sorties à 0 au démarrage
  pwmout pwmdiv16, C.2, 124, 0	; PWM à 2000 Hz
  bptr = 28			; mémoire des blocs à zéro
  do
    @bptrinc = 0
  loop until bptr > 120
  w8 = 951		; durée estimée d'un tour, en seizièmes de ms (recalée chaque seconde)
  b12 = time & 255
  w13 = 1
  poke v_inter1, word w13
  w13 = 40
  poke v_curseur1, word w13
  w13 = 65286		; comme si l'entrée était à 0 depuis longtemps
  poke d_retardoff1, word w13
  read 10, b26, b27	; eeprom1 : valeur gardée dans l'EEPROM
  if w13 = 65535 then	; rien d'enregistré encore
    w13 = 3
  endif
  poke v_eeprom1, word w13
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

  ; --- Entrée (C.3) : entree1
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

  ; --- Entrée analogique (B.3) : ana1
  readadc10 B.3, w11
  poke v_ana1, word w11

  ; --- Valeur fixe (5) : bloc1

  ; --- Clignotant (600 ms) : clig1
  peek d_clig1, word w12
  w12 = w10 - w12
  w12 = w12 // 60	; position dans la période (centièmes)
  w13 = w10 - w12
  poke d_clig1, word w13	; début de la période en cours
  w11 = 0
  if w12 < 18 then
    w11 = 1
  endif
  poke v_clig1, word w11

  ; --- Bouton poussoir (Bouton) : bouton1
  ; valeur commandée par le tableau de bord dans la simulation (ici : 0)

  ; --- Interrupteur (Marche) : inter1
  ; valeur commandée par le tableau de bord dans la simulation (ici : 1)

  ; --- Curseur (Réglage) : curseur1
  ; valeur commandée par le tableau de bord dans la simulation (ici : 40)

  ; --- Étape du grafcet (X2) : etape1
  w11 = X2
  poke v_etape1, word w11
  peek t_X2, word w11
  w11 = w11 / 100	; secondes
  if X2 = 0 then
    w11 = 0
  endif
  poke v_etape1_t, word w11

  ; --- Signal du grafcet (« fin ») : signal1
  w11 = 0
  if X3 = 1 then
    w11 = 1
  endif
  poke v_signal1, word w11

  ; --- Front montant : fmont1
  peek v_entree1, word w13
  w13 = w13 max 1
  peek p_fmont1, b13
  w11 = 0
  if w13 = 1 and b13 = 0 then
    w11 = 1
  endif
  poke p_fmont1, b26
  poke v_fmont1, word w11

  ; --- Front descendant : fdesc1
  peek v_entree1, word w13
  w13 = w13 max 1
  peek p_fdesc1, b13
  w11 = 0
  if w13 = 0 and b13 = 1 then
    w11 = 1
  endif
  poke p_fdesc1, b26
  poke v_fdesc1, word w11

  ; --- Retard à l'allumage (1.5 s) : retardon1
  peek v_entree1, word w13
  if w13 = 0 then
    poke d_retardon1, word w10	; entrée à 0 : on repart de zéro
    w11 = 0
    poke v_retardon1, word w11
    w11 = 0
    poke v_retardon1_reste, word w11
  else
    peek d_retardon1, word w12
    w12 = w10 - w12
    w11 = 0
    if w12 >= 150 then
      w11 = 1
      w12 = 150
      w13 = w10 - 150
      poke d_retardon1, word w13	; reste au bout de la durée
    endif
    poke v_retardon1, word w11
    w11 = 150 - w12 + 99 / 100	; secondes restantes (arrondi au-dessus)
    poke v_retardon1_reste, word w11
  endif

  ; --- Retard à l'extinction (2.5 s) : retardoff1
  peek v_entree1, word w13
  if w13 <> 0 then
    poke d_retardoff1, word w10	; entrée à 1 : la durée repart de zéro
    w11 = 1
    poke v_retardoff1, word w11
  else
    peek d_retardoff1, word w12
    w12 = w10 - w12
    w11 = 0
    if w12 < 250 then
      w11 = 1
    else
      w12 = 250
      w13 = w10 - 250
      poke d_retardoff1, word w13
    endif
    poke v_retardoff1, word w11
  endif

  ; --- Comparer (A <= 300) : cmp1
  peek v_ana1, word w13
  w11 = 0
  if w13 <= 300 then
    w11 = 1
  endif
  poke v_cmp1, word w11

  ; --- Mise à l'échelle (100…900 → 200…0) : echelle1
  peek v_ana1, word w13
  w12 = 0
  if w13 > 100 then
    w12 = w13 - 100
  endif
  w12 = w12 max 800	; ne pas dépasser la plage d'entrée
  ; écart × 0,25 (calcul entier : ** donne la partie haute du produit)
  w11 = w12 ** 16384
  w13 = w12 * 16384	; partie basse = reste de la division
  if w13 >= 32768 then
    inc w11	; arrondi au plus proche
  endif
  w13 = w11
  w11 = 0
  if w13 < 200 then
    w11 = 200 - w13
  endif
  poke v_echelle1, word w11

  ; --- Mise à l'échelle (0…1023 → 0…2000) : echelle2
  peek v_ana1, word w13
  w12 = 0
  if w13 > 0 then
    w12 = w13 - 0
  endif
  w12 = w12 max 1023	; ne pas dépasser la plage d'entrée
  ; écart × 1,955 (calcul entier : ** donne la partie haute du produit)
  w5 = w12 ** 1
  w11 = w12 * 1
  w13 = w12 ** 62589
  w11 = w11 + w13
  if w11 < w13 then
    w5 = 1
  endif
  w13 = w12 * 62589
  if w13 >= 32768 and w11 < 65535 then
    inc w11
  endif
  if w5 > 0 then
    w11 = 65535
  endif
  poke v_echelle2, word w11

  ; --- Opération (+ 1) : calc1
  peek v_ana1, word w13
  w11 = w13 + 5
  if w11 < w13 then
    w11 = 65535	; dépassement : on reste au maximum
  endif
  poke v_calc1, word w11

  ; --- Opération (× 1) : calc4
  peek v_ana1, word w13
  w5 = w13 ** 5	; partie haute du produit
  w11 = w13 * 5
  if w5 > 0 then
    w11 = 65535	; dépassement : on reste au maximum
  endif
  poke v_calc4, word w11

  ; --- ET : et1
  peek v_entree1, word w13
  peek v_clig1, word w12
  w11 = 0
  if w13 <> 0 and w12 <> 0 then
    w11 = 1
  endif
  poke v_et1, word w11

  ; --- OU : ou1
  peek v_entree1, word w13
  peek v_bouton1, word w12
  w11 = 0
  if w13 <> 0 or w12 <> 0 then
    w11 = 1
  endif
  poke v_ou1, word w11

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
  peek v_bouton1, word w12
  if w12 <> 0 then
    w11 = 0
    poke v_telerupt1, word w11
  endif

  ; --- Minuterie (4 s) : minut1
  peek v_entree1, word w13
  w13 = w13 max 1
  peek p_minut1, b13
  poke p_minut1, b26
  peek v_minut1, word w11
  if w13 = 1 and b13 = 0 and w11 = 0 then
    poke d_minut1, word w10	; déclenchement
    w11 = 1
  endif
  peek v_bouton1, word w13
  if w13 <> 0 then
    w11 = 0
  endif
  w5 = 0
  if w11 = 1 then
    peek d_minut1, word w12
    w12 = w10 - w12
    if w12 >= 400 then
      w11 = 0
    else
      w5 = 400 - w12 + 99 / 100
    endif
  endif
  poke v_minut1, word w11
  poke v_minut1_reste, word w5

  ; --- Compteur (objectif 4) : cpt1
  peek v_cpt1, word w11
  peek v_entree1, word w13
  w13 = w13 max 1
  peek p_cpt1_plus, b13
  if w13 = 1 and b13 = 0 and w11 < 65535 then
    inc w11
  endif
  poke p_cpt1_plus, b26
  w5 = 0
  if w11 >= 4 then
    w11 = 0
    w5 = 1	; objectif atteint : impulsion
  endif
  peek v_bouton1, word w13
  if w13 <> 0 then
    w11 = 0
  endif
  poke v_cpt1, word w11
  poke v_cpt1_atteint, word w5

  ; --- Réinitialiser le grafcet : ginit1
  peek v_bouton1, word w13
  w13 = w13 max 1
  peek p_ginit1, b13
  poke p_ginit1, b26
  if w13 = 1 and b13 = 0 then
    gosub grafcet_init
  endif

  ; --- Opération (÷ 1) : calc2
  peek v_ana1, word w13
  peek v_curseur1, word w12
  w11 = 0
  if w12 <> 0 then
    w11 = w13 / w12
  endif
  poke v_calc2, word w11

  ; --- Opération (min 1) : calc3
  peek v_ana1, word w13
  peek v_curseur1, word w12
  w11 = w13 max w12	; « max » du PICAXE = valeur plafonnée, donc le plus petit des deux
  poke v_calc3, word w11

  ; --- Sortie variable (PWM) (C.2) : pwm1
  peek v_curseur1, word w13
  w11 = w13 max 100 * 125 / 25	; % -> rapport cyclique (0 à 500)
  pwmduty C.2, w11

  ; --- Mémoire : memo1
  peek v_fmont1, word w13
  if w13 <> 0 then
    w11 = 1
    poke v_memo1, word w11
  endif
  peek v_fdesc1, word w12
  if w12 <> 0 then
    w11 = 0
    poke v_memo1, word w11
  endif

  ; --- Sortie (B.1) : sortie1
  peek v_retardon1, word w13
  if w13 <> 0 then
    high B.1
  else
    low B.1
  endif

  ; --- Code BASIC (6 ligne(s)) : code1
  peek v_calc1, word w13
  peek v_etape1_t, word w12
  peek v_code1, word w11
  w11 = w13 + w12
  code1_boucle:
  if w11 > 10 then
  w11 = w11 - 10
  goto code1_boucle
  endif
  poke v_code1, word w11

  ; --- NON : non1
  peek v_et1, word w13
  w11 = 0
  if w13 = 0 then
    w11 = 1
  endif
  poke v_non1, word w11

  ; --- OU exclusif : oux1
  peek v_ou1, word w13
  w13 = w13 max 1
  peek v_inter1, word w12
  w12 = w12 max 1
  w11 = w13 ^ w12
  poke v_oux1, word w11

  ; --- Aiguillage : aiguil1
  peek v_telerupt1, word w13
  if w13 <> 0 then
    peek v_echelle1, word w12
    w11 = w12
  else
    peek v_curseur1, word w12
    w11 = w12
  endif
  poke v_aiguil1, word w11

  ; --- Sortie (B.2) : sortie2
  peek v_minut1, word w13
  if w13 <> 0 then
    low B.2
  else
    high B.2
  endif

  ; --- Mémoire EEPROM (adresse 10) : eeprom1
  peek v_fmont1, word w13
  w13 = w13 max 1
  peek p_eeprom1, b13
  poke p_eeprom1, b26
  peek v_cpt1, word w12
  peek v_eeprom1, word w11
  if w13 = 1 and b13 = 0 then
    write 10, b24, b25	; enregistre la valeur (2 octets)
    w11 = w12
    poke v_eeprom1, word w11
  endif

  ; === grafcet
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
  F1 = X1	; étape(s) au-dessus actives ?
  if F1 = 1 then
    peek v_entree1, word w13
    peek prec_g1, b13
    w5 = 0
    if w13 <> 0 and b13 = 0 then
      w5 = 1
    endif
    F1 = F1 & w5
  endif
  ; transition 2
  F2 = X2	; étape(s) au-dessus actives ?
  if F2 = 1 then
    w5 = 0
    peek t_X2, word w12
    if X2 = 1 and w12 >= 250 then
      w5 = 1
    endif
    peek v_entree1, word w13
    peek prec_g1, b13
    if w13 = 0 and b13 = 1 then
      w5 = 1
    endif
    F2 = w5
  endif
  ; transition 3
  F3 = X3	; étape(s) au-dessus actives ?
  if F3 = 1 then
    peek v_entree1, word w13
    w5 = 0
    if w13 = 0 then
      w5 = 1
    endif
    F3 = F3 & w5
    w5 = 0
    if X3 = 1 then
      w5 = 1
    endif
    F3 = F3 & w5
  endif
  peek v_entree1, word w13
  b13 = 0
  if w13 <> 0 then
    b13 = 1
  endif
  poke prec_g1, b13
  ; évolution
  if F1 = 1 then
    X1 = 0
  endif
  if F2 = 1 then
    X2 = 0
  endif
  if F3 = 1 then
    X3 = 0
  endif
  if F1 = 1 then
    X2 = 1
    poke deb_X2, word w10
    w13 = 0
    poke t_X2, word w13
  endif
  if F2 = 1 then
    X3 = 1
  endif
  if F3 = 1 then
    X1 = 1
  endif
  ; action du grafcet sur B.5
  if X2 = 1 then
    high B.5
  else
    low B.5
  endif
  ; action du grafcet sur C.1
  if X3 = 1 then
    low C.1
  else
    high C.1
  endif
  ; code de l'étape 2
  if X2 = 1 then
    w2 = w2 + 1
    if w2 > 100 then
    w2 = 0
    endif
  endif

  ; ---- suivi en direct : µStudio lit cette trame par le câble de téléchargement
  peek suivi_t, word w13
  w12 = w10 - w13
  if w12 >= 30 then
    w13 = w10
    poke suivi_t, word w13
    sertxd(165, 90, 90, 90, b0, b1, b2, b3)	; en-tête, signature, bits du grafcet
    bptr = 28
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
  endif
  goto principal

grafcet_init:				; situation de départ du grafcet
  X1 = 1
  X2 = 0
  X3 = 0
  w13 = w10
  poke deb_X2, word w13
  w13 = 0
  poke t_X2, word w13
  return

; ---- EEPROM : 255, 255 = « rien d'enregistré » (écrit à chaque téléchargement)
eeprom 10, (255, 255)		; eeprom1
