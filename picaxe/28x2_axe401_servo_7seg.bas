; ==============================================================
; Essai — PICAXE-28X2 (carte AXE401)
; produit par µStudio à partir des blocs et du grafcet (version complète : suivi en direct)
; Horloge : 8 MHz. Les durées se comptent en centièmes de seconde.
; ==============================================================
#picaxe 28X2
#no_data				; l'EEPROM n'est pas effacée au téléchargement

; ---- variables de travail de µStudio (ne pas les utiliser ailleurs)
; w27, w26, w24 : calculs     w25 : résultat du bloc en cours     b46 : octet de travail
; w22 : horloge en centièmes de seconde
; variables libres pour du code écrit à la main : w2 à w19

; ---- valeurs des blocs, rangées en mémoire vive (2 octets : lire avec « peek adresse, word w… »)
symbol v_curseur1 = 56		; Curseur (Réglage)
symbol v_clig1 = 58		; Clignotant (1000 ms)
symbol v_cpt1 = 60		; Compteur (objectif 9)
symbol v_cpt1_atteint = 62		; Compteur (objectif 9) : Atteint
symbol d_clig1 = 64		; instant de départ de clig1
symbol p_cpt1_plus = 66		; valeur précédente de « Compter »
symbol p_cpt1_moins = 67		; valeur précédente de « Décompter »
symbol suivi_t = 68		; dernier envoi du suivi

demarrage:
  low S.4, S.5, S.6, S.7, S.8, S.9, S.10	; sorties à 0 au démarrage
  bptr = 56			; mémoire des blocs à zéro
  do
    @bptrinc = 0
  loop until bptr > 69
  w22 = 0
  w27 = 90
  poke v_curseur1, word w27
  servo S.3, 150	; démarre les impulsions (toutes les 20 ms)

principal:
  ; ---- horloge approximative (la minuterie sert aux servomoteurs)
  pause 10
  w22 = w22 + 4

  ; --- Curseur (Réglage) : curseur1
  ; valeur commandée par le tableau de bord dans la simulation (ici : 90)

  ; --- Clignotant (1000 ms) : clig1
  peek d_clig1, word w26
  w26 = w22 - w26
  w26 = w26 // 100	; position dans la période (centièmes)
  w27 = w22 - w26
  poke d_clig1, word w27	; début de la période en cours
  w25 = 0
  if w26 < 50 then
    w25 = 1
  endif
  poke v_clig1, word w25

  ; --- Servomoteur (S.3) : servo1
  peek v_curseur1, word w27
  w25 = w27 max 180 * 150 / 180 + 75	; angle -> impulsion (centièmes de ms)
  servopos S.3, w25

  ; --- Compteur (objectif 9) : cpt1
  peek v_cpt1, word w25
  peek v_clig1, word w27
  w27 = w27 max 1
  peek p_cpt1_plus, b46
  if w27 = 1 and b46 = 0 and w25 < 65535 then
    inc w25
  endif
  poke p_cpt1_plus, b54
  w24 = 0
  if w25 >= 9 then
    w25 = 0
    w24 = 1	; objectif atteint : impulsion
  endif
  poke v_cpt1, word w25
  poke v_cpt1_atteint, word w24

  ; --- Afficheur 7 segments (1 chiffre) : seg1
  peek v_cpt1, word w27
  b46 = %01000000	; tiret si le nombre dépasse 9
  if w27 < 10 then
    lookup w27, (%00111111, %00000110, %01011011, %01001111, %01100110, %01101101, %01111101, %00000111, %01111111, %01101111), b46
  endif
  w25 = b46 & 1
  if w25 <> 0 then
    high S.4
  else
    low S.4
  endif
  w25 = b46 & 2
  if w25 <> 0 then
    high S.5
  else
    low S.5
  endif
  w25 = b46 & 4
  if w25 <> 0 then
    high S.6
  else
    low S.6
  endif
  w25 = b46 & 8
  if w25 <> 0 then
    high S.7
  else
    low S.7
  endif
  w25 = b46 & 16
  if w25 <> 0 then
    high S.8
  else
    low S.8
  endif
  w25 = b46 & 32
  if w25 <> 0 then
    high S.9
  else
    low S.9
  endif
  w25 = b46 & 64
  if w25 <> 0 then
    high S.10
  else
    low S.10
  endif

  ; ---- suivi en direct : µStudio lit cette trame par le câble de téléchargement
  peek suivi_t, word w27
  w26 = w22 - w27
  if w26 >= 50 then
    w27 = w22
    poke suivi_t, word w27
    w22 = w22 + 2	; durée de la trame
    sertxd(165, 90, 1, 0, b0, b1, b2, b3)	; en-tête, signature, bits du grafcet
    bptr = 56
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
    sertxd(@bptrinc, @bptrinc)
  endif
  goto principal
