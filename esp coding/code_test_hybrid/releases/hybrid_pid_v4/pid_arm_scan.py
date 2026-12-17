"""Pendulum PD + arm PID (integral of th0) in the full firmware loop. LINEAR ANALYSIS ONLY.
u = -(KP_ARM th0 + KD_ARM dth0 + KP_PEN th1 + KD_PEN dth1 + KI_ARM xi),  xi += th0*dt."""
import itertools, sys, numpy as np
from pp_design import NOM
from pid_design import loop_matrix_pid
GRID=list(itertools.product((3,4,5),(.75,1,1.25),(.75,1,1.25),(.85,1,1.15),(.95,1,1.05)))
def P(fb=1,fa=1,fk=1,fw=1): return dict(NOM,Bu=NOM["Bu"]*fb,a=NOM["a"]*fa,Kp=NOM["Kp"]*fk,w2=NOM["w2"]*fw)
def rho(K,Ki,p=NOM,nd=4): return max(abs(np.linalg.eigvals(loop_matrix_pid(K,Ki,p,nd,on="th0"))))
def bad(K,Ki): return sum(rho(K,Ki,P(fb,fa,fk,fw),nd)>=1 for nd,fb,fa,fk,fw in GRID)
def modes(K,Ki,p=NOM,nd=4):
    z=np.linalg.eigvals(loop_matrix_pid(K,Ki,p,nd,on="th0")); z=z[abs(z)>0.6]
    s=np.log(z.astype(complex))/0.005; s=s[(abs(s)<30)&(abs(s)>1e-6)]
    zm=min(s,key=lambda v:-v.real/abs(v)); slow=max(s,key=lambda v:v.real)
    return -zm.real/abs(zm), abs(zm.imag)/2/np.pi, slow.real
def line(K,Ki):
    z,f,sl=modes(K,Ki); return f"bad {bad(K,Ki):3d}/243 zeta_min {z:.2f} @ {f:.2f} Hz slowest Re {sl:.2f} rho {rho(K,Ki):.4f} Bu x.75/1/1.25 rho {rho(K,Ki,P(.75)):.4f}/{rho(K,Ki,P()):.4f}/{rho(K,Ki,P(1.25)):.4f}"
if __name__=="__main__":
    for K in ([-1.5,-1.2,22,2.2],[-1.414,-1.201,26.334,2.408],[-1.2,-1.2,22,2.6],[-1.0,-1.2,22,2.6],[-1.5,-1.2,22,2.6],[-1.2,-1.2,22,2.4]):
        for Ki in (0,-0.3,-0.6,-1.0,-1.5):
            print(K,"KI_ARM",Ki,line(np.array(K,float),Ki))
