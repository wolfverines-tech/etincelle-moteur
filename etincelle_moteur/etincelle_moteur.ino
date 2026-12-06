// Programmateur ESP32 — moteur intégré pour ESP32, ESP32-S3 et ESP32-C3
// Flashé une seule fois par l'appli. Il reçoit ensuite les programmes (USB ou WiFi), les garde en mémoire
// et les exécute toutes les 10 ms dans la machine virtuelle (vm.c). Il sert aussi la page du tableau de bord.
#include <Arduino.h>
#include <WiFi.h>
#include <WebServer.h>
#include <ESPmDNS.h>
#include <Preferences.h>
#include <LittleFS.h>
#include <Wire.h>
#include <OneWire.h>
#include <DallasTemperature.h>
#include <DHT.h>
#include <Adafruit_NeoPixel.h>
#include <Adafruit_GFX.h>
#include <Adafruit_SSD1306.h>
#include "vm.h"
#include "page.h"
#include "flux.h"

#define VERSION_MOTEUR "1.1"
#if defined(CONFIG_IDF_TARGET_ESP32S3)
#define NOM_PUCE "ESP32-S3"
#elif defined(CONFIG_IDF_TARGET_ESP32C3)
#define NOM_PUCE "ESP32-C3"
#else
#define NOM_PUCE "ESP32"
#endif

#define TAILLE_MAX 32768
#define VARS_MAX 4096
// Gros tampons pris sur le tas au démarrage (la RAM statique de l'ESP32 classique est limitée)
static uint8_t *prog = nullptr, *recu = nullptr;
static uint32_t tailleProg = 0, tailleRecue = 0, tailleAttendue = 0;
static float *vars = nullptr;
static vm_t vm;
static bool programmeOk = false, enMarche = false;
static const char *erreurProg = "aucun programme";
static uint32_t dernierCycle = 0;
static float dureeCycleMax = 0;

Preferences memoires;
WebServer serveur(80);
static String nomWifi, ssid, motDePasse; static int modeWifi = 0; static String adresseIp = "";

// ---------------------------------------------------------------- périphériques
struct Thermo { uint8_t g; OneWire *ow; DallasTemperature *dt; float val; uint32_t t; bool demande; };
struct Hygro { uint8_t g; DHT *d; float t, h; };
struct Sonar { uint8_t trig, echo; float cm; uint32_t t; };
struct Bande { uint8_t g; Adafruit_NeoPixel *p; bool change; };
struct Compteur { uint8_t g; volatile uint32_t n; float hz; uint32_t t; };
static Thermo thermos[4]; static int nbThermos = 0;
static Hygro hygros[4]; static int nbHygros = 0;
static Sonar sonars[4]; static int nbSonars = 0;
static Bande bandes[4]; static int nbBandes = 0;
static Compteur compteurs[4]; static int nbCompteurs = 0;
static Adafruit_SSD1306 *ecran = nullptr; static uint8_t ecranSda = 255; static uint8_t ecranTaille = 1;
static String lignesEcran[4]; static bool ecranChange = false; static uint32_t ecranMaj = 0;
static uint8_t modeBroche[64]; static float valeurBroche[64];

static void IRAM_ATTR impulsion(void *arg) { Compteur *c = (Compteur *)arg; c->n = c->n + 1; }

static void libererPeripheriques() {
  for (int i = 0; i < 64; i++) {
    if (modeBroche[i] == M_PWM || modeBroche[i] == M_SERVO) ledcDetach(i);
    if (modeBroche[i] == M_COMPTEUR) detachInterrupt(digitalPinToInterrupt(i));
    if (modeBroche[i]) pinMode(i, INPUT);
    modeBroche[i] = 0; valeurBroche[i] = 0;
  }
  for (int i = 0; i < nbThermos; i++) { delete thermos[i].dt; delete thermos[i].ow; }
  for (int i = 0; i < nbHygros; i++) delete hygros[i].d;
  for (int i = 0; i < nbBandes; i++) { bandes[i].p->clear(); bandes[i].p->show(); delete bandes[i].p; }
  if (ecran) { ecran->clearDisplay(); ecran->display(); delete ecran; ecran = nullptr; ecranSda = 255; }
  nbThermos = nbHygros = nbSonars = nbBandes = nbCompteurs = 0;
  for (int i = 0; i < 4; i++) lignesEcran[i] = "";
}

static void preparerBroches() {
  for (int k = 0; k < vm.nbBroches; k++) {
    const vm_broche_t &b = vm.broches[k]; uint8_t g = b.gpio; if (g >= 64) continue;
    modeBroche[g] = b.mode;
    switch (b.mode) {
      case M_ENTREE: pinMode(g, b.p0 == 1 ? INPUT_PULLUP : b.p0 == 2 ? INPUT_PULLDOWN : INPUT); break;
      case M_SORTIE: pinMode(g, OUTPUT); digitalWrite(g, LOW); break;
      case M_ANALOGIQUE: pinMode(g, INPUT); break;
      case M_PWM: ledcAttach(g, b.p1 ? b.p1 : 5000, 10); ledcWrite(g, 0); break;
      case M_SERVO: ledcAttach(g, 50, 14); break;
      case M_DS18B20: if (nbThermos < 4) {
          Thermo &t = thermos[nbThermos++]; t.g = g; t.ow = new OneWire(g); t.dt = new DallasTemperature(t.ow);
          t.dt->begin(); t.dt->setWaitForConversion(false); t.dt->requestTemperatures(); t.t = millis(); t.demande = true; t.val = 0;
        } break;
      case M_DHT: if (nbHygros < 4) { Hygro &h = hygros[nbHygros++]; h.g = g; h.d = new DHT(g, b.p0 == 11 ? DHT11 : DHT22); h.d->begin(); h.t = h.h = 0; } break;
      case M_SONAR: if (nbSonars < 4) { Sonar &s = sonars[nbSonars++]; s.trig = g; s.echo = b.p1; s.cm = 0; s.t = 0; pinMode(g, OUTPUT); digitalWrite(g, LOW); pinMode(b.p1, INPUT); if (b.p1 < 64) modeBroche[b.p1] = M_ENTREE; } break;
      case M_PIXELS: if (nbBandes < 4) { Bande &p = bandes[nbBandes++]; p.g = g; p.p = new Adafruit_NeoPixel(b.p1 ? b.p1 : 1, g, NEO_GRB + NEO_KHZ800); p.p->begin(); p.p->clear(); p.p->show(); p.change = false; } break;
      case M_OLED: if (!ecran) {
          Wire.begin(g, b.p1); ecran = new Adafruit_SSD1306(128, 64, &Wire, -1);
          if (!ecran->begin(SSD1306_SWITCHCAPVCC, 0x3C)) { delete ecran; ecran = nullptr; break; }
          ecranSda = g; ecranTaille = b.p0 == 2 ? 2 : 1; ecran->cp437(true); ecran->clearDisplay(); ecran->display(); ecranChange = true;
          if (b.p1 < 64) modeBroche[b.p1] = M_SORTIE;
        } break;
      case M_COMPTEUR: if (nbCompteurs < 4) {
          Compteur &c = compteurs[nbCompteurs++]; c.g = g; c.n = 0; c.hz = 0; c.t = millis(); pinMode(g, INPUT);
          attachInterruptArg(digitalPinToInterrupt(g), impulsion, &c, RISING);
        } break;
    }
  }
}

// tâches de fond des capteurs lents (appelées hors du cycle)
static void tachesPeripheriques() {
  uint32_t t = millis();
  for (int i = 0; i < nbThermos; i++) {
    Thermo &c = thermos[i];
    if (c.demande && t - c.t >= 800) { float v = c.dt->getTempCByIndex(0); if (v > -100) c.val = v; c.dt->requestTemperatures(); c.t = t; }
  }
  for (int i = 0; i < nbSonars; i++) {
    Sonar &s = sonars[i];
    if (t - s.t >= 100) {
      s.t = t; digitalWrite(s.trig, LOW); delayMicroseconds(2); digitalWrite(s.trig, HIGH); delayMicroseconds(10); digitalWrite(s.trig, LOW);
      unsigned long d = pulseIn(s.echo, HIGH, 25000); s.cm = d ? d / 58.0f : 0;
    }
  }
  for (int i = 0; i < nbCompteurs; i++) {
    Compteur &c = compteurs[i];
    if (t - c.t >= 1000) { noInterrupts(); uint32_t n = c.n; c.n = 0; interrupts(); c.hz = n * 1000.0f / (t - c.t); c.t = t; }
  }
  for (int i = 0; i < nbHygros; i++) {
    float a = hygros[i].d->readTemperature(), b = hygros[i].d->readHumidity();
    if (!isnan(a)) { hygros[i].t = a; }
    if (!isnan(b)) { hygros[i].h = b; }
  }
}
// fin de cycle : envoyer ce qui a changé aux bandeaux et à l'écran
static void finCycle() {
  for (int i = 0; i < nbBandes; i++) if (bandes[i].change) { bandes[i].p->show(); bandes[i].change = false; }
  if (ecran && ecranChange && millis() - ecranMaj > 100) {
    ecran->clearDisplay(); ecran->setTextSize(ecranTaille); ecran->setTextColor(SSD1306_WHITE);
    for (int l = 0; l < 4; l++) {
      ecran->setCursor(0, l * 16);
      for (unsigned j = 0; j < lignesEcran[l].length(); j++) { uint8_t ch = (uint8_t)lignesEcran[l][j]; ecran->write(ch == 0xB0 ? (uint8_t)0xF8 : ch); }
    }
    ecran->display(); ecranChange = false; ecranMaj = millis();
  }
}

// ---------------------------------------------------------------- fonctions matérielles de la machine virtuelle
static int h_din(uint8_t g) { return digitalRead(g); }
static void h_dout(uint8_t g, int v) { if (g < 64 && modeBroche[g] == M_SORTIE) { digitalWrite(g, v ? HIGH : LOW); valeurBroche[g] = v; } }
static float h_ain(uint8_t g) { return analogRead(g); }
static float h_ainmv(uint8_t g) { return analogReadMilliVolts(g); }
static void h_pwm(uint8_t g, float p) { if (g < 64 && modeBroche[g] == M_PWM) { ledcWrite(g, (uint32_t)(p * 1023.0f / 100.0f + 0.5f)); valeurBroche[g] = p; } }
static void h_servo(uint8_t g, float us) { if (g < 64 && modeBroche[g] == M_SERVO) { if (us < 300) us = 300; if (us > 2700) us = 2700; ledcWrite(g, (uint32_t)(us * 16383.0f / 20000.0f)); valeurBroche[g] = us; } }
static float h_temp(uint8_t g) { for (int i = 0; i < nbThermos; i++) if (thermos[i].g == g) return thermos[i].val; return 0; }
static float h_dhtt(uint8_t g) { for (int i = 0; i < nbHygros; i++) if (hygros[i].g == g) return hygros[i].t; return 0; }
static float h_dhth(uint8_t g) { for (int i = 0; i < nbHygros; i++) if (hygros[i].g == g) return hygros[i].h; return 0; }
static float h_sonar(uint8_t g) { for (int i = 0; i < nbSonars; i++) if (sonars[i].trig == g) return sonars[i].cm; return 0; }
static void h_pixel(uint8_t g, int n, int r, int v, int b) {
  for (int i = 0; i < nbBandes; i++) if (bandes[i].g == g) {
    Adafruit_NeoPixel *p = bandes[i].p; uint32_t c = p->Color(r, v, b);
    int debut = n <= 0 ? 0 : n - 1, fin = n <= 0 ? p->numPixels() : n;
    for (int k = debut; k < fin && k < (int)p->numPixels(); k++) if (p->getPixelColor(k) != c) { p->setPixelColor(k, c); bandes[i].change = true; }
  }
}
static void h_oled(uint8_t g, int ligne, const char *t) { if (ecran && g == ecranSda && ligne >= 0 && ligne < 4 && lignesEcran[ligne] != t) { lignesEcran[ligne] = t; ecranChange = true; } }
static float h_freq(uint8_t g) { for (int i = 0; i < nbCompteurs; i++) if (compteurs[i].g == g) return compteurs[i].hz; return 0; }
static float h_memlire(uint8_t k, float d) { char cle[8]; snprintf(cle, sizeof cle, "m%u", k); return memoires.isKey(cle) ? memoires.getFloat(cle, d) : d; }
static void h_memecr(uint8_t k, float x) { char cle[8]; snprintf(cle, sizeof cle, "m%u", k); memoires.putFloat(cle, x); }
static const vm_hal_t HAL = { h_din, h_dout, h_ain, h_ainmv, h_pwm, h_servo, h_temp, h_dhtt, h_dhth, h_sonar, h_pixel, h_oled, h_freq, h_memlire, h_memecr };

// ---------------------------------------------------------------- programme
static uint32_t fnv(const uint8_t *b, uint32_t n) { uint32_t h = 0x811C9DC5; for (uint32_t i = 0; i < n; i++) { h ^= b[i]; h *= 0x01000193; } return h; }

static bool demarrerProgramme(uint8_t *b, uint32_t n) {
  libererPeripheriques();
  programmeOk = false; enMarche = false;
  const char *e = vm_charger(&vm, b, n, vars, VARS_MAX);
  if (e) { erreurProg = e; return false; }
  programmeOk = true; erreurProg = nullptr; tailleProg = n;
  preparerBroches(); dureeCycleMax = 0;
  enMarche = true; dernierCycle = millis();
  return true;
}
// programme reçu : vérifié, gardé en mémoire, puis lancé
static bool installerProgramme(uint32_t n) {
  vm_t essai; static float essaiVars[8];
  const char *e = vm_charger(&essai, recu, n, essaiVars, 8);
  if (e && strcmp(e, "trop de variables") != 0) { erreurProg = e; return false; }
  File f = LittleFS.open("/prog.bin", "w"); if (f) { f.write(recu, n); f.close(); }
  uint8_t *t = prog; prog = recu; recu = t;
  return demarrerProgramme(prog, n);
}
static void effacerProgramme() { libererPeripheriques(); LittleFS.remove("/prog.bin"); programmeOk = false; enMarche = false; erreurProg = "aucun programme"; tailleProg = 0; }

static String infoJson() {
  String s = "{\"moteur\":\"" VERSION_MOTEUR "\",\"puce\":\"" NOM_PUCE "\",\"programme\":";
  s += programmeOk ? "true" : "false";
  s += ",\"marche\":"; s += enMarche ? "true" : "false";
  s += ",\"signature\":"; s += programmeOk ? String(vm.signature) : "0";
  s += ",\"vars\":"; s += programmeOk ? String(vm.nbVars) : "0";
  s += ",\"cycles\":"; s += programmeOk ? String(vm.cycles) : "0";
  s += ",\"cycleMax\":"; s += String(dureeCycleMax, 1);
  s += ",\"nom\":\""; s += nomWifi; s += "\",\"wifi\":"; s += String(modeWifi);
  s += ",\"ssid\":\""; s += ssid; s += "\",\"ip\":\""; s += adresseIp; s += "\"";
  const char *e = vm.erreur ? vm.erreur : erreurProg;
  if (e) { s += ",\"erreur\":\""; s += e; s += "\""; }
  s += "}";
  return s;
}

// ---------------------------------------------------------------- WiFi
static void demarrerWifi() {
  Preferences prefs; prefs.begin("wifi", true);
  modeWifi = prefs.getInt("mode", 0); ssid = prefs.getString("ssid", ""); motDePasse = prefs.getString("pass", "");
  char defaut[24]; uint64_t mac = ESP.getEfuseMac(); snprintf(defaut, sizeof defaut, "esp32-%04X", (unsigned)((mac >> 32) & 0xFFFF));
  nomWifi = prefs.getString("nom", defaut);
  prefs.end();
  WiFi.persistent(false);
  if (modeWifi == 2) { WiFi.mode(WIFI_OFF); adresseIp = ""; return; }
  if (modeWifi == 1 && ssid.length()) {
    WiFi.mode(WIFI_STA); WiFi.setHostname(nomWifi.c_str()); WiFi.begin(ssid.c_str(), motDePasse.c_str());
    uint32_t t = millis(); while (WiFi.status() != WL_CONNECTED && millis() - t < 12000) delay(100);
    if (WiFi.status() == WL_CONNECTED) { adresseIp = WiFi.localIP().toString(); MDNS.begin(nomWifi.c_str()); MDNS.addService("http", "tcp", 80); return; }
  }
  // point d'accès de l'ESP32 (réglage par défaut, ou réseau introuvable)
  WiFi.mode(WIFI_AP); WiFi.softAP(nomWifi.c_str(), "programme");
  adresseIp = WiFi.softAPIP().toString(); MDNS.begin(nomWifi.c_str()); MDNS.addService("http", "tcp", 80);
}
static void reglerWifi(int mode, const String &s, const String &p, const String &nom) {
  Preferences prefs; prefs.begin("wifi", false); prefs.putInt("mode", mode); prefs.putString("ssid", s); prefs.putString("pass", p); if (nom.length()) prefs.putString("nom", nom); prefs.end();
}

// ---------------------------------------------------------------- pages web
static void entetes() { serveur.sendHeader("Access-Control-Allow-Origin", "*"); serveur.sendHeader("Cache-Control", "no-store"); }
static String nombreJson(float x) { if (isnan(x) || isinf(x)) return "0"; return String(x, 4); }
static void pageTdb() {
  entetes(); String s = "{\"nom\":\""; s += nomWifi; s += "\",\"elements\":[";
  if (programmeOk) for (int k = 0; k < vm.nbTdb; k++) {
    const vm_tdb_t &t = vm.tdb[k]; if (k) s += ",";
    s += "{\"t\":" + String(t.type) + ",\"o\":" + String(t.opt) + ",\"v\":" + String(t.v) + ",\"min\":" + nombreJson(t.min) + ",\"max\":" + nombreJson(t.max) + ",\"pas\":" + nombreJson(t.pas) + ",\"lib\":\"";
    for (const char *p = t.lib; *p; p++) { if (*p == '"' || *p == '\\') s += '\\'; s += *p; }
    s += "\",\"u\":\""; for (const char *p = t.unite; *p; p++) { if (*p == '"' || *p == '\\') s += '\\'; s += *p; } s += "\"}";
  }
  s += "]}"; serveur.send(200, "application/json; charset=iso-8859-1", s);
}
static void pageEtat() {
  entetes(); String s = "{\"v\":[";
  if (programmeOk) for (int k = 0; k < vm.nbTdb; k++) { if (k) s += ","; s += nombreJson(vars[vm.tdb[k].v]); }
  s += "]}"; serveur.send(200, "application/json", s);
}
static void pageVars() {
  entetes(); int d = serveur.arg("d").toInt(), n = serveur.arg("n").toInt(); String s = "[";
  if (programmeOk) for (int k = d; k < d + n && k < vm.nbVars; k++) { if (k > d) s += ","; s += nombreJson(vars[k]); }
  s += "]"; serveur.send(200, "application/json", s);
}
static void pageEcrire() {
  entetes(); int v = serveur.arg("v").toInt(); float x = serveur.arg("x").toFloat();
  if (programmeOk && v >= 0 && v < vm.nbVars) vars[v] = x;
  serveur.send(200, "text/plain", "ok");
}
static String brochesJson() {
  String s = "[";
  bool premier = true;
  for (int g = 0; g < 64; g++) if (modeBroche[g]) {
    if (!premier) { s += ","; }
    premier = false;
    float x = (modeBroche[g] == M_PWM || modeBroche[g] == M_SERVO) ? valeurBroche[g] : modeBroche[g] == M_ANALOGIQUE ? analogRead(g) : digitalRead(g);
    s += "[" + String(g) + "," + String(modeBroche[g]) + "," + nombreJson(x) + "]";
  }
  return s + "]";
}
static void pageProgramme() {
  entetes(); String h = serveur.arg("plain"); uint32_t n = h.length() / 2;
  if (n < 24 || n > TAILLE_MAX) { serveur.send(400, "application/json", "{\"ok\":false,\"erreur\":\"taille du programme\"}"); return; }
  for (uint32_t i = 0; i < n; i++) { char t[3] = { h[2 * i], h[2 * i + 1], 0 }; recu[i] = (uint8_t)strtoul(t, nullptr, 16); }
  bool ok = installerProgramme(n);
  serveur.send(200, "application/json", ok ? "{\"ok\":true}" : String("{\"ok\":false,\"erreur\":\"") + erreurProg + "\"}");
}

// ---------------------------------------------------------------- liaison USB (trames binaires)
// trame : E7 1A commande longueur(2) données… somme(XOR) ; réponse : même forme, commande | 0x80
static Flux fluxUsb;
#if ARDUINO_USB_CDC_ON_BOOT
static Flux fluxUart;
#endif
static void repondre(Flux &f, uint8_t cmd, const uint8_t *d, uint16_t n) {
  uint8_t e[5] = { 0xE7, 0x1A, (uint8_t)(cmd | 0x80), (uint8_t)(n & 0xFF), (uint8_t)(n >> 8) };
  uint8_t s = e[2] ^ e[3] ^ e[4]; for (uint16_t i = 0; i < n; i++) s ^= d[i];
  f.s->write(e, 5); if (n) f.s->write(d, n); f.s->write(&s, 1);
}
static void repondreTexte(Flux &f, uint8_t cmd, const String &t) { repondre(f, cmd, (const uint8_t *)t.c_str(), t.length()); }
static uint16_t lu16(const uint8_t *p) { return p[0] | (p[1] << 8); }
static uint32_t lu32(const uint8_t *p) { return p[0] | (p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24); }
static void traiter(Flux &f) {
  const uint8_t *d = f.data; uint16_t n = f.lon;
  switch (f.cmd) {
    case 'I': repondreTexte(f, 'I', infoJson()); break;
    case 'P': tailleAttendue = n >= 4 ? lu32(d) : 0; tailleRecue = 0;
      repondreTexte(f, 'P', tailleAttendue > TAILLE_MAX ? "trop grand" : "ok"); break;
    case 'D': {
      uint16_t o = lu16(d); uint32_t pos = (uint32_t)o * 1024; uint16_t k = n - 2;
      if (pos + k > TAILLE_MAX) { repondreTexte(f, 'D', "trop grand"); break; }
      memcpy(recu + pos, d + 2, k); if (pos + k > tailleRecue) tailleRecue = pos + k; repondreTexte(f, 'D', "ok"); break;
    }
    case 'F': {
      uint32_t h = lu32(d);
      if (tailleRecue != tailleAttendue || fnv(recu, tailleRecue) != h) { repondreTexte(f, 'F', "{\"ok\":false,\"erreur\":\"transmission incomplète\"}"); break; }
      bool ok = installerProgramme(tailleRecue);
      repondreTexte(f, 'F', ok ? "{\"ok\":true}" : String("{\"ok\":false,\"erreur\":\"") + erreurProg + "\"}"); break;
    }
    case 'V': {
      uint16_t a = lu16(d), k = lu16(d + 2); if (k > 256) k = 256;
      static uint8_t r[1024]; uint16_t m = 0;
      for (uint16_t i = 0; i < k; i++) { float x = (programmeOk && a + i < vm.nbVars) ? vars[a + i] : 0; memcpy(r + m, &x, 4); m += 4; }
      repondre(f, 'V', r, m); break;
    }
    case 'W': { uint16_t a = lu16(d); float x; memcpy(&x, d + 2, 4); if (programmeOk && a < vm.nbVars) vars[a] = x; repondreTexte(f, 'W', "ok"); break; }
    case 'L': repondreTexte(f, 'L', brochesJson()); break;
    case 'R': if (programmeOk) { vm_reinit(&vm); libererPeripheriques(); preparerBroches(); } repondreTexte(f, 'R', "ok"); break;
    case 'S': if (programmeOk) enMarche = n && d[0]; repondreTexte(f, 'S', "ok"); break;
    case 'E': effacerProgramme(); repondreTexte(f, 'E', "ok"); break;
    case 'C': { // réglage du WiFi : mode \n ssid \n mot de passe \n nom
      String t; for (uint16_t i = 0; i < n; i++) t += (char)d[i];
      int a = t.indexOf('\n'), b = t.indexOf('\n', a + 1), c = t.indexOf('\n', b + 1);
      if (a < 0 || b < 0 || c < 0) { repondreTexte(f, 'C', "format"); break; }
      reglerWifi(t.substring(0, a).toInt(), t.substring(a + 1, b), t.substring(b + 1, c), t.substring(c + 1));
      repondreTexte(f, 'C', "ok"); delay(200); ESP.restart(); break;
    }
    default: repondreTexte(f, '?', "commande inconnue");
  }
}
static void lireFlux(Flux &f) {
  int budget = 2048;
  while (f.s->available() && budget-- > 0) {
    uint8_t c = f.s->read();
    switch (f.etat) {
      case 0: if (c == 0xE7) f.etat = 1; break;
      case 1: f.etat = c == 0x1A ? 2 : (c == 0xE7 ? 1 : 0); break;
      case 2: f.cmd = c; f.somme = c; f.etat = 3; break;
      case 3: f.lon = c; f.somme ^= c; f.etat = 4; break;
      case 4: f.lon |= c << 8; f.somme ^= c; f.recuN = 0; f.etat = f.lon > sizeof f.data ? 0 : (f.lon ? 5 : 6); break;
      case 5: f.data[f.recuN++] = c; f.somme ^= c; if (f.recuN >= f.lon) f.etat = 6; break;
      case 6: f.etat = 0; if (c == f.somme) traiter(f); break;
    }
  }
}

// ---------------------------------------------------------------- démarrage et boucle
void setup() {
  prog = (uint8_t *)malloc(TAILLE_MAX);
  recu = (uint8_t *)malloc(TAILLE_MAX);
  vars = (float *)calloc(VARS_MAX, sizeof(float));
  Serial.begin(115200);
#if ARDUINO_USB_CDC_ON_BOOT
  Serial0.begin(115200);
  fluxUart.s = &Serial0;
#endif
  fluxUsb.s = &Serial;
  memset(modeBroche, 0, sizeof modeBroche);
  LittleFS.begin(true);
  memoires.begin("memoires", false);
  File f = LittleFS.open("/prog.bin", "r");
  if (f) { uint32_t n = f.size(); if (n <= TAILLE_MAX) { f.read(prog, n); demarrerProgramme(prog, n); } f.close(); }
  demarrerWifi();
  serveur.on("/", HTTP_GET, []() { entetes(); serveur.send_P(200, "text/html; charset=utf-8", PAGE_TDB); });
  serveur.on("/info", HTTP_GET, []() { entetes(); serveur.send(200, "application/json", infoJson()); });
  serveur.on("/tdb", HTTP_GET, pageTdb);
  serveur.on("/etat", HTTP_GET, pageEtat);
  serveur.on("/vars", HTTP_GET, pageVars);
  serveur.on("/ecrire", HTTP_GET, pageEcrire);
  serveur.on("/broches", HTTP_GET, []() { entetes(); serveur.send(200, "application/json", brochesJson()); });
  serveur.on("/programme", HTTP_POST, pageProgramme);
  serveur.on("/marche", HTTP_GET, []() { entetes(); if (programmeOk) enMarche = serveur.arg("x").toInt() != 0; serveur.send(200, "text/plain", "ok"); });
  serveur.on("/reinit", HTTP_GET, []() { entetes(); if (programmeOk) { vm_reinit(&vm); libererPeripheriques(); preparerBroches(); } serveur.send(200, "text/plain", "ok"); });
  serveur.on("/wifi", HTTP_GET, []() {
    entetes(); reglerWifi(serveur.arg("mode").toInt(), serveur.arg("ssid"), serveur.arg("pass"), serveur.arg("nom"));
    serveur.send(200, "text/plain", "ok"); delay(300); ESP.restart();
  });
  serveur.onNotFound([]() { entetes(); serveur.send(404, "text/plain", "introuvable"); });
  serveur.begin();
}

void loop() {
  lireFlux(fluxUsb);
#if ARDUINO_USB_CDC_ON_BOOT
  lireFlux(fluxUart);
#endif
  serveur.handleClient();
  uint32_t t = millis();
  if (programmeOk && enMarche && t - dernierCycle >= 10) {
    float dt = (float)(t - dernierCycle); if (dt > 1000) dt = 10;
    dernierCycle = t;
    uint32_t u = micros();
    vm_cycle(&vm, &HAL, dt);
    finCycle();
    float d = (micros() - u) / 1000.0f; if (d > dureeCycleMax) dureeCycleMax = d;
  }
  tachesPeripheriques();
  delay(1);
}
