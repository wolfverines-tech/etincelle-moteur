; ==============================================================
; Essai — PICAXE-28X2 (carte AXE401)
; produit par µStudio à partir des blocs et du grafcet (version complète : suivi en direct)
; Horloge : 16 MHz. Les durées se comptent en centièmes de seconde.
; ==============================================================
#picaxe 28X2

; ---- variables de travail de µStudio (ne pas les utiliser ailleurs)
; w27, w26, w24 : calculs     w25 : résultat du bloc en cours     b46 : octet de travail
; timer : horloge en centièmes de seconde (settimer)
; variables libres pour du code écrit à la main : w2 à w19

; ---- étapes et transitions du grafcet (bits de b0 à b3)
symbol X1 = bit0		; étape 1 (initiale)
symbol X2 = bit1		; étape 2
symbol X3 = bit2		; étape 3
symbol F1 = bit3		; transition 1 franchie
symbol F2 = bit4		; transition 2 franchie
symbol F3 = bit5		; transition 3 franchie

; ---- valeurs des blocs, rangées en mémoire vive (2 octets : lire avec « peek adresse, word w… »)
symbol v_entree1 = 56		; Entrée (S.2)
symbol v_ana1 = 58		; Entrée analogique (S.A0)
symbol v_clig1 = 60		; Clignotant (600 ms)
symbol v_et1 = 62		; ET
symbol v_ou1 = 64		; OU
symbol v_non1 = 66		; NON
symbol v_oux1 = 68		; OU exclusif
symbol v_telerupt1 = 70		; Télérupteur
symbol v_memo1 = 72		; Mémoire
symbol v_fmont1 = 74		; Front montant
symbol v_fdesc1 = 76		; Front descendant
symbol v_retardon1 = 78		; Retard à l'allumage (1.5 s)
symbol v_retardon1_reste = 80		; Retard à l'allumage (1.5 s) : Reste (s)
symbol v_retardoff1 = 82		; Retard à l'extinction (2.5 s)
symbol v_minut1 = 84		; Minuterie (4 s)
symbol v_minut1_reste = 86		; Minuterie (4 s) : Reste (s)
symbol v_cmp1 = 88		; Comparer (A <= 300)
symbol v_cpt1 = 90		; Compteur (objectif 4)
symbol v_cpt1_atteint = 92		; Compteur (objectif 4) : Atteint
symbol v_calc1 = 94		; Opération (+ 1)
symbol v_calc2 = 96		; Opération (÷ 1)
symbol v_calc3 = 98		; Opération (min 1)
symbol v_calc4 = 100		; Opération (× 1)
symbol v_echelle1 = 102		; Mise à l'échelle (100…900 → 200…0)
symbol v_echelle2 = 104		; Mise à l'échelle (0…1023 → 0…2000)
symbol v_aiguil1 = 106		; Aiguillage
symbol v_bouton1 = 108		; Bouton poussoir (Bouton)
symbol v_inter1 = 110		; Interrupteur (Marche)
symbol v_curseur1 = 112		; Curseur (Réglage)
symbol v_eeprom1 = 114		; Mémoire EEPROM (adresse 10)
symbol v_etape1 = 116		; Étape du grafcet (X2)
symbol v_etape1_t = 118		; Étape du grafcet (X2) : Temps (s)
symbol v_signal1 = 120		; Signal du grafcet (« fin »)
symbol v_code1 = 122		; Code BASIC (6 ligne(s))
symbol deb_X2 = 124		; début de l'étape 2
symbol t_X2 = 126		; temps de l'étape 2 (centièmes)
symbol prec_g1 = 128		; valeur précédente pour un front
symbol d_entree1 = 129		; instant de départ de entree1
symbol d_clig1 = 131		; instant de départ de clig1
symbol p_fmont1 = 133		; valeur précédente de fmont1
symbol p_fdesc1 = 134		; valeur précédente de fdesc1
symbol d_retardon1 = 135		; instant de départ de retardon1
symbol d_retardoff1 = 137		; instant de départ de retardoff1
symbol p_telerupt1 = 139		; valeur précédente de telerupt1
symbol d_minut1 = 140		; instant de départ de minut1
symbol p_minut1 = 142		; valeur précédente de minut1
symbol p_cpt1_plus = 143		; valeur précédente de « Compter »
symbol p_cpt1_moins = 144		; valeur précédente de « Décompter »
symbol p_ginit1 = 145		; valeur précédente de ginit1
symbol p_eeprom1 = 146		; valeur précédente de eeprom1
symbol suivi_t = 147		; dernier envoi du suivi

demarrage:
  setfreq m16
  pullup %00000100	; résistances de tirage internes des entrées
  adcsetup = %0000000000000001	; entrées analogiques utilisées
  settimer 64911		; timer avance de 1 toutes les 10 ms
  timer = 0
  low S.13, S.12, S.6, S.7	; sorties à 0 au démarrage
  pwmout pwmdiv16, S.10, 124, 0	; PWM à 2000 Hz
  bptr = 56			; mémoire des blocs à zéro
  do
    @bptrinc = 0
  loop until bptr > 148
  w27 = 1
  poke v_inter1, word w27
  w27 = 40
  poke v_curseur1, word w27
  w27 = 65286		; comme si l'entrée était à 0 depuis longtemps
  poke d_retardoff1, word w27
  read 10, b54, b55	; eeprom1 : valeur gardée dans l'EEPROM
  if w27 = 65535 then	; rien d'enregistré encore
    w27 = 3
  endif
  poke v_eeprom1, word w27
  gosub grafcet_init

principal:

  ; --- Entrée (S.2) : entree1
  w25 = pinS.2 ^ 1	; état lu sur la broche
  peek v_entree1, word w27
  if w25 = w27 then
    w26 = timer
    poke d_entree1, word w26	; stable : on retient l'instant
  else
    peek d_entree1, word w26
    w26 = timer - w26
    if w26 >= 3 then
      poke v_entree1, word w25
    endif
  endif

  ; --- Entrée analogique (S.A0) : ana1
  readadc10 0, w25	; canal 0 = S.A0
  poke v_ana1, word w25

  ; --- Valeur fixe (5) : bloc1

  ; --- Clignotant (600 ms) : clig1
  peek d_clig1, word w26
  w26 = timer - w26
  w26 = w26 // 60	; position dans la période (centièmes)
  w27 = timer
  w27 = w27 - w26
  poke d_clig1, word w27	; début de la période en cours
  w25 = 0
  if w26 < 18 then
    w25 = 1
  endif
  poke v_clig1, word w25

  ; --- Bouton poussoir (Bouton) : bouton1
  ; valeur commandée par le tableau de bord dans la simulation (ici : 0)

  ; --- Interrupteur (Marche) : inter1
  ; valeur commandée par le tableau de bord dans la simulation (ici : 1)

  ; --- Curseur (Réglage) : curseur1
  ; valeur commandée par le tableau de bord dans la simulation (ici : 40)

  ; --- Étape du grafcet (X2) : etape1
  w25 = X2
  poke v_etape1, word w25
  peek t_X2, word w25
  w25 = w25 / 100	; secondes
  if X2 = 0 then
    w25 = 0
  endif
  poke v_etape1_t, word w25

  ; --- Signal du grafcet (« fin ») : signal1
  w25 = 0
  if X3 = 1 then
    w25 = 1
  endif
  poke v_signal1, word w25

  ; --- Front montant : fmont1
  peek v_entree1, word w27
  w27 = w27 max 1
  peek p_fmont1, b46
  w25 = 0
  if w27 = 1 and b46 = 0 then
    w25 = 1
  endif
  poke p_fmont1, b54
  poke v_fmont1, word w25

  ; --- Front descendant : fdesc1
  peek v_entree1, word w27
  w27 = w27 max 1
  peek p_fdesc1, b46
  w25 = 0
  if w27 = 0 and b46 = 1 then
    w25 = 1
  endif
  poke p_fdesc1, b54
  poke v_fdesc1, word w25

  ; --- Retard à l'allumage (1.5 s) : retardon1
  peek v_entree1, word w27
  if w27 = 0 then
    w26 = timer
    poke d_retardon1, word w26	; entrée à 0 : on repart de zéro
    w25 = 0
    poke v_retardon1, word w25
    w25 = 0
    poke v_retardon1_reste, word w25
  else
    peek d_retardon1, word w26
    w26 = timer - w26
    w25 = 0
    if w26 >= 150 then
      w25 = 1
      w26 = 150
      w27 = timer
      w27 = w27 - 150
      poke d_retardon1, word w27	; reste au bout de la durée
    endif
    poke v_retardon1, word w25
    w25 = 150 - w26 + 99 / 100	; secondes restantes (arrondi au-dessus)
    poke v_retardon1_reste, word w25
  endif

  ; --- Retard à l'extinction (2.5 s) : retardoff1
  peek v_entree1, word w27
  if w27 <> 0 then
    w26 = timer
    poke d_retardoff1, word w26	; entrée à 1 : la durée repart de zéro
    w25 = 1
    poke v_retardoff1, word w25
  else
    peek d_retardoff1, word w26
    w26 = timer - w26
    w25 = 0
    if w26 < 250 then
      w25 = 1
    else
      w26 = 250
      w27 = timer
      w27 = w27 - 250
      poke d_retardoff1, word w27
    endif
    poke v_retardoff1, word w25
  endif

  ; --- Comparer (A <= 300) : cmp1
  peek v_ana1, word w27
  w25 = 0
  if w27 <= 300 then
    w25 = 1
  endif
  poke v_cmp1, word w25

  ; --- Mise à l'échelle (100…900 → 200…0) : echelle1
  peek v_ana1, word w27
  w26 = 0
  if w27 > 100 then
    w26 = w27 - 100
  endif
  w26 = w26 max 800	; ne pas dépasser la plage d'entrée
  ; écart × 0,25 (calcul entier : ** donne la partie haute du produit)
  w25 = w26 ** 16384
  w27 = w26 * 16384	; partie basse = reste de la division
  if w27 >= 32768 then
    inc w25	; arrondi au plus proche
  endif
  w27 = w25
  w25 = 0
  if w27 < 200 then
    w25 = 200 - w27
  endif
  poke v_echelle1, word w25

  ; --- Mise à l'échelle (0…1023 → 0…2000) : echelle2
  peek v_ana1, word w27
  w26 = 0
  if w27 > 0 then
    w26 = w27 - 0
  endif
  w26 = w26 max 1023	; ne pas dépasser la plage d'entrée
  ; écart × 1,955 (calcul entier : ** donne la partie haute du produit)
  w24 = w26 ** 1
  w25 = w26 * 1
  w27 = w26 ** 62589
  w25 = w25 + w27
  if w25 < w27 then
    w24 = 1
  endif
  w27 = w26 * 62589
  if w27 >= 32768 and w25 < 65535 then
    inc w25
  endif
  if w24 > 0 then
    w25 = 65535
  endif
  poke v_echelle2, word w25

  ; --- Opération (+ 1) : calc1
  peek v_ana1, word w27
  w25 = w27 + 5
  if w25 < w27 then
    w25 = 65535	; dépassement : on reste au maximum
  endif
  poke v_calc1, word w25

  ; --- Opération (× 1) : calc4
  peek v_ana1, word w27
  w24 = w27 ** 5	; partie haute du produit
  w25 = w27 * 5
  if w24 > 0 then
    w25 = 65535	; dépassement : on reste au maximum
  endif
  poke v_calc4, word w25

  ; --- ET : et1
  peek v_entree1, word w27
  peek v_clig1, word w26
  w25 = 0
  if w27 <> 0 and w26 <> 0 then
    w25 = 1
  endif
  poke v_et1, word w25

  ; --- OU : ou1
  peek v_entree1, word w27
  peek v_bouton1, word w26
  w25 = 0
  if w27 <> 0 or w26 <> 0 then
    w25 = 1
  endif
  poke v_ou1, word w25

  ; --- Télérupteur : telerupt1
  peek v_entree1, word w27
  w27 = w27 max 1
  peek p_telerupt1, b46
  if w27 = 1 and b46 = 0 then
    peek v_telerupt1, word w25
    w25 = w25 ^ 1	; front montant : on change d'état
    poke v_telerupt1, word w25
  endif
  poke p_telerupt1, b54
  peek v_bouton1, word w26
  if w26 <> 0 then
    w25 = 0
    poke v_telerupt1, word w25
  endif

  ; --- Minuterie (4 s) : minut1
  peek v_entree1, word w27
  w27 = w27 max 1
  peek p_minut1, b46
  poke p_minut1, b54
  peek v_minut1, word w25
  if w27 = 1 and b46 = 0 and w25 = 0 then
    w26 = timer
    poke d_minut1, word w26	; déclenchement
    w25 = 1
  endif
  peek v_bouton1, word w27
  if w27 <> 0 then
    w25 = 0
  endif
  w24 = 0
  if w25 = 1 then
    peek d_minut1, word w26
    w26 = timer - w26
    if w26 >= 400 then
      w25 = 0
    else
      w24 = 400 - w26 + 99 / 100
    endif
  endif
  poke v_minut1, word w25
  poke v_minut1_reste, word w24

  ; --- Compteur (objectif 4) : cpt1
  peek v_cpt1, word w25
  peek v_entree1, word w27
  w27 = w27 max 1
  peek p_cpt1_plus, b46
  if w27 = 1 and b46 = 0 and w25 < 65535 then
    inc w25
  endif
  poke p_cpt1_plus, b54
  w24 = 0
  if w25 >= 4 then
    w25 = 0
    w24 = 1	; objectif atteint : impulsion
  endif
  peek v_bouton1, word w27
  if w27 <> 0 then
    w25 = 0
  endif
  poke v_cpt1, word w25
  poke v_cpt1_atteint, word w24

  ; --- Réinitialiser le grafcet : ginit1
  peek v_bouton1, word w27
  w27 = w27 max 1
  peek p_ginit1, b46
  poke p_ginit1, b54
  if w27 = 1 and b46 = 0 then
    gosub grafcet_init
  endif

  ; --- Opération (÷ 1) : calc2
  peek v_ana1, word w27
  peek v_curseur1, word w26
  w25 = 0
  if w26 <> 0 then
    w25 = w27 / w26
  endif
  poke v_calc2, word w25

  ; --- Opération (min 1) : calc3
  peek v_ana1, word w27
  peek v_curseur1, word w26
  w25 = w27 max w26	; « max » du PICAXE = valeur plafonnée, donc le plus petit des deux
  poke v_calc3, word w25

  ; --- Sortie variable (PWM) (S.10) : pwm1
  peek v_curseur1, word w27
  w25 = w27 max 100 * 125 / 25	; % -> rapport cyclique (0 à 500)
  pwmduty S.10, w25

  ; --- Mémoire : memo1
  peek v_fmont1, word w27
  if w27 <> 0 then
    w25 = 1
    poke v_memo1, word w25
  endif
  peek v_fdesc1, word w26
  if w26 <> 0 then
    w25 = 0
    poke v_memo1, word w25
  endif

  ; --- Sortie (S.13) : sortie1
  peek v_retardon1, word w27
  if w27 <> 0 then
    high S.13
  else
    low S.13
  endif

  ; --- Code BASIC (6 ligne(s)) : code1
  peek v_calc1, word w27
  peek v_etape1_t, word w26
  peek v_code1, word w25
  w25 = w27 + w26
  code1_boucle:
  if w25 > 10 then
  w25 = w25 - 10
  goto code1_boucle
  endif
  poke v_code1, word w25

  ; --- NON : non1
  peek v_et1, word w27
  w25 = 0
  if w27 = 0 then
    w25 = 1
  endif
  poke v_non1, word w25

  ; --- OU exclusif : oux1
  peek v_ou1, word w27
  w27 = w27 max 1
  peek v_inter1, word w26
  w26 = w26 max 1
  w25 = w27 ^ w26
  poke v_oux1, word w25

  ; --- Aiguillage : aiguil1
  peek v_telerupt1, word w27
  if w27 <> 0 then
    peek v_echelle1, word w26
    w25 = w26
  else
    peek v_curseur1, word w26
    w25 = w26
  endif
  poke v_aiguil1, word w25

  ; --- Sortie (S.12) : sortie2
  peek v_minut1, word w27
  if w27 <> 0 then
    low S.12
  else
    high S.12
  endif

  ; --- Mémoire EEPROM (adresse 10) : eeprom1
  peek v_fmont1, word w27
  w27 = w27 max 1
  peek p_eeprom1, b46
  poke p_eeprom1, b54
  peek v_cpt1, word w26
  peek v_eeprom1, word w25
  if w27 = 1 and b46 = 0 then
    write 10, b52, b53	; enregistre la valeur (2 octets)
    w25 = w26
    poke v_eeprom1, word w25
  endif

  ; === grafcet
  if X2 = 1 then
    peek deb_X2, word w26
    w26 = timer - w26
    if w26 > 60000 then
      w26 = 60000
      w27 = timer
      w27 = w27 - 60000
      poke deb_X2, word w27
    endif
    poke t_X2, word w26
  endif
  ; transition 1
  F1 = X1	; étape(s) au-dessus actives ?
  if F1 = 1 then
    peek v_entree1, word w27
    peek prec_g1, b46
    w24 = 0
    if w27 <> 0 and b46 = 0 then
      w24 = 1
    endif
    F1 = F1 & w24
  endif
  ; transition 2
  F2 = X2	; étape(s) au-dessus actives ?
  if F2 = 1 then
    w24 = 0
    peek t_X2, word w26
    if X2 = 1 and w26 >= 250 then
      w24 = 1
    endif
    peek v_entree1, word w27
    peek prec_g1, b46
    if w27 = 0 and b46 = 1 then
      w24 = 1
    endif
    F2 = w24
  endif
  ; transition 3
  F3 = X3	; étape(s) au-dessus actives ?
  if F3 = 1 then
    peek v_entree1, word w27
    w24 = 0
    if w27 = 0 then
      w24 = 1
    endif
    F3 = F3 & w24
    w24 = 0
    if X3 = 1 then
      w24 = 1
    endif
    F3 = F3 & w24
  endif
  peek v_entree1, word w27
  b46 = 0
  if w27 <> 0 then
    b46 = 1
  endif
  poke prec_g1, b46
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
    w27 = timer
    poke deb_X2, word w27
    w27 = 0
    poke t_X2, word w27
  endif
  if F2 = 1 then
    X3 = 1
  endif
  if F3 = 1 then
    X1 = 1
  endif
  ; action du grafcet sur S.6
  if X2 = 1 then
    high S.6
  else
    low S.6
  endif
  ; action du grafcet sur S.7
  if X3 = 1 then
    low S.7
  else
    high S.7
  endif
  ; code de l'étape 2
  if X2 = 1 then
    w2 = w2 + 1
    if w2 > 100 then
    w2 = 0
    endif
  endif

  ; ---- suivi en direct : µStudio lit cette trame par le câble de téléchargement
  peek suivi_t, word w27
  w26 = timer - w27
  if w26 >= 30 then
    w27 = timer
    poke suivi_t, word w27
    sertxd(165, 90, 90, 90, b0, b1, b2, b3)	; en-tête, signature, bits du grafcet
    bptr = 56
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
  w27 = timer
  poke deb_X2, word w27
  w27 = 0
  poke t_X2, word w27
  return

; ---- EEPROM : 255, 255 = « rien d'enregistré » (écrit à chaque téléchargement)
eeprom 10, (255, 255)		; eeprom1
