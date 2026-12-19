"""Signal path drawing (one 5 ms step) for the report."""
import matplotlib; matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch as B
import os
plt.rcParams['font.family'] = 'Calibri'
f, a = plt.subplots(figsize=(11, 4.3)); a.set_xlim(0, 110); a.set_ylim(0, 43); a.axis('off')
def box(x, y, w, h, t, s, c='#EAF3F9'):
    a.add_patch(B((x, y), w, h, boxstyle='round,pad=0.2,rounding_size=1', fc=c, ec='#155E91', lw=1.5))
    a.text(x + w/2, y + h*.68, t, ha='center', va='center', fontsize=13, weight='bold', color='#155E91')
    a.text(x + w/2, y + h*.32, s, ha='center', va='center', fontsize=10.5, color='#162733')
def arr(p, q, t='', dy=1.3):
    a.annotate('', q, p, arrowprops=dict(arrowstyle='-|>', color='#162733', lw=1.5))
    if t: a.text((p[0]+q[0])/2, (p[1]+q[1])/2 + dy, t, ha='center', fontsize=10, color='#365669')
box(1, 26, 18, 13, 'Encoders', 'counts of arm and\npendulum, E-stop pin')
box(25, 26, 18, 13, 'Sense', 'angles, filtered speeds,\nenergy, button edges')
box(49, 26, 24, 13, 'Supervisor (Stateflow)', 'IDLE, SWINGUP,\nSTABILIZE, ESTOP')
box(80, 26, 13, 13, 'Motor Map', '8-bit PWM\nand direction')
box(80, 4, 28, 11, 'Motor and pendulum', 'L298N driver, motor, arm, pendulum', '#FFF4E2')
box(49, 4, 24, 11, 'Log, every 10 ms', 'USB to MATLAB:\ndashboard and digital twin')
arr((19.4, 32.5), (24.6, 32.5)); arr((43.4, 32.5), (48.6, 32.5), 'x'); arr((73.4, 32.5), (79.6, 32.5), 'u [V]')
arr((86.5, 25.6), (86.5, 15.4)); arr((61, 25.6), (61, 15.4))
a.plot([94, 94, 10, 10], [3.6, 1, 1, 24], color='#162733', lw=1.5); arr((10, 22), (10, 25.6)); a.text(30, 2, 'measured rotation of both joints', fontsize=10, color='#365669')
f.savefig(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'figures', 'signal_path.png'), dpi=220, bbox_inches='tight', facecolor='white')
