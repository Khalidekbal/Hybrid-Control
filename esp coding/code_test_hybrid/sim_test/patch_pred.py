"""Add the 20 ms pendulum predictor to a main.c copy. Usage: patch_pred.py IN OUT [steps]"""
import sys
src, dst = sys.argv[1], sys.argv[2]
steps = sys.argv[3] if len(sys.argv) > 3 else "4"
s = open(src, encoding="utf-8").read()
s = s.replace("#define STAB_DZ_MIN_V 0.05f", "#define STAB_DZ_MIN_V 0.05f", 1)
defs = f"""
// Pendulum-coupling delay compensation (rig fit 15 Dec 2026: the pendulum feels the
// motor-shaft arm motion ~20 ms late, gearbox backlash). In STABILIZE the pendulum state is
// predicted STAB_PRED_STEPS ticks ahead from the arm motion of the last STAB_PRED_STEPS ticks,
// which the pendulum has not felt yet. 0 = off.
#ifndef STAB_PRED_STEPS
#define STAB_PRED_STEPS {steps}
#endif
#define STAB_PRED_KP 0.70f // pendulum accel per arm accel (fit_pendulum.py)
#define ARM_HIST_N 8
static float th0Hist[ARM_HIST_N], w0Hist[ARM_HIST_N];
static int armHistIdx = 0;
"""
anchor = "static float compute_stabilize_volts(float th0, float dth0, float th1,\n                                     float dth1, float dt) {\n  float u = 0.0f;\n"
assert s.count(anchor) == 1
pred = """
  if (STAB_PRED_STEPS > 0) {
    const float T = STAB_PRED_STEPS * CTRL_DT;
    int j = armHistIdx - 1 - STAB_PRED_STEPS;
    while (j < 0)
      j += ARM_HIST_N;
    float dv = dth0 - w0Hist[j];                // arm velocity change not yet felt
    float dx = th0 - th0Hist[j] - w0Hist[j] * T; // arm displacement beyond constant speed
    float g = pendW0sq * sinf(th1);
    float c = cosf(th1);
    float th1p = th1 + dth1 * T + 0.5f * g * T * T + STAB_PRED_KP * c * dx;
    float dth1p = dth1 + g * T + STAB_PRED_KP * c * dv;
    th1 = th1p;
    dth1 = dth1p;
  }
"""
s = s.replace(anchor, defs + anchor + pred)
hist_anchor = "    prevTheta1Raw = theta1Raw;\n"
assert s.count(hist_anchor) == 1
s = s.replace(hist_anchor, hist_anchor + "    th0Hist[armHistIdx] = theta0;\n    w0Hist[armHistIdx] = dTheta0;\n    armHistIdx = (armHistIdx + 1) % ARM_HIST_N;\n")
open(dst, "w", encoding="utf-8").write(s)
