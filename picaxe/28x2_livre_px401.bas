; ==============================================================
; PICAXE 5 - Servomoteur au potentiomètre AXE401 — PICAXE-28X2 (carte AXE401)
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
symbol v_ana1 = 56		; Entrée analogique (potentiomètre · S.A0)
symbol v_echelle1 = 58		; Mise à l'échelle (0…1023 → 0…180)
symbol v_cmp1 = 60		; Comparer (A > 90)
symbol suivi_t = 62		; dernier envoi du suivi

demarrage:
  adcsetup = %0000000000000001	; entrées analogiques utilisées
  low S.13	; sorties à 0 au démarrage
  bptr = 56			; mémoire des blocs à zéro
  do
    @bptrinc = 0
  loop until bptr > 63
  w22 = 0
  servo S.3, 150	; démarre les impulsions (toutes les 20 ms)

principal:
  ; ---- horloge approximative (la minuterie sert aux servomoteurs)
  pause 5
  w22 = w22 + 2

  ; --- Entrée analogique (potentiomètre · S.A0) : ana1
  readadc10 0, w25	; canal 0 = S.A0
  poke v_ana1, word w25

  ; --- Mise à l'échelle (0…1023 → 0…180) : echelle1
  peek v_ana1, word w27
  w26 = 0
  if w27 > 0 then
    w26 = w27 - 0
  endif
  w26 = w26 max 1023	; ne pas dépasser la plage d'entrée
  ; écart × 0,176 (calcul entier : ** donne la partie haute du produit)
  w25 = w26 ** 11531
  w27 = w26 * 11531	; partie basse = reste de la division
  if w27 >= 32768 then
    inc w25	; arrondi au plus proche
  endif
  poke v_echelle1, word w25

  ; --- Servomoteur (S.3) : servo1
  peek v_echelle1, word w27
  w25 = w27 max 180 * 100 / 180 + 100	; angle -> impulsion (centièmes de ms)
  servopos S.3, w25

  ; --- Comparer (A > 90) : cmp1
  peek v_echelle1, word w27
  w25 = 0
  if w27 > 90 then
    w25 = 1
  endif
  poke v_cmp1, word w25

  ; --- Sortie (LED L1 · S.13) : sortie1
  peek v_cmp1, word w27
  if w27 <> 0 then
    high S.13
  else
    low S.13
  endif

  ; ---- suivi en direct : µStudio lit cette trame par le câble de téléchargement
  peek suivi_t, word w27
  w26 = w22 - w27
  if w26 >= 50 then
    w27 = w22
    poke suivi_t, word w27
    w22 = w22 + 2	; durée de la trame
    sertxd(165, 90, 210, 4, b0, b1, b2, b3)	; en-tête, signature, bits du grafcet
    bptr = 56
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
  endif
  goto principal
