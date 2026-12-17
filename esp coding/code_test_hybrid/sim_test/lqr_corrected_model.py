import numpy as np, scipy.linalg as L
# average of the two motor families, voltage input
def mdl(K,R,J,b,jf=1.15):
    m,l,r=.04,.0675,.0573; J1=m*.135**2/3*jf
    M=np.array([[J+m*r*r,-m*r*l],[-m*r*l,J1]]); Mi=np.linalg.inv(M)
    A=np.zeros((4,4));B=np.zeros((4,1)) # x=[th0,dth0,th1,dth1]
    F=np.array([[0,-(b+K*K/R),0,0],[0,0,m*9.81*l,-5e-6]]); a=Mi@F; g=Mi@np.array([[K/R],[0]])
    A[0,1]=1;A[2,3]=1;A[1]=a[0];A[3]=a[1];B[1]=g[0];B[3]=g[1]; return A,B
A,B=mdl(.1668,4.2,.00149,.00817); 
def dk(A,B,Q,R):
    M=L.expm(np.block([[A,B],[np.zeros((1,5))]])*.005); Ad,Bd=M[:4,:4],M[:4,4:]
    P=L.solve_discrete_are(Ad,Bd,Q,R); return (np.linalg.solve(R+Bd.T@P@Bd,Bd.T@P@Ad))[0]
print('A',np.round(A,2).tolist(),'B',np.round(B.T,2)); print('poles',np.round(np.linalg.eigvals(A),2))
for q in ([2,.05,20,.2],[5,.1,50,.5]): print(q,np.round(dk(A,B,np.diag(q),np.array([[.05]])),3))
