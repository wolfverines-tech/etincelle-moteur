// Programmateur ESP32 — machine virtuelle du moteur (identique à ui/vm.js de l'appli)
#include "vm.h"
#include <string.h>
#include <math.h>
#include <stdio.h>

static uint16_t lu16(const uint8_t *p) { return (uint16_t)(p[0] | (p[1] << 8)); }
static uint32_t lu32(const uint8_t *p) { return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24); }
static float lf32(const uint8_t *p) { float f; uint32_t u = lu32(p); memcpy(&f, &u, 4); return f; }

const char *vm_charger(vm_t *m, const uint8_t *b, uint32_t taille, float *vars, uint16_t maxVars) {
  memset(m, 0, sizeof(*m));
  if (taille < 24 || b[0] != 'E' || b[1] != 'T' || b[2] != 'I' || b[3] != 'N') return "programme invalide";
  if (b[4] != VM_VERSION_FORMAT) return "version de programme non prise en charge";
  m->nbVars = lu16(b + 6); m->nbBroches = lu16(b + 8); m->nbInit = lu16(b + 10); m->nbTextes = lu16(b + 12);
  m->nbTdb = lu16(b + 14); m->tailleCode = lu16(b + 16); m->signature = lu32(b + 20);
  if (m->nbVars > maxVars) return "trop de variables";
  if (m->nbBroches > VM_MAX_BROCHES || m->nbTextes > VM_MAX_TEXTES || m->nbTdb > VM_MAX_TDB) return "programme trop grand";
  uint32_t i = 24;
#define RESTE(n) do { if (i + (n) > taille) return "programme tronqué"; } while (0)
  for (int k = 0; k < m->nbBroches; k++) {
    RESTE(8); vm_broche_t *x = &m->broches[k];
    x->gpio = b[i]; x->mode = b[i + 1]; x->p0 = b[i + 2]; x->p1 = lu16(b + i + 4); x->p2 = lu16(b + i + 6); i += 8;
  }
  RESTE(6u * m->nbInit); m->init = b + i; i += 6u * m->nbInit;
  for (int k = 0; k < m->nbTextes; k++) { RESTE(1); uint8_t n = b[i++]; RESTE(n); m->textes[k] = (const char *)(b + i); m->longTextes[k] = n; i += n; }
  for (int k = 0; k < m->nbTdb; k++) {
    RESTE(16); vm_tdb_t *t = &m->tdb[k];
    t->type = b[i]; t->opt = b[i + 1]; t->v = lu16(b + i + 2); t->min = lf32(b + i + 4); t->max = lf32(b + i + 8); t->pas = lf32(b + i + 12); i += 16;
    RESTE(1); uint8_t n = b[i++]; RESTE(n); { int c = n > 40 ? 40 : n; memcpy(t->lib, b + i, c); t->lib[c] = 0; } i += n;
    RESTE(1); n = b[i++]; RESTE(n); { int c = n > 12 ? 12 : n; memcpy(t->unite, b + i, c); t->unite[c] = 0; } i += n;
  }
  RESTE(m->tailleCode); m->code = b + i;
  m->v = vars;
  vm_reinit(m);
  return 0;
}

void vm_reinit(vm_t *m) {
  for (int k = 0; k < m->nbVars; k++) m->v[k] = 0;
  for (int k = 0; k < m->nbInit; k++) { uint16_t a = lu16(m->init + 6 * k); if (a < m->nbVars) m->v[a] = lf32(m->init + 6 * k + 2); }
  m->cycles = 0; m->erreur = 0;
}

static int vrai(float x) { return x > 0; }
static int egal(float a, float b) { return fabsf(a - b) < 1e-6f; }
static int lim8(float x) { return x < 0 ? 0 : x > 255 ? 255 : (int)roundf(x); }

// texte d'écran : {A} et {B} remplacés par la valeur arrondie au dixième, virgule décimale
static int nombre(float x, char *s) {
  long e = lroundf(x * 10.0f); // valeur en dixièmes, arrondie loin de zéro
  if (e % 10 == 0) return sprintf(s, "%ld", e / 10);
  long ab = e < 0 ? -e : e;
  return sprintf(s, "%s%ld,%ld", e < 0 ? "-" : "", ab / 10, ab % 10);
}
void vm_texte(const char *t, int n, float a, float b, char *s, int taille) {
  int o = 0;
  for (int i = 0; i < n && o < taille - 1; i++) {
    if (i + 2 < n && t[i] == '{' && (t[i + 1] == 'A' || t[i + 1] == 'B') && t[i + 2] == '}') {
      char tmp[24]; int k = nombre(t[i + 1] == 'A' ? a : b, tmp);
      for (int j = 0; j < k && o < taille - 1; j++) s[o++] = tmp[j];
      i += 2;
    } else s[o++] = t[i];
  }
  s[o] = 0;
}

void vm_cycle(vm_t *m, const vm_hal_t *h, float dt) {
  const uint8_t *c = m->code; const uint32_t L = m->tailleCode; float *v = m->v; const uint16_t nv = m->nbVars;
  float pile[VM_PILE]; int sp = 0; uint32_t pc = 0, n = 0;
  float a, b, x; uint8_t g; uint16_t ad;
#define POP() (sp > 0 ? pile[--sp] : 0.0f)
#define PUSH(e) do { float _t = (e); if (sp < VM_PILE) pile[sp++] = _t; } while (0)
  while (pc < L) {
    if (++n > VM_MAX_OPS) { m->erreur = "programme trop long (boucle sans fin ?)"; break; }
    uint8_t op = c[pc++];
    switch (op) {
      case 0x00: pc = L; break;
      case 0x01: PUSH(lf32(c + pc)); pc += 4; break;
      case 0x02: PUSH(0.0f); break;
      case 0x03: PUSH(1.0f); break;
      case 0x04: ad = lu16(c + pc); pc += 2; PUSH(ad < nv ? v[ad] : 0.0f); break;
      case 0x05: ad = lu16(c + pc); pc += 2; x = POP(); if (ad < nv) v[ad] = x; break;
      case 0x06: x = sp > 0 ? pile[sp - 1] : 0.0f; PUSH(x); break;
      case 0x07: (void)POP(); break;
      case 0x08: b = POP(); a = POP(); PUSH(b); PUSH(a); break;
      case 0x09: b = POP(); a = POP(); PUSH(a); PUSH(b); PUSH(a); break;
      case 0x10: b = POP(); a = POP(); PUSH(a + b); break;
      case 0x11: b = POP(); a = POP(); PUSH(a - b); break;
      case 0x12: b = POP(); a = POP(); PUSH(a * b); break;
      case 0x13: b = POP(); a = POP(); PUSH(b == 0 ? 0.0f : a / b); break;
      case 0x14: b = POP(); a = POP(); PUSH(b == 0 ? 0.0f : fmodf(a, b)); break;
      case 0x15: x = POP(); PUSH(-x); break;
      case 0x16: x = POP(); PUSH(fabsf(x)); break;
      case 0x17: b = POP(); a = POP(); PUSH(a < b ? a : b); break;
      case 0x18: b = POP(); a = POP(); PUSH(a > b ? a : b); break;
      case 0x19: x = POP(); PUSH(roundf(x)); break;
      case 0x1A: x = POP(); PUSH(floorf(x)); break;
      case 0x1B: b = POP(); a = POP(); x = POP(); PUSH(x < a ? a : x > b ? b : x); break;
      case 0x1C: x = POP(); PUSH(x > 0 ? sqrtf(x) : 0.0f); break;
      case 0x20: b = POP(); a = POP(); PUSH(egal(a, b) ? 1.0f : 0.0f); break;
      case 0x21: b = POP(); a = POP(); PUSH(egal(a, b) ? 0.0f : 1.0f); break;
      case 0x22: b = POP(); a = POP(); PUSH(a < b ? 1.0f : 0.0f); break;
      case 0x23: b = POP(); a = POP(); PUSH(a <= b ? 1.0f : 0.0f); break;
      case 0x24: b = POP(); a = POP(); PUSH(a > b ? 1.0f : 0.0f); break;
      case 0x25: b = POP(); a = POP(); PUSH(a >= b ? 1.0f : 0.0f); break;
      case 0x26: x = POP(); PUSH(vrai(x) ? 1.0f : 0.0f); break;
      case 0x27: x = POP(); PUSH(vrai(x) ? 0.0f : 1.0f); break;
      case 0x28: b = POP(); a = POP(); PUSH(vrai(a) && vrai(b) ? 1.0f : 0.0f); break;
      case 0x29: b = POP(); a = POP(); PUSH(vrai(a) || vrai(b) ? 1.0f : 0.0f); break;
      case 0x2A: b = POP(); a = POP(); PUSH(vrai(a) != vrai(b) ? 1.0f : 0.0f); break;
      case 0x30: pc = lu16(c + pc); break;
      case 0x31: ad = lu16(c + pc); pc += 2; x = POP(); if (!vrai(x)) pc = ad; break;
      case 0x32: ad = lu16(c + pc); pc += 2; x = POP(); if (vrai(x)) pc = ad; break;
      case 0x40: PUSH(dt); break;
      case 0x50: g = c[pc++]; PUSH(h->din(g) ? 1.0f : 0.0f); break;
      case 0x51: g = c[pc++]; x = POP(); h->dout(g, vrai(x) ? 1 : 0); break;
      case 0x52: g = c[pc++]; PUSH(h->ain(g)); break;
      case 0x53: g = c[pc++]; PUSH(h->ainmv(g)); break;
      case 0x54: g = c[pc++]; x = POP(); h->pwm(g, x < 0 ? 0 : x > 100 ? 100 : x); break;
      case 0x55: g = c[pc++]; x = POP(); h->servo(g, x); break;
      case 0x56: g = c[pc++]; PUSH(h->temp(g)); break;
      case 0x57: g = c[pc++]; PUSH(h->dhtt(g)); break;
      case 0x58: g = c[pc++]; PUSH(h->dhth(g)); break;
      case 0x59: g = c[pc++]; PUSH(h->sonar(g)); break;
      case 0x5A: { g = c[pc++]; float bl = POP(), ve = POP(), ro = POP(), nn = POP(); h->pixel(g, (int)roundf(nn), lim8(ro), lim8(ve), lim8(bl)); break; }
      case 0x5B: {
        g = c[pc++]; uint8_t ligne = c[pc++]; uint16_t t = lu16(c + pc); pc += 2; b = POP(); a = POP();
        char s[64]; if (t < m->nbTextes) vm_texte(m->textes[t], m->longTextes[t], a, b, s, sizeof s); else s[0] = 0;
        h->oled(g, ligne, s); break;
      }
      case 0x5C: g = c[pc++]; PUSH(h->freq(g)); break;
      case 0x5D: g = c[pc++]; x = POP(); PUSH(h->memlire(g, x)); break;
      case 0x5E: g = c[pc++]; x = POP(); h->memecr(g, x); break;
      default: m->erreur = "code inconnu"; pc = L;
    }
  }
  m->cycles++;
}
