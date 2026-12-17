/* furuta_enc.cpp : see furuta_enc.h. Pins as main.c: ARM_A 25, ARM_B 26, PEN_A 32, PEN_B 33.
   Raw counts, no sign applied (PEN_ENC_SIGN is applied inside the shared controller, as in main.c). */
#include <Arduino.h>
#include "furuta_enc.h"
#define ARM_A 25
#define ARM_B 26
#define PEN_A 32
#define PEN_B 33
static portMUX_TYPE enc_mux = portMUX_INITIALIZER_UNLOCKED;
static volatile int32_t armCount = 0, penCount = 0;
static volatile uint8_t armPrev = 0, penPrev = 0;
static const int8_t QTAB[16] = {0, -1, 1, 0, 1, 0, 0, -1, -1, 0, 0, 1, 0, 1, -1, 0};
static bool inited = false;

static void IRAM_ATTR armISR(void) {
  uint8_t c = ((uint8_t)digitalRead(ARM_A) << 1) | (uint8_t)digitalRead(ARM_B);
  portENTER_CRITICAL_ISR(&enc_mux);
  armCount += QTAB[(armPrev << 2) | c];
  armPrev = c;
  portEXIT_CRITICAL_ISR(&enc_mux);
}
static void IRAM_ATTR penISR(void) {
  uint8_t c = ((uint8_t)digitalRead(PEN_A) << 1) | (uint8_t)digitalRead(PEN_B);
  portENTER_CRITICAL_ISR(&enc_mux);
  penCount += QTAB[(penPrev << 2) | c];
  penPrev = c;
  portEXIT_CRITICAL_ISR(&enc_mux);
}
extern "C" void furuta_enc_init(void) {
  if (inited) return;
  pinMode(ARM_A, INPUT_PULLUP); pinMode(ARM_B, INPUT_PULLUP);
  pinMode(PEN_A, INPUT_PULLUP); pinMode(PEN_B, INPUT_PULLUP);
  armPrev = ((uint8_t)digitalRead(ARM_A) << 1) | (uint8_t)digitalRead(ARM_B);
  penPrev = ((uint8_t)digitalRead(PEN_A) << 1) | (uint8_t)digitalRead(PEN_B);
  attachInterrupt(digitalPinToInterrupt(ARM_A), armISR, CHANGE);
  attachInterrupt(digitalPinToInterrupt(ARM_B), armISR, CHANGE);
  attachInterrupt(digitalPinToInterrupt(PEN_A), penISR, CHANGE);
  attachInterrupt(digitalPinToInterrupt(PEN_B), penISR, CHANGE);
  inited = true;
}
extern "C" void furuta_enc_read(int32_t *arm, int32_t *pen) {
  portENTER_CRITICAL(&enc_mux);
  *arm = armCount; *pen = penCount;
  portEXIT_CRITICAL(&enc_mux);
}
