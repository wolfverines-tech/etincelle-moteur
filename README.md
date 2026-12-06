# Moteurs de Programmateur ESP32

Programmes installés une fois dans l'ESP32 par l'appli Programmateur ESP32 (onglet ESP32 > Installer le moteur).

- **Moteur intégré** : reçoit les programmes faits de blocs et de grafcet (par USB ou WiFi), les garde en mémoire et
  les exécute toutes les 10 ms. Il sert aussi la page du tableau de bord, ouverte depuis un téléphone sur le même WiFi.
  Sources dans `etincelle_moteur/` (la machine virtuelle `vm.c` est identique à celle de l'appli).
- **Moteur Python** : la version stable officielle du langage Python pour microcontrôleurs, récupérée telle quelle
  et mise en forme pour être installée depuis l'appli. L'appli y ajoute ensuite son module `atelier.py`.

Fabrication automatique pour ESP32, ESP32-S3 et ESP32-C3 : les images à flasher sont sur la branche `binaires`
(`moteur-<puce>.bin` et `python-<puce>.bin`, toutes à écrire à partir de l'adresse 0).
