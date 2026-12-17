"""PD-part scan for the PID stabilizer (linear firmware loop, see pp_design.py). LINEAR ANALYSIS ONLY."""
import itertools, numpy as np
from pp_design import NOM, loop_matrix, rho, loop_modes, K_LQR
GRID=list(itertools.product((3,4,5),(.75,1,1.25),(.75,1,1.25),(.85,1,1.15),(.95,1,1.05)))
def frac(K):
    bad=0
    for nd,fb,fa,fk,fw in GRID:
        p=dict(NOM,Bu=NOM["Bu"]*fb,a=NOM["a"]*fa,Kp=NOM["Kp"]*fk,w2=NOM["w2"]*fw)
        bad+=max(abs(np.linalg.eigvals(loop_matrix(K,p,nd))))>=1
    return bad
def gm(K):
    return all(rho(K,dict(NOM,Bu=NOM["Bu"]*f))<1 for f in (.75,1,1.25))
def row(K):
    zm,fz=loop_modes(K); return frac(K),zm,fz,rho(K),gm(K)
if __name__=="__main__":
    for nm,K in (("LQR v4",K_LQR),("PP v1",np.array([-1.414,-1.201,26.334,2.408])),("PD=v1",np.array([-1.5,-0.8,22,2.2]))):
        print(nm,K,"unstable corners %d/243, loop zeta_min %.2f @ %.2f Hz, rho %.4f, Bu+/-25%% ok %s"%row(K))
    rows=[]
    for kp,kd,ka,kv in itertools.product((18,20,22,24,26),(2.2,2.4,2.6),(-0.6,-0.8,-1.0,-1.2,-1.5),(-0.8,-1.0,-1.2)):
        K=np.array([ka,kv,kp,kd]); 
        if rho(K)>=1: continue
        rows.append((row(K),K))
    rows.sort(key=lambda r:(r[0][0],-r[0][1]))
    print("\nbest 25 by unstable corners, then damping")
    for (b,zm,fz,r,g),K in rows[:25]:
        print(f"KP_ARM {K[0]:5.2f} KD_ARM {K[1]:5.2f} KP_PEN {K[2]:4.0f} KD_PEN {K[3]:.1f} | bad {b:3d}/243 zeta_min {zm:.2f} @ {fz:.2f} Hz rho {r:.4f} Bu+/-25 {g}")
