"""Builds README.md and Controller_Specs_Results.xlsx from data/*.csv and figures/*.png. Needs openpyxl and Pillow.
Run make_controller_specs.m first. An optional argument is a folder that contains openpyxl."""
import sys,os,csv,statistics as st,math
sys.path[:0]=sys.argv[1:]; os.chdir(os.path.dirname(os.path.abspath(__file__)))
from openpyxl import Workbook
from openpyxl.styles import Font,PatternFill,Alignment,Border,Side
from openpyxl.drawing.image import Image
from openpyxl.utils import get_column_letter as L
rd=lambda f:list(csv.DictReader(open('data/'+f)))
A,S,H=rd('specs_1_simulation_alone.csv'),rd('specs_2_simulation_with_swingup.csv'),rd('specs_3_hardware_with_swingup.csv')
def num(v): return math.nan if v in('','NaN') else float(v)
C=['LQR','PP','PID']
def ro(v,d):
    q=math.floor(abs(v)*10**d+.5+1e-9)/10**d; return f'{math.copysign(q,v) if q else 0.0:.{d}f}'
def fm(v,d,u): return '> 4.5'+u if math.isnan(v) else ro(v,d)+u
def cell(rows,k,d,u):
    v=sorted((num(r[k]) for r in rows),key=lambda x:99 if math.isnan(x) else x)
    z=[99 if math.isnan(x) else x for x in v]; m=st.median(z); g=lambda x:fm(math.nan if x>50 and k=='settling_2deg_s' else x,d,u)
    m=g(m if not(k=='settling_2deg_s' and 49<m<90) else 99); lo,hi=g(z[0]),g(z[-1])
    return m if len(v)==1 or lo==hi else f'{m} ({lo.replace(u,"") if u!="%" else lo[:-1]} to {hi})'
SP=[('Settling time to ±3° after the controller takes over','settling_3deg_s',2,' s'),('Settling time to ±2° after the controller takes over','settling_2deg_s',2,' s'),('Rise time (10 % of the takeover angle)','rise_s',2,' s'),
('Overshoot','overshoot_deg',1,'°'),('Overshoot in %','overshoot_pct',0,' %'),('Peak time','peak_time_s',2,' s'),('Pendulum steady-state error (mean)','pend_mean_deg',2,'°'),('Arm steady-state error (mean)','arm_mean_deg',1,'°'),
('Pendulum rms while holding','pend_rms_deg',2,'°'),('Arm swing rms while holding','arm_rms_deg',1,'°'),('Largest pendulum angle after settling','pend_max_after_settling_deg',1,'°'),('Largest arm angle during the hold','arm_max_deg',0,'°'),
('Peak voltage in the first 5 s','u_peak_V',1,' V'),('Voltage rms while holding','u_rms_V',1,' V')]
SW=[('Time from Go to the first catch','first_catch_s',1,' s'),('**Go to settled (swing-up + settling)**','go_to_settled_s',1,' s')]
TL=[('Longest hold','hold_s',1,' s')]
by=lambda R,c:[r for r in R if r['controller']==c]
def table(R,spec,extra=True):
    t=[['Spec']+C]
    if extra: t.append(['Number of runs']+[str(len(by(R,c))) for c in C])
    for n,k,d,u in spec: t.append([n]+[cell(by(R,c),k,d,u) for c in C])
    t.append(['Falls after a catch (all runs)']+[str(sum(int(r['falls']) for r in by(R,c))) for c in C]); return t
t1=[['Spec']+[f'{c} {a}°' for c in C for a in(5,10)]]
for n,k,d,u in SP: t1.append([n]+[cell([r for r in by(A,c) if r['start_angle_deg']==a],k,d if k not in('settling_3deg_s','rise_s') else 2,u) for c in C for a in('5','10')])
t1.append(['Falls in 15 s']+['0']*6)
t2=table(S,SW+SP+TL); t3=table(H,SW+SP+TL)
t4=[['Settling specs']+C]
for n,k,d,u in[('Settling to ±3°','settling_3deg_s',2,' s')]:
    t4.append(['**Controller alone**, SIMULATION, 10° start']+[cell([r for r in by(A,c) if r['start_angle_deg']=='10'],k,d,u) for c in C])
    t4.append(['**After the swing-up**, SIMULATION']+[cell(by(S,c),k,d,u) for c in C]); t4.append(['**After the swing-up**, HARDWARE']+[cell(by(H,c),k,d,u) for c in C])
t4.append(['**Go to settled**, SIMULATION']+[cell(by(S,c),'go_to_settled_s',1,' s') for c in C]); t4.append(['**Go to settled**, HARDWARE']+[cell(by(H,c),'go_to_settled_s',1,' s') for c in C])
day=[r for r in H if r['file'].startswith('onefile')]
t5=[['Hardware, 19 Dec 2026 (one run each)']+C]
for n,k,d,u in SW+SP+TL: t5.append([n]+[cell(by(day,c),k,d,u) for c in C])
t5.append(['Falls']+[by(day,c)[0]['falls'] for c in C])
cmpk=[SP[0],SP[3],SP[8],SP[9],SP[13],SW[0]]
t6=[['Median, after the swing-up']+[f'{c} {x}' for c in C for x in('simulation','hardware')]]
def med(R,k,d,u): return ro(st.median(num(r[k]) for r in R),d)+u
for n,k,d,u in cmpk: t6.append([n]+[med(by(X,c),k,d,u) for c in C for X in(S,H)])
def md(t): return '\n'.join('| '+' | '.join(r)+' |'+('\n|'+'---|'*len(r) if i==0 else '') for i,r in enumerate(t))
open('README.md','w',encoding='utf8').write(f'''# Settling time and specs of LQR, PP and PID

Simulation and real hardware, measured with the same code. Same numbers in Excel: `Controller_Specs_Results.xlsx`.

Cells show the **median (smallest to largest)**, or one number if there was one run.

## 1. Settling time summary

{md(t4)}

- All three controllers settle in less than 1 second, in simulation and on the hardware.
- The swing-up takes most of the total time, and its time changes a lot from run to run. It is the same code for all three controllers, so a late catch says nothing about LQR, PP or PID.
- **There is no hardware test of a controller alone.** Every hardware run starts with the swing-up. "After the swing-up, HARDWARE" counts only from the moment the controller takes over, so it is the closest thing to it.
- There are only 2 or 3 hardware runs per controller. That is not enough to rank them.

![Settling, all runs](figures/1_settling_all_runs.png)

The grey band is ±3°. Every line is one run, turned so that it starts on the positive side.

## 2. Controller alone (SIMULATION, no swing-up)

The pendulum is released 5° or 10° from upright and the controller starts at once. One run per column, 15 s.

{md(t1)}

With the 5° start the pendulum enters ±3° almost at once and its overshoot stays inside, so the settling time is very short. **Use the 10° column to compare.**

## 3. With the swing-up (SIMULATION)

Five runs per controller from hanging, with the arm placed at -2°, -1°, 0°, 1° and 2°. 40 s after Go.

{md(t2)}

## 4. With the swing-up (HARDWARE, all runs)

{md(t3)}

- The fall is in the older LQR run `sl_lqi_r1`: it lost the first catch, then caught again and held. Its settling numbers are from the second, long hold.
- The older PP recording (`sl_pp2b_r1`) ended while the pendulum was still up, so its real hold was at least 15.1 s.

## 5. The three hardware runs of 19 Dec 2026

These used the new single-file program `Rig/hardware/furuta_esp32.slx`.

{md(t5)}

![Hardware runs](figures/2_hardware_runs_19_Dec_2026.png)

## 6. Simulation against hardware

{md(t6)}

- They agree on the main result: every run caught the pendulum, and settling takes less than 1 second.
- The simulation holds more calmly. Its controllers add 5.8 V (LQR, PID) or 5.9 V (PP), which cancels the simulated dead band of 5.7 V almost exactly. The ESP32 adds 5.2 V, and the real dead band changes with friction, so the real arm rocks about 6 times more.
- These simulation runs are from 20 Dec 2026, after the simulation offset was changed from 5.2 V. The hardware runs and the ESP32 program are unchanged.
- The hardware pendulum sits about 0.3° to 0.7° to one side on average; in the simulation this is almost zero.

## 7. What the words mean

- **Settling time to ±3°:** time from takeover until the pendulum stays inside ±3° for at least 1 second. This is the main number. Later small bumps can still touch or pass 3° (see "largest pendulum angle after settling": up to {ro(max(num(r["pend_max_after_settling_deg"]) for r in H),1)}° on the hardware); the pendulum did not fall there.
- **Settling time to ±2°:** time until it stays inside ±2° for the rest of the first 5 seconds. "> 4.5 s" means the normal rocking touched 2° again near the end.
- **Go to settled:** time from pressing Go until the ±3° settling is reached.
- **Rise time:** first time the pendulum reaches 10 % of its takeover angle.
- **Overshoot:** how far it passes to the other side of upright. In % it looks large when the takeover angle is small, so the degrees are easier to compare.
- **rms, mean, voltage rms:** from 2 s after takeover to the end of the hold.

## 8. Files

| File | What it is |
|---|---|
| `Controller_Specs_Results.xlsx` | All tables, and every run on its own row |
| `data/specs_1_simulation_alone.csv`, `specs_2_...`, `specs_3_...` | Every run, all specs |
| `data/runs_simulation_*.mat` | Recorded simulation signals |
| `figures/` | The two figures |
| `make_controller_specs.m` | Makes the CSV files and figures again from the recordings (under a minute) |
| `make_specs_workbook.py` | Makes this page and the Excel file from the CSV files and figures |

Hardware recordings are in `../Rig/results/hw_session/`: LQR `sl_lqi_r1`, `sl_lqi_r2`, `onefile_lqr_r1`; PP `sl_pp2b_r1`, `onefile_pp_r1`; PID `sl_pid_r2`, `onefile_pid_r1`.
The files named `lqi` are the LQR runs with the arm integral; only the old file name is different.
''')
wb=Workbook(); wb.remove(wb.active); hf=PatternFill('solid',fgColor='1F3864'); thin=Side(style='thin',color='BFBFBF')
def sheet(name,title,notes,t,w=24,raw=False):
    ws=wb.create_sheet(name); ws['A1']=title; ws['A1'].font=Font(bold=True,size=14); r=2
    for n in notes: ws.cell(r,1,n).font=Font(italic=True,color='595959'); r+=1
    r+=1; h=r
    for i,row in enumerate(t):
        for j,v in enumerate(row):
            b='**' in str(v); c=ws.cell(r,j+1,v.replace('**','') if isinstance(v,str) else v); c.border=Border(bottom=thin); c.alignment=Alignment(horizontal='left' if j==0 else 'center',vertical='center',wrap_text=True)
            if i==0: c.font=Font(bold=True,color='FFFFFF'); c.fill=hf
            elif b: c.font=Font(bold=True)
            if raw and i and isinstance(v,float): c.number_format='0.00'
        r+=1
    ws.column_dimensions['A'].width=14 if raw else 52
    for j in range(1,len(t[0])): ws.column_dimensions[L(j+1)].width=w
    ws.freeze_panes=ws.cell(h+1,2); ws.page_setup.orientation='landscape'; ws.page_setup.fitToWidth=1; ws.page_setup.fitToHeight=0; ws.sheet_properties.pageSetUpPr.fitToPage=True; return ws,r
med_=['Cells: median (smallest to largest).']
sheet('Settling summary','Settling time of LQR, PP and PID',med_+['There is no hardware test of a controller alone: every hardware run starts with the swing-up.','Only 2 or 3 hardware runs per controller: not enough to rank them.'],t4)
sheet('Alone - simulation','Controller alone (SIMULATION, no swing-up)',['Pendulum released 5° or 10° from upright. One run per column, 15 s. Compare the 10° columns.'],t1,13)
sheet('Swing-up - simulation','Swing-up and controller (SIMULATION)',med_,t2,28)
sheet('Swing-up - hardware','Swing-up and controller (HARDWARE, all runs)',med_+['The LQR fall is in the older run sl_lqi_r1; it caught again and held.'],t3,28)
sheet('Hardware 19 Dec 2026','Hardware runs of 19 Dec 2026, new single-file program',['One run each.'],t5,18)
sheet('Simulation vs hardware','Simulation against hardware (medians, after the swing-up)',[],t6,16)
def conv(v):
    try: f=float(v); return None if math.isnan(f) else f
    except ValueError: return v or None
raw=[]
for nm,R,k in(('SIMULATION alone',A,'start_angle_deg'),('SIMULATION swing-up',S,'arm_start_deg'),('HARDWARE swing-up',H,'file')):
    if not raw: raw.append(['controller','test','start angle / arm start [deg] / file']+[x for x in list(R[0])[2:]])
    for r in R: raw.append([r['controller'],nm,conv(r[k])]+[conv(r[x]) for x in list(R[0])[2:]])
sheet('All runs','Every run, all specs',['Empty settling_2deg_s = touched 2° again near the end of the 5 s window.'],raw,17,True)
ws=wb.create_sheet('Figures')
for i,f in enumerate(('1_settling_all_runs','2_hardware_runs_19_Dec_2026')): im=Image(f'figures/{f}.png'); s=1000/im.width; im.width*=s; im.height*=s; ws.add_image(im,f'A{1+i*38}')
wb.save('Controller_Specs_Results.xlsx')
for t in(t4,t1,t2,t3,t5,t6): print(md(t)+'\n')
