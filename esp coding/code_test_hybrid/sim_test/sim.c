#include <stdlib.h>
static float GP[16];
#include SRC
// usage: sim seed cmd verbose tend ; plant randomised by seed (seed 0 = nominal fitted)
static double th0,w0,th1=M_PI,w1,cur; static unsigned rs; static int verbose; static double tend; static char cmdc;
static double K,R,L,Jm,b,Tc,Vd,m,l,r,J1,bp,Tp; static double maxarm,tcap=-1; static int ncap; static double cap[4]; static double minz=9; static int sw;
static double tstab; static int fam,lin;
static double U(double a,double c){rs=rs*1664525u+1013904223u; return a+(c-a)*((rs>>8)/16777216.0);}
static void setup(int s){rs=s*7919+13; for(int i=0;i<9;i++)U(0,1);
 m=.040;l=.0675;r=.0573; double ja=1.; K=.1668;R=4.2;L=3e-3;Jm=.00149;b=.00817;Tc=.03;Vd=1.8;bp=3e-6;Tp=1e-4; double jf=1;
 if(s){ fam=s&1; lin=(s>>1)&1; if(fam){K=.44;R=10;L=3e-3;Jm=.0024;b=.0030;}
  K*=U(.9,1.1);R*=U(.9,1.15);Jm*=U(.8,1.25);b*=U(.7,1.3);Tc=U(.01,.06);Vd=U(1.2,2.6);bp=U(1e-6,8e-6);Tp=U(5e-5,3e-4);jf=U(1.0,1.35);l*=U(.95,1.03);}
 J1=m*.135*.135/3*jf; (void)ja; }

static void step(double h,int on,int dir){
 double e=K*w0, v=0;
 if(lin){ double va=dir*12.0*g_duty/256; v=va-e; cur=fabs(v)>Vd?(v-(v>0?Vd:-Vd))/R:0; if(!dir||g_duty==0)cur=0; goto mech;}
 if(on) v=dir*(12-Vd); else v=0;
 if(on){ cur+=h*(v-e-R*cur)/L; }
 else if(cur!=0){ double sg=cur>0?1:-1; double nc=cur+h*(-sg*(12+1.4)-e-R*cur)/L; cur=(nc*sg<0)?0:nc; }
mech:; double s=sin(th1),c=cos(th1);
 double M11=Jm+m*r*r+J1*s*s,M12=-m*r*l*c,M22=J1;
 double f0=K*cur-b*w0-Tc*tanh(w0/.05)-2*J1*s*c*w0*w1-m*r*l*s*w1*w1;
 double f1=J1*s*c*w0*w0+m*9.81*l*s-bp*w1-Tp*tanh(w1/.05);
 double D=M11*M22-M12*M12; double a0=(M22*f0-M12*f1)/D,a1=(M11*f1-M12*f0)/D;
 w0+=h*a0;w1+=h*a1;th0+=h*w0;th1+=h*w1;}
static FILE*flog; static int tickn; static hybrid_state_t ps; static double tcapstate;
static int calib;
static void finish(void){printf("R ncap=%d t=%.2f th1=%.1f dth1=%.2f th0=%.1f dth0=%.2f maxarm=%.0f state=%d stab=%.2f\n",ncap,tcap,cap[0]*57.3,cap[1],cap[2]*57.3,cap[3],maxarm*57.3,hybridState,tstab);exit(0);}
static void plant_tick(void){
 double t=g_us*1e-6; 
 if(hybridState==STATE_SWINGUP) sw=1;
 if(sw && ps==STATE_SWINGUP && hybridState!=STATE_SWINGUP && hybridState!=STATE_ESTOP){ncap++; if(tcap<0){tcap=t-1;cap[0]=remainder(th1,2*M_PI);cap[1]=w1;cap[2]=th0;cap[3]=w0;}
   if(hybridState==STATE_IDLE||getenv("STOPCAP"))finish();}
 if(hybridState==STATE_STABILIZE) {tstab+=.005;} else tstab=0;
 if(sw&&hybridState==STATE_ESTOP)finish();
 ps=hybridState;
 if(t>tend)finish();
 int dir=g_pin[19]-g_pin[21];
 for(int p=0;p<25;p++)for(int k=0;k<40;k++) step(5e-6,dir&&k*256<(int)g_duty*40,dir);
 g_us+=5000; if(fabs(th0)>maxarm)maxarm=fabs(th0);
 armCount=(int)floor(th0/(2*M_PI)*ARM_CPR+.5); penCount=(int)floor((th1-M_PI)/(2*M_PI)*PEN_CPR+.5); 
 if(flog&&(tickn++%2==0))fprintf(flog,"%.3f,%d,%.2f,%.2f,%.2f,%.2f,%.2f\n",t-1,hybridState,th0*57.3,w0,remainder(th1,2*M_PI)*57.3,w1,lastCmdVolts);
}
static int sim_cmd(uint8_t*c){static int k; if(g_us>=1000000&&k==0){k=1;*c=cmdc;return 1;} return 0;}
#undef main
int main(int n,char**a){int s=atoi(a[1]);cmdc=a[2][0];verbose=atoi(a[3]);tend=atof(a[4])+1;setup(s);{char*e=getenv("GP");for(int i=0;e&&i<9;i++)GP[i]=strtof(e,&e);}if(n>5)flog=fopen(a[5],"w");printing=verbose;
 #ifdef SIMINIT
 SIMINIT
 #endif
 if(getenv("IDW"))pendW0sq=m*9.81*l/J1; app_main();}
