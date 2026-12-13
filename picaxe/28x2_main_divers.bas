#picaxe 28X2
symbol LED = S.13
symbol total = w5
  settimer t1s_8
  adcsetup = %0000000000000001
  put 10, 42
principal:
  readadc10 0, w1
  total = w1 * 3 + (w1 / 2)          ; parentheses : X2 seulement
  for b2 = 10 to 0 step -2
    toggle LED
    pause 50
  next b2
  get 10, b3
  select case b3
    case 42
      sertxd("ok ", #timer, 13, 10)
    case 1 to 9, 20
      sertxd("?")
    else
      sertxd("non")
  endselect
  lookup b2, ("A", "B", "C"), b4
  bintoascii total, b6, b7, b8, b9, b10
  if total > 1000 and pinS.2 = 1 or toflag = 1 then
    high S.10
  elseif total = 0 then : low S.10
  endif
  do while b11 < 3
    inc b11
  loop
  b11 = 0
  goto principal
