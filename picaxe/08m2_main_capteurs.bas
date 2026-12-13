#picaxe 08M2
setfreq m16
  eeprom 0, (5, 10, 15)
principal:
  readtemp C.4, b1
  if b1 > 127 then
    b1 = b1 - 128
    sertxd("-")
  endif
  sertxd(#b1, " C", 13, 10)
  read 1, b2
  write 3, b1
  readadc C.1, b3
  pwmout C.2, 99, 0
  w2 = b3 * 4 max 400
  pwmduty C.2, w2
  random w3
  if time > 60 then : time = 0 : endif
  pause 4000                 ; 1 s a 16 MHz
  goto principal
