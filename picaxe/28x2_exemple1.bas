; ==============================================================
; LED de la carte qui clignote (PICAXE-28X2 · AXE401) — PICAXE-28X2 (carte AXE401)
; produit par µStudio à partir des blocs et du grafcet (version complète : suivi en direct)
; Horloge : 8 MHz. Les durées se comptent en centièmes de seconde.
; ==============================================================
#picaxe 28X2
#no_data				; l'EEPROM n'est pas effacée au téléchargement

; ---- variables de travail de µStudio (ne pas les utiliser ailleurs)
; w27, w26, w24 : calculs     w25 : résultat du bloc en cours     b46 : octet de travail
; timer : horloge en centièmes de seconde (settimer)
; variables libres pour du code écrit à la main : w2 à w19

; ---- valeurs des blocs, rangées en mémoire vive (2 octets : lire avec « peek adresse, word w… »)
symbol v_inter1 = 56		; Interrupteur (Clignotement)
symbol v_clig1 = 58		; Clignotant (1000 ms)
symbol d_clig1 = 60		; instant de départ de clig1
symbol suivi_t = 62		; dernier envoi du suivi

demarrage:
  settimer 65223		; timer avance de 1 toutes les 10 ms
  timer = 0
  low S.13	; sorties à 0 au démarrage
  bptr = 56			; mémoire des blocs à zéro
  do
    @bptrinc = 0
  loop until bptr > 63
  w27 = 1
  poke v_inter1, word w27

principal:

  ; --- Interrupteur (Clignotement) : inter1
  ; valeur commandée par le tableau de bord dans la simulation (ici : 1)

  ; --- Clignotant (1000 ms) : clig1
  peek v_inter1, word w27
  if w27 = 0 then
    w26 = timer
    poke d_clig1, word w26
    w25 = 0
  else
    peek d_clig1, word w26
    w26 = timer - w26
    w26 = w26 // 100	; position dans la période (centièmes)
    w27 = timer
    w27 = w27 - w26
    poke d_clig1, word w27	; début de la période en cours
    w25 = 0
    if w26 < 50 then
      w25 = 1
    endif
  endif
  poke v_clig1, word w25

  ; --- Sortie (LED L1 · S.13) : sortie1
  peek v_clig1, word w27
  if w27 <> 0 then
    high S.13
  else
    low S.13
  endif

  ; ---- suivi en direct : µStudio lit cette trame par le câble de téléchargement
  peek suivi_t, word w27
  w26 = timer - w27
  if w26 >= 50 then
    w27 = timer
    poke suivi_t, word w27
    sertxd(165, 90, 77, 0, b0, b1, b2, b3)	; en-tête, signature, bits du grafcet
    bptr = 56
    sertxd(@bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc, @bptrinc)
  endif
  goto principal
