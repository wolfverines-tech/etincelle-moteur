// Programmateur ESP32 — machine virtuelle du moteur (identique à ui/vm.js de l'appli)
#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

#define VM_VERSION_FORMAT 1
#define VM_PILE 64
#define VM_MAX_OPS 200000UL
#define VM_MAX_BROCHES 48
#define VM_MAX_TEXTES 64
#define VM_MAX_TDB 48

enum { M_ENTREE = 1, M_SORTIE, M_ANALOGIQUE, M_PWM, M_SERVO, M_DS18B20, M_DHT, M_SONAR, M_PIXELS, M_OLED, M_COMPTEUR };

typedef struct { uint8_t gpio, mode, p0; uint16_t p1, p2; } vm_broche_t;
typedef struct { uint8_t type, opt; uint16_t v; float min, max, pas; char lib[41]; char unite[13]; } vm_tdb_t;

// fonctions matérielles fournies par la carte (réelle ou de test)
typedef struct {
  int   (*din)(uint8_t g);
  void  (*dout)(uint8_t g, int v);
  float (*ain)(uint8_t g);
  float (*ainmv)(uint8_t g);
  void  (*pwm)(uint8_t g, float pourcent);
  void  (*servo)(uint8_t g, float us);
  float (*temp)(uint8_t g);
  float (*dhtt)(uint8_t g);
  float (*dhth)(uint8_t g);
  float (*sonar)(uint8_t g);
  void  (*pixel)(uint8_t g, int n, int r, int v, int b);
  void  (*oled)(uint8_t g, int ligne, const char *texte);
  float (*freq)(uint8_t g);
  float (*memlire)(uint8_t k, float defaut);
  void  (*memecr)(uint8_t k, float x);
} vm_hal_t;

typedef struct {
  uint16_t nbVars, nbBroches, nbInit, nbTextes, nbTdb, tailleCode;
  uint32_t signature;
  vm_broche_t broches[VM_MAX_BROCHES];
  const uint8_t *init;           // nbInit × (u16 var, f32 valeur)
  const char *textes[VM_MAX_TEXTES];
  uint8_t longTextes[VM_MAX_TEXTES];
  vm_tdb_t tdb[VM_MAX_TDB];
  const uint8_t *code;
  float *v;                      // variables
  uint32_t cycles;
  const char *erreur;
} vm_t;

// analyse le programme (le tampon doit rester en mémoire) ; renvoie 0 si correct, sinon un message
const char *vm_charger(vm_t *m, const uint8_t *bin, uint32_t taille, float *vars, uint16_t maxVars);
void vm_reinit(vm_t *m);
void vm_cycle(vm_t *m, const vm_hal_t *h, float dt);
// texte d'écran avec {A} et {B} remplacés (même format que l'appli)
void vm_texte(const char *modele, int longueur, float a, float b, char *sortie, int taille);

#ifdef __cplusplus
}
#endif
