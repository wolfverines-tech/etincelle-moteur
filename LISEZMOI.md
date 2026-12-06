# Étincelle — moteur pour ESP32

Programme installé une fois dans l'ESP32 par l'appli Étincelle. Il reçoit ensuite les programmes faits de blocs
et de grafcet (par USB ou WiFi), les garde en mémoire et les exécute toutes les 10 ms. Il sert aussi la page du
tableau de bord, ouverte depuis un téléphone sur le même WiFi.

- `etincelle_moteur/` : sources (la machine virtuelle `vm.c` est identique à celle de l'appli)
- fabrication automatique pour ESP32, ESP32-S3 et ESP32-C3 : les images à flasher sont sur la branche `binaires`
