/* furuta_enc.h : quadrature encoders exactly as main.c (release "Final version Hybrid Controllers HW"):
   internal pull-ups on A/B, interrupt on any edge, 16-entry QTAB state table (invalid transitions count 0). */
#ifndef FURUTA_ENC_H
#define FURUTA_ENC_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
void furuta_enc_init(void);
void furuta_enc_read(int32_t *arm, int32_t *pen);
#ifdef __cplusplus
}
#endif
#endif
