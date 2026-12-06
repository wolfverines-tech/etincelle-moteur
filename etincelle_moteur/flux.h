// Trame de liaison USB/série — dans un fichier à part pour que les prototypes
// générés automatiquement connaissent ce type.
#pragma once
#include <Arduino.h>
struct Flux { Stream *s; uint8_t etat; uint8_t cmd; uint16_t lon, recuN; uint8_t somme; uint8_t data[1100]; };
