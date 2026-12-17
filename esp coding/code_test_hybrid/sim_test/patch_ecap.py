"""Add an energy window to capture_ready. Usage: patch_ecap.py IN OUT EMIN EMAX"""
import sys
src, dst, lo, hi = sys.argv[1:5]
s = open(src, encoding="utf-8").read()
old = "         fabsf(th0) < CAPTURE_ARM_DEG * d2r && fabsf(dth0) < CAPTURE_ARM_VEL;\n}"
new = ("         fabsf(th0) < CAPTURE_ARM_DEG * d2r && fabsf(dth0) < CAPTURE_ARM_VEL &&\n"
       "         pendulum_energy(th1, dth1) > CAPTURE_E_MIN &&\n"
       "         pendulum_energy(th1, dth1) < CAPTURE_E_MAX;\n}")
assert s.count(old) == 1
s = s.replace(old, new)
anchor = "#define CAPTURE_ARM_VEL 8.0f"
assert s.count(anchor) == 1
i = s.index(anchor); j = s.index("\n", i)
s = s[:j + 1] + (f"#define CAPTURE_E_MIN ({lo}f) // energy window (0 = exactly upright): rig 15 Dec, catches\n"
                 f"#define CAPTURE_E_MAX ({hi}f)  // below -0.01 or above +0.07 were lost\n") + s[j + 1:]
# pendulum_energy must be declared before capture_ready
if s.index("static inline float pendulum_energy") > s.index("static bool capture_ready"):
    raise SystemExit("energy helper defined after capture_ready")
open(dst, "w", encoding="utf-8").write(s)
