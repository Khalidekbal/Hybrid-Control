"""Team 6 final report: text, tables and figures -> Word. Run build_final_report.cmd for Word + PDF.
Numbers come from Report/data/*.csv and Controller_Specs_Results.xlsx where a table is computed."""
import csv, os, sys
from report_lib import Report, W
from read_specs_xlsx import read
HERE = os.path.dirname(os.path.abspath(__file__)); D = lambda f: list(csv.DictReader(open(os.path.join(HERE, 'data', f), encoding='utf-8-sig')))
R = Report(HERE); h1, h2, h3, p, note, eq, code, fig, tab, bl, steps = R.h1, R.h2, R.h3, R.p, R.note, R.eq, R.code, R.fig, R.tab, R.bullets, R.steps; link = R.link
X = read(os.path.join(HERE, '..', 'Controller_Specs_Simulation_vs_Hardware', 'Controller_Specs_Results.xlsx'))
def sheet(name, first):                     # table of one Excel sheet: header row starts with `first`
    r = X[name]; i = next(k for k, x in enumerate(r) if x and x[0].startswith(first)); out = []
    for x in r[i:]:
        if not any(x): break
        out.append([c.replace('-0.', '−0.').replace('-1', '−1') if j else c for j, c in enumerate(x + ['']*(len(r[i])-len(x)))])
    return out[0], out[1:]
f = lambda v, n: ('%.*f' % (n, float(v))).replace('-', '−')

# ===================================================================== 1
h1('1. Introduction')
p('One motor turns a horizontal arm. A second link, the pendulum, swings freely at its tip. To balance the pendulum upright we have to move its pivot at the right instant. The same motion that lifts it during one half of a swing can slow it on the next. This makes the Furuta pendulum a useful test of how a controller handles both large rotations and small errors [1, 2]. Before our own design we studied published builds and videos of similar rigs [9–12].')
fig('proto', ['rig_photo_hanging.jpg', 'rig_photo_upright.jpg', 'video_pp.jpg'], 'The prototype: pendulum hanging, upright with the LQR, and upright with pole placement. The pendulum joint has no actuator [20].', 12.6)
h2('1.1 Control objective')
p('We start with the arm centred and the pendulum hanging. One energy-based controller builds up the swing. Once the angle, speed and energy permit a catch, a Stateflow supervisor hands over to the selected stabilizer. The three choices are a discrete LQR with an arm integral, pole placement (PP), and a parallel PID on the arm with a PD on the pendulum. All of them output a motor voltage. In this report a **catch** means entering the state STABILIZE, and a **hold** is the uninterrupted time spent there.')
h2('1.2 What the tests established')
p('All three controllers swung up, caught and balanced the pendulum, in simulation and on the physical rig, with the same Stateflow logic, gains and limits. Only the dead-band offset differs (Section 12.2). With the final program, on 19 December 2026, each controller made its first catch and held the pendulum until we stopped the 60 s run: LQR for 52.1 s, PP for 54.3 s and PID for 30.7 s. The longest hold of all runs is 57.9 s with the LQR. After the controller takes over, the pendulum settles inside ±3° in less than one second in every recorded run ({tab:settle}).')
note('Throughout, θ₀ is the arm angle and θ₁ is the pendulum angle measured from upright, as in the project description. Angles in equations are in radians. Tables and plots use degrees unless stated otherwise. SIMULATION (SIM) and hardware (RIG) results are always labelled.')

# ===================================================================== 2
h1('2. Open-loop response and stability')
p('What happens if the controller applies no correction? We set the motor voltage to zero and release the pendulum a few degrees from each equilibrium. Near the bottom it swings back and forth. Near the top it falls away. We checked both behaviours with two models of the same mechanism [13, 17].')
h2('2.1 Why the two models have different poles')
tab('models', ['Model', 'How it was obtained', 'States'], [
 ['CAD / Simscape', 'Geometry and inertias from the STEP files, two revolute joints and a DC motor. Used to check the physics and the linearization.', 'Arm angle and speed, pendulum angle and speed. Four states.'],
 ['Fitted rig', 'Motor pulses, free swings and encoder logs of the prototype. Used to design the final stabilizers.', 'The same four states.']],
 'Both models take the motor voltage as input. “Fitted” means identified from data. Its response is a simulation, not a measurement.', [2.2, 6, 4])
p('The armature current is not counted as a state. The electrical time constant is 0.7 ms, about 100 times faster than the fall of the pendulum, so the current follows the voltage and the arm speed almost at once (Section 8.1).')
h2('2.2 Release tests without feedback')
fig('release', 'cad_nonlinear_vs_linear.png', 'SIMULATION, CAD model at zero voltage. Left: released 1°, 3° and 5° from upright. Right: released 5° from hanging. Dashed: local linear model.', 13)
p('In the hanging test the linear and nonlinear models differ by at most 1.4 % of the release angle over 3 s. From upright the linear model stays within 0.1 % up to 10° and within 1 % up to 30°. A linear controller is therefore justified for balancing, where the catch starts inside 12°. The swing-up needs a nonlinear law.')
h2('2.3 Open-loop poles at both equilibria')
p('A pole with a positive real part gives a growing motion. A complex pair with a negative real part gives a decaying oscillation. Both models also have a pole at zero, because no spring returns the free arm to a fixed angle.')
tab('olpoles', ['Model', 'Position', 'Open-loop poles (1/s)', 'Result', 'Rank C / O'], [
 ['CAD', 'Upright', '0, −14.09, −8.72, **+13.45**', 'unstable', '4 / 4'], ['CAD', 'Hanging', '0, −9.10, −0.130 ± 13.48j', 'stable swing', '4 / 4'],
 ['Fitted rig', 'Upright', '0, −19.9, −10.47, **+10.27**', 'unstable', '4 / 4'], ['Fitted rig', 'Hanging', '0, −19.9, −0.10 ± 10.37j', 'stable swing', '4 / 4']],
 'C / O: rank of the controllability and observability matrices with both encoder angles measured. Both equal the number of states (Section 8.4).', [1.6, 1.4, 4.2, 1.8, 1.5])
fig('olcad', 'cad_open_loop_poles.png', 'SIMULATION, CAD model: open-loop poles at both equilibria.', 7.6)
fig('olrig', 'rig_open_loop_stability.png', 'SIMULATION, fitted rig model. Left: open-loop poles. Right: releases at zero voltage, 15° from hanging and 2° from upright.', 13.2)
p('Both upright positions are unstable and both hanging positions are stable in the pendulum angle. The built pendulum is longer than the CAD one, so it falls more slowly: its unstable time constant is 1/10.27 = 97 ms against 74 ms. This number sets how fast the controller has to react.')

# ===================================================================== 3
h1('3. Physical system and design requirements')
p('A geared DC motor drives the arm. The pendulum encoder travels with the arm and measures the rotation of the free joint. The ESP32 reads both encoders and sets the direction and duty cycle of an L298N driver. The torque τ acts only on the arm joint [13, 15].')
fig('notation', 'assets_notation.png', 'Notation of the project description [1]: arm angle θ₀, pendulum angle θ₁, lengths L₀ and l₁, inertias J₀ and J₁, motor torque τ.', 7.4)
fig('cad', 'cad_parts.png', 'Base, arm and pendulum from the STEP files used in the Simscape model.', 12.5)
tab('hw', ['Component', 'Project value', 'Use'], [
 ['Motor and driver', '12 V geared DC motor, L298N bridge', 'signed voltage command u, ±12 V'], ['Controller board', 'ESP32-WROOM', 'runs the Simulink program every 5 ms'],
 ['Arm encoder', '1496 counts per turn', 'θ₀ at the gearbox output'], ['Pendulum encoder', '600 pulses per turn', '2400 counts per turn with ×4 decoding'],
 ['Arm and pendulum', '57.3 mm and 135 mm, 40 g rod', 'real lengths, used by the digital twin'], ['E-stop', 'push button on GPIO 23', 'stops the motor command'],
 ['Control and log', '200 Hz and 100 Hz', 'two control steps per log sample']], 'Hardware and timing of the final rig. The wiring is in {tab:pins}.', [2.2, 4, 4.4])
h2('3.1 Design procedure and acceptance targets')
p('We followed the design procedure of the project description ({fig:procedure}) for each controller: identify the hardware, set the targets, build the model, choose the control law, verify it in simulation and then test the loop on the rig. The results were fed back: the first rig tests showed a delay and a dead band that the CAD model did not have, so we returned to the modelling step.')
fig('procedure', 'assets_procedure.png', 'Standard design procedure (Figure 2 of the project description [1]) and where each step is in this report: physical system (3), requirements (3.1), modelling (4–9), control theory (10–18), verification (19–21), test (22–26).', 10.5)
tab('targets', ['Quantity', 'Team target'], [['Catch and hold', 'automatic catch, then 30 s without a fall on repeated runs'], ['Pendulum', 'rms below 1.5° in the hold, settling inside ±3° within 1 s'],
 ['Arm', 'mean below 5° and travel within ±50° while balancing'], ['Effort', 'at most 12 V, without long saturation']], 'Design targets. Section 27.1 checks them against the results.', [2, 8])

# ===================================================================== 4
h1('4. Mechanical and electrical model')
h2('4.1 Coordinates and assumptions')
p('We derived the model by hand first (Appendix D) and then completed it with the terms that the hand version leaves out. The assumptions are:')
bl('The arm and the pendulum are rigid. The arm moves in a horizontal plane.', 'The pendulum is a slender rod with negligible inertia about its own length.', 'Friction is viscous on the arm, and viscous plus dry on the pendulum joint.', 'Gearbox backlash is not modelled directly. Its effect appears as a delay.')
p('L₀ is the arm length to the pendulum pivot, l₁ the distance from the pivot to the centre of mass, m₁ the pendulum mass, J₀ the inertia of the arm with the driven motor parts, and J₁ the inertia of the rod about its centre. The vectors eᵣ and eₜ rotate with the arm and e_v points up. The position of the centre of mass and its squared speed are:')
eq('r=L_0 e_r-l_1 sin⁡θ_1  e_t+l_1 cos⁡θ_1  e_v', 'v^2=(L_0^2+l_1^2 sin^2⁡θ_1 ) θ̇_0^2+l_1^2 θ̇_1^2-2L_0 l_1 cos⁡θ_1  θ̇_0 θ̇_1')
h2('4.2 Euler–Lagrange equations')
p('With I = J₁ + m₁l₁² for the pendulum about its pivot and B = m₁L₀l₁ for the coupling, the kinetic and potential energies are:')
eq('T=1/2 (J_0+m_1 L_0^2+I sin^2⁡θ_1 ) θ̇_0^2+1/2 I θ̇_1^2-B cos⁡θ_1  θ̇_0 θ̇_1', 'U=m_1 g l_1 (cos⁡θ_1-1)', 'L=T-U,     d/dt (∂L/∂q̇_i )-∂L/∂q_i =Q_i,     q=[θ_0,θ_1 ],     Q=[τ-b_0 θ̇_0, -f_1 ]')
p('Working out the derivatives gives the two coupled equations of motion:')
eq('(J_0+m_1 L_0^2+I sin^2⁡θ_1 ) θ̈_0-B cos⁡θ_1  θ̈_1+2I sin⁡θ_1 cos⁡θ_1  θ̇_0 θ̇_1+B sin⁡θ_1  θ̇_1^2=τ-b_0 θ̇_0', 'I θ̈_1-B cos⁡θ_1  θ̈_0-I sin⁡θ_1 cos⁡θ_1  θ̇_0^2-m_1 g l_1 sin⁡θ_1=-f_1')
p('Only the first equation contains the motor torque. The second one shows how the arm controls the pendulum: the acceleration of the pivot enters through B cos θ₁. With the pendulum horizontal this term is zero and the motor has no effect at that instant. At upright it is largest. The friction torque of the pendulum joint is')
eq('f_1/I=b_p θ̇_1+T_p tanh⁡(θ̇_1/0.05)')
p('where the hyperbolic tangent smooths the change of sign of the dry friction. The sign of B depends on which direction of θ₁ is called positive. The hand derivation uses the opposite direction, which changes the sign of the coupling terms but not the poles.')

# ===================================================================== 5
h1('5. From motor voltage to joint torque')
p('The mechanical equations take a torque as input, but the controllers calculate a voltage. The motor connects the two through the armature current i. All parameters refer to the gearbox output, where we measure θ₀ [13].')
eq('L_a  di/dt=u-R_a i-K_e θ̇_0,        τ=K_t i')
h2('5.1 Equivalent motor dynamics')
p('For the fitted rig model we neglect the fast current transient and put the load into one effective inertia J. Substituting i into J θ̈₀ = K_t i − b θ̇₀ gives the acceleration per volt and the speed-dependent loss:')
eq('θ̈_0=B_u D(u)-a θ̇_0,        B_u=K_t/(R_a J),        a=(K_t K_e/R_a +b)/J', 'D(u)=sign⁡(u) max⁡(|u|-V_d,0)')
p('D(u) is the dead band: below about 5.7 V the motor does not turn. For example, an 8 V command leaves 2.3 V, which at rest gives about 180 rad/s². The dead band therefore matters even when the error is small.')
h2('5.2 What the CAD model provides')
p('The URDF file connects the base, arm and pendulum with two revolute joints, and `smimport` turns it into a Simscape Multibody model. The File Solid blocks calculate the mass properties from the STEP files. {fig:base} shows the drive side of the electromechanical model: torque command, PWM, H-bridge, motor and arm joint.')
fig('base', 'mdl_torque_right.png', 'SIMULATION, electromechanical CAD model (`furuta_hybrid_stateflow.slx`), right half: supervisor, torque to PWM, H-bridge and motor (blue and green), and the arm and pendulum joints.', 14.6)
h2('5.3 How the controllers drive the motor')
p('The swing-up, the LQR, the pole placement and the PID all output one signed voltage u. On the ESP32 the block Motor Map converts it to an 8-bit duty cycle and two direction bits. Commands below 0.25 V give zero duty.')
eq('d=round(255 u/12),     duty=|d|,     IN1=(d>0),     IN2=(d<0)')
p('In simulation the driver is now the H-Bridge block of Simscape Electrical ({fig:electric}), in averaged mode with a 12 V supply. The block PWM and direction ({fig:pwm}) creates its two inputs: a PWM voltage from 0 to 5 V for the size and a REV voltage for the direction. It also contains the 8-bit steps of the ESP32 and the fitted dead band.')
fig('electric', 'mdl_sim_plant_electric.png', 'SIMULATION, inside block 5 of the main model, electrical part: voltage command, PWM and REV pins, H-bridge, DC motor, shaft sensor and the 20 ms delay of the arm motion.', W)
fig('pwm', 'mdl_sim_pwm.png', 'SIMULATION, inside PWM and direction: ±12 V limit, zero below 0.25 V, whole PWM steps, dead band 5.7 V, then the PWM size (top) and the direction (bottom).', W)
p('For example, +6 V gives a duty of 128 with IN1 high. The average bridge voltage is 12 × 128/256 = 6 V, which leaves 0.3 V after the dead band. The motor block then calculates the current from this voltage and the shaft speed, so the same voltage gives less torque when the arm is already moving.')
h3('How the motor moves the arm')
p('The measured arm motion already contains the load of the pendulum, so in the fitted model the motor determines the arm motion and that motion drives the arm joint ({fig:mech}). The pendulum joint stays free: Simscape calculates its swing from gravity and from the motion of its pivot. The arm motion passes through a 20 ms delay, which represents backlash and the lag of the drive.')
fig('mech', 'mdl_sim_plant_mechanic.png', 'SIMULATION, inside block 5, mechanical part: base, arm joint (driven), arm, pendulum joint (free) with friction and the optional push, and pendulum.', 14.8)

# ===================================================================== 6
h1('6. Parameter identification')
p('The CAD parameters did not match the rig we built, so we measured the parameters that matter on the rig itself. {tab:params} lists each value with its method.')
tab('params', ['Parameter', 'Value', 'Method'], [
 ['K_t = K_e, R_a', '0.1668 N·m/A, 4.2 Ω', 'Simulink Parameter Estimator on the measured arm speed'],
 ['J, L_a, b (estimator)', '0.001491 kg·m², 2.998 mH, 0.008168 N·m·s/rad', 'same estimation, used in the CAD analysis'],
 ['B_u and a', '78.3 rad/s² per V, 19.9 1/s', 'voltage pulses from rest, least-squares fit of the arm speed'],
 ['V_d (dead band)', '5.7 V', 'same fit. A separate breakaway test gave 5.43 V'],
 ['m₁ and l₁', '40 g, 67.5 mm', 'scale and ruler (rod of 135 mm)'],
 ['ω₀² = m₁g l₁/I', '107.6 1/s²', 'free swings: period 0.61 s'],
 ['K_p = m₁L₀l₁/I', '0.70', 'pendulum acceleration fitted to the arm acceleration'],
 ['b_p and T_p', '0.2 1/s, 1.5 rad/s²', 'decay of free swings, then tuned in simulation'],
 ['Delay d', '20 ms', 'lag fit near upright, checked with the closed loop (Section 21)'],
 ['Encoders', '1496 and 2400 counts per turn', 'turned by hand. One pendulum turn gave 2399 counts on 19 Dec']], 'Identified parameters. `Rig/params/furuta_rig_params.m` keeps each value with its source [13, 14].', [2.4, 3.8, 5.2])
h2('6.1 Steps of the Parameter Estimator run')
fig('pe', 'mdl_param_est_hardware.png', 'Simulink model used to record the motor test (`Parameter-Estimation/Model/Hardware.slx`): motor outputs and encoder inputs of the ESP32.', 15.6)
steps('Apply voltage steps to the motor and log the voltage and the arm speed.', 'Import the records as an experiment in the Parameter Estimator app (`hardware.mat`, `A0dot.mat`).', 'Free K_t, R_a, L_a, inertia and friction, with positive limits.', 'Estimate with nonlinear least squares.', 'Check the result on a step that was not used in the fit.')
h2('6.2 Reconciling the two models')
p('The motor block of the fitted simulation uses J = K_t/(R_a B_u) ≈ 5.07 × 10⁻⁴ kg·m² and b ≈ 3.47 × 10⁻³ N·m·s/rad. These are equivalent values that reproduce the measured arm motion. They differ from the estimator values because the estimator model keeps the CAD arm and pendulum as a separate load. Mixing the two sets would break the motor equation. In the same way K_p g/ω₀² ≈ 63.8 mm is an equivalent arm length, close to the real 57.3 mm.')

# ===================================================================== 7
h1('7. Independent checks of the fitted plant')
p('To check the plant separately from the controllers, we replayed the logged voltage of 16 rig runs into the model, open loop, in 4804 windows of 0.3 s. Each window starts from the measured state.')
fig('cdf', 'plant_validation_cdf.png', 'RIG logs against the model: share of windows below a given largest error, for the full model, without the 20 ms delay, and without the dead band.', 15.6)
tab('plantval', ['Windows', 'Count', 'Full model', 'No delay', 'No dead band'], [['Swing-up', '1076', '3.25° / 5.56°', '3.25° / 4.66°', '49.26° / 31.91°'], ['Near upright', '3728', '1.27° / 1.41°', '1.27° / 1.39°', '54.40° / 76.33°']],
 'Median rms error, arm / pendulum. Near upright means |θ₁| < 40° in the whole window.', [2, 1.2, 2.4, 2.4, 2.6])
fig('win', 'plant_validation_window.png', 'One swing-up window: the logged voltage (bottom) replayed into the model, compared with the logged angles.', 13.5)
p('The dead band is essential. Without it the error grows more than ten times near upright. These short windows cannot separate 0 ms from 20 ms of delay, so we treat the 20 ms as a design value that the closed-loop tests support (Section 21).')
h2('7.1 Equations against Simscape')
p('We also compared the Simscape plant with the same equations written as code, on a subset of the windows. The largest difference was 0.06° for the arm and 0.10° for the pendulum. The two implementations agree much better with each other than either does with the real mechanism, so the remaining error comes from the physics that the model leaves out.')

# ===================================================================== 8
h1('8. Linearization of the Simscape plant')
p('A PWM and H-bridge model cannot be linearized at zero input, because the switching blocks have no derivative there. We used a copy of the plant in which a continuous motor voltage replaces the PWM path ({fig:lin}). The shaft torque drives the arm joint and the pendulum joint stays free [13].')
fig('lin', 'mdl_linearization_plant.png', 'Linearization plant (`furuta_torque_linearization_plant.slx`): motor voltage input at the left, DC motor, CAD bodies and the four outputs θ₀, θ̇₀, θ₁, θ̇₁ at the right.', W)
h2('8.1 States and operating points')
p('Two models with the same blocks were linearized in the Model Linearizer app. They differ only in the start angle of the pendulum joint: 180° for upright (session `Linearupright.mat`) and 0° for hanging (`Lineardownward.mat`). All speeds and the voltage are zero, and the remaining accelerations are below 10⁻⁴ rad/s², so both are equilibria. θ₁ is the deviation from the equilibrium being studied.')
eq('ẋ=A x+B V,     y=C x+D V,     x=[θ_0   θ̇_0   θ_1   θ̇_1 ]^T')
p('The armature inductance is neglected, so the motor equation gives the current and the torque directly. The current and a numerical filter that appear in the raw Simscape result were eliminated by setting their derivatives to zero.')
eq('i=(V-K_e θ̇_0)/R_a ,        τ=K_t/R_a  V-(K_t K_e)/R_a  θ̇_0')
h2('8.2 State-space matrices at both equilibria')
h3('Upright equilibrium')
eq('A_u=[■(0&1&0&0@0&-9.358&6.152&0@0&0&0&1@0&-11.29&183.98&0)],        B_u=[■(0@25.12@0@30.31)]')
h3('Hanging equilibrium')
eq('A_h=[■(0&1&0&0@0&-9.358&6.152&0@0&0&0&1@0&11.29&-183.98&0)],        B_h=[■(0@25.12@0@-30.31)]')
h3('Outputs (both encoders)')
eq('C=[■(1&0&0&0@0&0&1&0)],        D=[■(0@0)]')
p('Compare the fourth rows. The gravity term is +183.98 at the top, so a small tilt grows, and −183.98 at the bottom, so gravity pulls the pendulum back. The arm row does not change.')
h2('8.3 Check against the hand-derived equations')
p('Adding the rotor inertia J_m and the motor torque to the equations of Section 4 gives each entry in closed form, with')
eq('M_0=J_0+m_1 L_0^2+J_m,   M_1=J_1+m_1 l_1^2,   N=m_1 l_1 L_0,   Δ=M_0 M_1-N^2,   b_e=b_m+(K_t K_e)/R_a')
tab('entries', ['Entry (upright)', 'Formula', 'By hand', 'Simscape'], [['θ₁ on θ̈₁ (gravity)', 'm₁ g l₁ M₀/Δ', '183.98', '183.98'], ['θ₁ on θ̈₀', 'm₁ g l₁ N/Δ', '6.153', '6.152'], ['θ̇₀ on θ̈₀ (friction, back-EMF)', '−b_e M₁/Δ', '−9.358', '−9.358'], ['θ̇₀ on θ̈₁', '−b_e N/Δ', '−11.287', '−11.287'], ['V on θ̈₀', 'K_t M₁/(R_a Δ)', '25.124', '25.125'], ['V on θ̈₁', 'K_t N/(R_a Δ)', '30.304', '30.305']],
 'Entries of A and B from the equations and from Simscape. The largest difference is 0.005 %.', [3.4, 2.6, 1.6, 1.6])
h2('8.4 Controllability and observability')
p('Can the motor voltage influence all states? Can the two encoders reveal all states? The rank tests answer both questions at each equilibrium:')
eq('Co=[B   AB   A^2 B   A^3 B],        Ob=[C;CA;CA^2;CA^3 ]')
code("p  = eig(A);               % open-loop poles\nrc = rank(ctrb(A,B));      % 4: controllable\nro = rank(obsv(A,C));      % 4: observable, C = [1 0 0 0; 0 0 1 0]")
tab('ranks', ['Test', 'Upright', 'Hanging'], [['Controllability', '4 of 4', '4 of 4'], ['Observability, both encoders', '4 of 4', '4 of 4'], ['Observability, arm encoder only', '4 of 4', '4 of 4'], ['Observability, pendulum encoder only', '3 of 4', '3 of 4'], ['PBH test at every pole', '4 of 4', '4 of 4']], 'Ranks of the CAD model. The fitted rig model also has full rank (4 of 4) at both equilibria.', [4, 1.6, 1.6])
p('The system is controllable and observable, so pole placement and LQR can be used. The pendulum encoder alone is not enough, because the pendulum moves in the same way wherever the arm points.')
h2('8.5 Root locus and frequency response')
fig('rl', 'cad_rlocus_bode.png', 'SIMULATION, CAD model, upright, from motor voltage to θ₁. Left: root locus for proportional feedback of θ₁, both signs. Right: Bode plot.', 15.6)
p('The transfer function from voltage to θ₁ has a zero at s = 0, and the branch that starts at the unstable pole +13.45 ends there. It never enters the left half-plane. A proportional gain on the pendulum angle alone cannot stabilize the system, so the final controllers feed back both angles and both speeds.')

# ===================================================================== 9
h1('9. The feedback design model')
p('The fitted model treats the arm acceleration as the input of the pendulum. In the pendulum equation of Section 4.2, division by I gives')
eq('θ̈_1=ω_0^2 sin⁡θ_1+sin⁡θ_1 cos⁡θ_1  θ̇_0^2-b_p θ̇_1-T_p tanh⁡(θ̇_1/0.05)+K_p cos⁡θ_1  θ̈_0 (t-d)')
p('Around upright sin θ₁ ≈ θ₁ and cos θ₁ ≈ 1, and the speed-squared term vanishes. We design above the dead band, leave out the dry friction and treat the delay with a predictor. With the state x = [θ₀, θ̇₀, θ₁, θ̇₁]ᵀ the matrices are')
eq('A_r=[■(0&1&0&0@0&-19.9&0&0@0&0&0&1@0&-13.93&107.6&-0.2)],        B_r=[■(0@78.3@0@54.81)]')
h2('9.1 Discrete model and arm integral')
p('The controller runs every T_s = 5 ms, so the model is discretized with a zero-order hold:')
eq('A_d=e^(A_r T_s ),        B_d=∫_0^(T_s)▒〖e^(A_r η) B_r dη〗')
p('A small error in the zero of the pendulum encoder leaves the arm off centre, because the controller then balances around a wrong angle. We removed this offset with the integral of the arm angle:')
eq('ξ[k+1]=ξ[k]+T_s θ_0 [k],        u[k]=-K x[k]-K_i ξ[k]')
code("Ts = 0.005;\nG  = c2d(ss(A,B,eye(4),0),Ts);\nAd = [G.A zeros(4,1); Ts*[1 0 0 0] 1];     % arm integral added\nBd = [G.B; 0];\nrank(ctrb(Ad,Bd))                          % 5: the gains can be designed")
p('The plant still has four states. The integral belongs to the controller: it is a stored sum, not a physical quantity, and it adds one more pole to each closed loop.')

# ===================================================================== 10
h1('10. Energy-based swing-up')
p('The motor cannot apply torque at the free joint. It changes the energy of the pendulum by accelerating its pivot. We use the energy relative to upright, divided by m₁g l₁, to decide whether the next stroke should add or remove energy [3, 6]:')
eq('E=θ̇_1^2/(2ω_0^2 )+cos⁡θ_1-1,        E=-2  hanging,   E=0  upright at rest')
p('The target is E = 0.015, a small surplus that carries the pendulum over the top slowly. Exactly at rest the energy law gives no command, so near the bottom (within 10° and below 1 rad/s) the arm first moves between ±25° to start the swing.')
fig('energy', 'sim_swingup_energy.png', 'SIMULATION from hanging: the energy E rises towards zero as the pendulum reaches upright. Go is pressed at 1 s and the catch is 5.16 s later.', 12.5)
h2('10.1 Estimating the energy at reliable instants')
p('The speed signal is noisy, so the running value of E is noisy as well. At a turning point the speed is zero and E = cos θ₁ − 1 exactly. At a crossing of upright only the kinetic part remains. The controller updates its stored energy at these two instants and keeps it in between. The supervisor uses the instantaneous energy separately for the catch, so the stored value does not delay it.')
fig('swblock', 'mdl_sim_swingup.png', 'SIMULATION, block 3 Swing-up: the energy pump calculates the arm target, a PD loop follows it, and the 75° brake and the ±12 V limit act last.', 15)

# ===================================================================== 11
h1('11. Timing and shaping each stroke')
p('Differentiating E and inserting the pendulum equation, the gravity terms cancel. Without losses the energy changes only through the arm acceleration:')
eq('Ė≈K_p/(ω_0^2 )  θ̇_1 cos⁡θ_1  θ̈_0')
p('To add energy the arm acceleration must have the sign of θ̇₁ cos θ₁. Our arm follows a position target, and in an oscillation the acceleration is opposite to the displacement, which explains the minus sign in the target below.')
h2('11.1 Phase lead and stroke size')
eq('p=clip(0.8 (θ̇_(1p) cos⁡θ_(1p))/max⁡(√(2ω_0^2 (E+2) ),0.8) ,-1,1),        θ_(0,ref)=-45° s p')
p('θ₁p and θ̇₁p are the pendulum motion 45 ms ahead. An earlier lead of 95 ms turned the arm too early: on the rig the phase error fell from 45° to 12° after this change. The square root is the speed at the bottom, so p is close to ±1. The stroke s is')
eq('s=0.35+p_s (0.015-E)  ≤1   while energy is missing,        s=-(E-0.015),  |s|≤0.30   with a surplus')
p('The factor p_s starts at 1. It falls by 15 % when the pendulum goes over the top too fast and rises by 20 % when no catch happens within 1.75 s. The controller adapts itself to the friction of the day in this way.')
h2('11.2 Filtering the arm target')
p('A sudden reversal of the arm changed the measured pendulum speed by about 4 rad/s in 10 ms, and this could flip the next command. A 25 ms low-pass filter on the target prevents it. The PD loop then calculates the voltage:')
eq('θ_f [k+1]=θ_f [k]+(θ_(0,ref)-θ_f [k])/6 ,        u=50 (θ_f-θ_0 )-0.95 θ̇_0')
note('The swing-up limits u to ±12 V and does not use the 5.2 V compensation of the stabilizers. Beyond 75° of arm angle the full reverse voltage brakes the arm.')

# ===================================================================== 12
h1('12. Prediction during stabilization')
p('The pendulum feels the arm acceleration about 20 ms late. In that time the unstable motion grows by exp(10.27 × 0.020) ≈ 1.23. Our first plain LQR on the rig had no correction for this and lost the pendulum within 0.3 s. All final stabilizers therefore use a prediction of the pendulum 20 ms ahead.')
h2('12.1 Predicting 20 ms ahead')
p('With T = 0.020 s, “old” marks the arm values of four steps earlier. The differences Δv and Δx contain only the arm acceleration that the pendulum has not felt yet:')
eq('Δv=θ̇_0-θ̇_(0,old),        Δx=θ_0-θ_(0,old)-T θ̇_(0,old)', 'θ_(1p)=θ_1+T θ̇_1+T^2/2  ω_0^2 sin⁡θ_1+K_p cos⁡θ_1  Δx', 'θ̇_(1p)=θ̇_1+T ω_0^2 sin⁡θ_1+K_p cos⁡θ_1  Δv')
p('For a lean of 5° that grows with 1 rad/s and a steady arm, the prediction is 6.25° and 1.19 rad/s.')
fig('stab', 'mdl_sim_stabilizer.png', 'SIMULATION, block 4 Stabilizer: predictor and arm integral, the three controllers, the selector (1 LQR, 2 PP, 3 PID), dead-band compensation, push back at 70° and ±12 V limit.', W)
fig('pred', 'mdl_sim_predictor.png', 'SIMULATION, inside the 20 ms predictor. The two delay blocks hold the arm angle and speed of four steps earlier.', 11.5)
h2('12.2 Integral and voltage limits')
p('The arm integral is limited to ±1 rad·s. It is frozen when |u| + 5.2 V reaches the 12 V supply or when the arm is beyond 70°, so it cannot wind up. Any command above 0.05 V gets an offset u_d added in its own direction, because smaller voltages would not move the motor:')
eq('u_out=sat_12 (u+u_d  sign⁡(u) ),        |u|>0.05 "V"')
tab('offset', ['Offset u_d', 'LQR', 'PP', 'PID'], [['Simulation', '5.8 V', '5.9 V', '5.8 V'], ['ESP32 (rig)', '5.2 V', '5.2 V', '5.2 V']], 'Dead-band offset of the stabilizers.', [3, 2, 2, 2])
p('The simulated motor has a fixed dead band of 5.7 V. An offset just above it cancels the dead band, so even a small correction moves the simulated arm. On the real motor the dead band changes with friction. There we keep the 5.2 V of our rig runs, and the 5.8 V have not been tested on the rig.')
fig('deadband', 'mdl_sim_deadband.png', 'SIMULATION, inside Dead-band compensation: the table gives the offset of the selected controller, and the sign of u gives its direction.', 12.5)

# ===================================================================== 13
h1('13. Discrete linear quadratic regulation')
p('The LQR minimizes a weighted sum of the errors and the voltage. The weights Q and R are the tuning knobs [4, 5]:')
eq('J=∑_(k=0)^∞▒(x_a^T Q x_a+R u^2 ) ,        x_a=[θ_0   θ̇_0   θ_1   θ̇_1   ξ]^T', 'Q=diag(2.887, 0.8, 0, 0, 0.5),        R=1')
h3('How we chose Q and R')
bl('**Start.** The first gain that held on the rig, K = [−1.5 −1.2 22 2.2], corresponds to weights of about 2.9 on the arm angle and 0.2 on the arm speed with R = 1. We kept the arm weight.', '**Arm speed 0.8.** The arm wandered, so we raised this weight from 0.2 to 0.8.', '**Integral 0.5.** The arm stood 6.3° off centre on average. This weight removes the offset.', '**Pendulum 0.** No own weight is needed. The arm can only stay still if the pendulum is upright, so the solution still gives the pendulum the largest gains.', '**R = 1.** Only the ratio of Q to R matters. This scale keeps the commands inside ±12 V.')
code("[K,S,z] = dlqr(Ad,Bd,Q,1);     % Riccati solution S and gain K (design_lqr.m)\npoles   = log(z)/Ts;           % equivalent continuous poles")
eq('K=(R+B_d^T S B_d )^(-1) B_d^T S A_d', 'K=[■(-1.823&-1.396&33.038&3.154)],        K_i=-0.586')
p('The equivalent poles are −0.43, −1.78, −10.3, −10.5 and −72.4 1/s. All are real, so the design model returns without oscillation.')
h2('13.1 Effect of the arm integral')
fig('lqrv', 'rig_lqr_v1_v2.png', 'RIG: arm angle while balancing with the first LQR (no integral) and with the final LQR (arm integral).', 14)
p('In the earlier rig run without the integral the arm stood at +6.3° on average. In the three runs with the final gains the mean is between 0.1° and 0.7°.')

# ===================================================================== 14
h1('14. Pole placement')
p('Here we choose the closed-loop poles directly. For the pendulum we want a fast and well damped pair. The natural frequency of 28 rad/s is about 2.7 times the unstable pole, and a damping ratio of 0.9 avoids ringing at the catch [5]:')
eq('s=-ζω_n±jω_n √(1-ζ^2 )=-25.2±12.21j,        t_s≈4/(ζω_n )=0.16 "s"')
p('The other two poles bring the arm back slowly (−7.99 and −2.10 1/s), and the integral gets −0.5 1/s, a time constant of 2 s, so that centring does not disturb the catch.')
code("s = [-25.2+12.21i, -25.2-12.21i, -7.991, -2.102, -0.5];\nK = place(Ad,Bd,exp(s*Ts));      % design_pp.m")
eq('K=[■(-1.887&-1.278&27.524&2.527)],        K_i=-0.706')
h2('14.1 A faster choice that failed on the rig')
fig('ppfail', 'rig_pp_damped_failure.png', 'RIG: rejected pole placement with the arm pole at −12 1/s. After the catch the command jumps between ±12 V and the pendulum is lost.', 12.5)
p('Moving the pole −7.99 to −12 raised the pendulum gains to 32.3 and 3.14. This design had the smallest arm error in simulation, but on the rig it lost both catches within about half a second. The larger derivative gain amplified the speed noise until the motor saturated. We kept the milder poles.')

# ===================================================================== 15
h1('15. Parallel PID and controller comparison')
p('The PID adds two feedback loops into one motor voltage. A PID on the arm returns it to the centre. A PD on the pendulum reacts to its lean and speed, both taken from the predictor:')
eq('u=-(K_(P,a) θ_0+K_(D,a) θ̇_0+K_(I,a) ξ+K_(P,p) θ_(1p)+K_(D,p) θ̇_(1p) )')
fig('pid', 'mdl_sim_pid.png', 'SIMULATION, the PID block: five gains and one sum.', 11)
h2('15.1 Gain selection')
p('We started from a linear analysis: the working LQR gains on the fitted model gave the first values. A Ziegler–Nichols test needs a sustained oscillation at the stability limit, which is not practical on an open-loop unstable rig with a 50° arm limit. We then tuned one gain at a time on the rig and judged each step on several runs [14]:')
bl('The first set showed a growing oscillation of 1.2 to 1.5 Hz. We lowered the arm P gain from 1.5 to 1.2, because the integral already centres the arm.', 'We raised the pendulum P gain from 22 in steps to 28, with D = 2.2.', 'An arm integral of 0.6 removed the offset without a slow oscillation.')
tab('gains', ['Controller', 'Arm P', 'Arm D', 'Pend. P', 'Pend. D', 'Arm I'], [['LQR', '−1.823', '−1.396', '33.038', '3.154', '−0.586'], ['PP', '−1.887', '−1.278', '27.524', '2.527', '−0.706'], ['PID', '−1.200', '−1.200', '28.000', '2.200', '−0.600']],
 'Final gains, in V per rad, rad/s and rad·s. The same values are in the simulation and in the ESP32 program.', [1.6, 1.4, 1.4, 1.4, 1.4, 1.4])
p('With the arm integral all three controllers have the same form: five gains on the same five signals. They differ in how the gains were found. The LQR comes from weights, the pole placement from chosen poles and the PID from tuning on the rig.')
h2('15.2 First designs on the CAD model')
p('Before the rig existed we designed the controllers on the CAD model, in simulation. These designs taught us the structure, but their gains do not run on the rig, because the CAD model had no dead band, no delay and a shorter pendulum.')
tab('early', ['Design', 'Rule', 'Gain on θ₀, θ̇₀, θ₁, θ̇₁'], [
 ['PP, voltage input', 'poles −8, −10, −14 ± 10j', '−0.166, −0.053, 1.352, 0.091 V'], ['LQR, voltage input', 'Bryson: 25°, 8 rad/s, 5°, 15 rad/s, 12 V', '−27.50, −8.29, 177.41, 8.46 V'],
 ['Cascaded PI/PD', 'outer PD on θ₁ gives the arm target, inner PI on θ₀', 'outer 10.08 and 0.122, inner 0.085 and 0.377'],
 ['PP, torque input', 'poles −5 ± 4j, −30, −80', '−0.0507, −0.0357, 0.332, 0.0212 N·m'], ['LQR, torque input', 'Bryson, with the torque limit as R', '−0.890, −0.292, 5.820, 0.282 N·m']],
 'SIMULATION: earlier designs on the CAD model.', [2.4, 4.4, 4.6], 10)
fig('torque', 'mdl_torque_left.png', 'SIMULATION, hybrid model with torque input (`furuta_hybrid_stateflow.slx`), left half: state conditioning, pole placement, LQR, energy swing-up and the supervisor.', 15)
p('The torque-input PP and LQR brought the pendulum back from 3° and 15° in simulation, with arm peaks of 4.0° and 22.4° for PP and 3.1° and 20.3° for LQR.')

# ===================================================================== 16
h1('16. Closed-loop stability at 200 Hz')
p('The design poles assume perfect measurements. The programmed loop is different: it samples every 5 ms, filters the speeds, has the 20 ms delay and uses the predictor. We therefore checked three cases on the fitted linear model. The dead band is taken as cancelled, and saturation is not included [17].')
tab('clpoles', ['Controller', 'Closed-loop poles (1/s), continuous model without delay', 'Pendulum poles'], [['LQR', '−60.8, −10.6, −10.0, −1.78, −0.43', 'real'], ['PP', '−24.0 ± 11.5j, −7.94, −2.12, −0.50', 'ζ = 0.90'], ['PID', '−19.7 ± 25.1j, −5.87, −0.76 ± 0.52j', 'ζ = 0.62']], 'Closed-loop poles of the final gains: four plant states and the arm integral. All are stable.', [1.6, 6, 2])
M = {(r['controller'], r['model']): r for r in D('closed_loop_margins.csv')}; rows = []
for c, n in (('LQR', 'LQR'), ('Pole placement', 'PP'), ('PID', 'PID')):
    a, b = M[c, 'B 200 Hz, predictor 0'], M[c, 'B 200 Hz, predictor 1']
    rows.append([n, 'stable' if a['stable'] == '1' else 'unstable', 'stable' if b['stable'] == '1' else 'unstable', f(b['PM_deg'], 1)+'°', '−%s / +%s dB' % (f(-float(b['GM_down_dB']), 1), f(b['GM_up_dB'], 1)), f(b['crossover_rad_s'], 1)+' rad/s'])
tab('margins', ['Controller', 'Without predictor', 'With predictor', 'Phase margin', 'Gain margin down / up', 'Crossover'], rows, 'Programmed loop at 200 Hz with speed filter and 20 ms delay. The margins belong to the loop with the predictor, opened at the motor voltage.', [1.5, 1.9, 1.7, 1.6, 2.6, 1.9], 10)
p('**The predictor is needed for stability.** Without it the programmed loop is unstable for all three controllers. With it, PP has the largest phase margin. The LQR has the highest crossover frequency and therefore suffers most from extra delay. The gain margin has two sides, because an unstable plant also needs a minimum gain: for the PID the gain may rise by 13.8 dB or drop by 11.4 dB.')
fig('bodepid', 'closed_loop_stability.png', 'SIMULATION, fitted rig model. Left: closed-loop poles of the final gains. Right: Bode plot of the programmed PID loop, phase margin 32.6° at 41.6 rad/s.', 10.8)
h2('16.1 Limits of the linear check')
p('These margins describe small motions around upright. They do not guarantee a catch at high speed, and they cannot show the steady small oscillation that the dead band causes. For this reason the design also went through the nonlinear simulation (Sections 19 to 21) and the rig (Sections 22 to 26).')

# ===================================================================== 17
h1('17. Stateflow and the capture region')
p('{fig:sf} shows the Stateflow chart of the hardware program `furuta_esp32.slx`. This is the chart that runs on the ESP32. It has four states: IDLE (motor off), SWINGUP and STABILIZE inside the parent state ACTIVE, and ESTOP. It runs once every 5 ms [15].')
fig('sf', 'sf_hardware_supervisor.png', 'HARDWARE: the Supervisor chart of `furuta_esp32.slx`. The small numbers give the order in which the transitions are tested. The boxes at the bottom are the MATLAB functions that the chart calls. For this print the boxes were moved apart; states, conditions and actions are unchanged.', W)
tab('trans', ['From', 'To', 'Condition', 'Action'], [
 ['IDLE', 'SWINGUP', 'Go pressed, E-stop released, |θ₀| ≤ 70°, |θ₁| ≥ 12°', 'reset swing-up and integral'], ['IDLE', 'STABILIZE', 'same, but |θ₁| < 12° (held upright by hand)', 'same'],
 ['SWINGUP', 'STABILIZE', 'all five capture tests ({tab:capture})', 'integral = 0'], ['STABILIZE', 'SWINGUP', '|θ₁| > 35° or |θ₀| > 50°', 'swing up again'],
 ['ACTIVE', 'ESTOP', 'E-stop pressed, or |θ₀| > 85°', 'u = 0'], ['ACTIVE', 'IDLE', 'Stop or Zero pressed', 'u = 0'], ['ESTOP', 'IDLE', 'Stop or Zero pressed', 'u = 0']], 'All transitions of the hardware chart.', [1.7, 1.7, 5.4, 2.6], 10)
h2('17.1 Capture tests')
tab('capture', ['Test during swing-up', 'Required value', 'Reason'], [['Pendulum angle', '|θ₁| < 12°', 'the linear model is valid'], ['Approach', '|θ₁ + θ̇₁/ω₀| < 0.25', 'reject a fast pass'], ['Arm angle', '|θ₀| < 25°', 'leave room to correct'], ['Arm speed', '|θ̇₀| < 8 rad/s', 'limit the travel during the catch'], ['Energy', '0.01 < E < 0.045', 'arrive neither too weak nor too fast']], 'All five tests must pass in the same 5 ms step.', [2.4, 3, 4.4])
p('The second test needs an explanation. A freely falling pendulum near upright moves as A exp(ω₀t) + B exp(−ω₀t), and θ₁ + θ̇₁/ω₀ equals 2A at t = 0. The test therefore measures only the growing part. At +10° and −3 rad/s its value is 0.115 and the catch is allowed. At +10° and +3 rad/s the energy is the same, but the value is 0.464 and the catch is refused.')
p('When we widened the energy window to 0.07 on the rig, a catch at E = 0.069 needed 7.73 s to settle. We went back to 0.045.')
h2('17.2 What each state does')
bl('**IDLE** sets u = 0 and waits for Go.', '**SWINGUP** calls `swingup_volts` in every step: energy pump, arm PD loop and 75° brake (Sections 10 and 11).', '**STABILIZE** calls `stabilize_volts`: predictor, selected controller (mode 1 LQR, 2 PP, 3 PID), dead-band compensation and limits (Sections 12 to 15). If the operator changes the controller while balancing, the integral restarts at zero.', '**ESTOP** holds u = 0 until the operator presses Stop or Zero.')
p('Because Stop, the E-stop and the 85° limit belong to the parent state ACTIVE, they work in the same way during swing-up and balancing. Stateflow tests the transitions of the parent state before those inside it, so a safety condition always wins.')

# ===================================================================== 18
h1('18. Recovery and safety logic')
p('When the pendulum leaves ±35° or the arm leaves ±50° during balance, the chart returns to SWINGUP and tries again without help. The catch needs 12° and the loss 35°. This gap prevents the chart from switching back and forth.')
tab('safety', ['Trigger', 'Response'], [['Stop or Zero', 'ACTIVE goes to IDLE and the motor command becomes zero. A new Go is needed.'], ['Arm beyond ±50° while balancing', 'Back to SWINGUP, which returns the arm.'], ['Arm beyond ±70°', 'A stabilizer command that points outwards is replaced by 4.5 V inwards. The integral is frozen. Go is refused.'], ['Arm beyond ±75°', 'During swing-up the full reverse voltage brakes the arm.'], ['Arm beyond ±85°', 'ESTOP, motor command zero.'], ['E-stop button', 'After four equal samples (20 ms) the chart enters ESTOP. Go is refused while the button is pressed.']],
 'Safety limits, identical in the simulation and on the ESP32.', [3, 8])
p('The limits are tested on the board, so they still work if the USB link fails. We checked the E-stop with the motor off before the final runs: the pin changed from 0 to 1 and back. In the seven final runs on the Simulink program neither the E-stop nor the 85° limit was triggered.')
h3('Safety of the operator')
bl('One person keeps a hand on the motor switch during every run. The software stop does not disconnect the 12 V supply.', 'The arm is centred by hand and everyone stays clear of its circle before Go.', 'Every new build is first checked with the motor off: encoder signs, scale and E-stop.')

# ===================================================================== 19
h1('19. Nominal simulation')
p('All simulations use one self-contained model, `furuta_simple_sim_hbridge.slx` ({fig:simtop}). Its numbered blocks follow the signal path of the rig: (1) encoder counts to angles and speeds, (2) supervisor, (3) swing-up, (4) stabilizer, (5) motor and pendulum, (6) angles back to whole encoder counts. The controllers therefore see the same rounded signals as the ESP32. The simulation chart uses the same states, conditions and limits as the hardware chart. The final simulation uses the offsets of {tab:offset}, and its pendulum speed filter starts from the real start angle.')
fig('simtop', 'mdl_sim_top.png', 'SIMULATION: the complete model. The constant selects the controller (1 LQR, 2 PP, 3 PID).', W)
p('We started from hanging with the arm centred and pressed Go at 1 s. The swing-up law is the same for all three, so they all catch at the same moment, 5.16 s after Go.')
fig('nom', 'sim_three_controllers.png', 'SIMULATION, 31 s: pendulum, arm, voltage and state for the three controllers. The state lines are shifted slightly so that all three can be seen. The voltage looks like a solid band because it changes sign many times per second.', 15.4, 15.5)
S = {r['run']: r for r in D('metrics_sim_vs_rig.csv')}
tab('nomtab', ['Controller', 'Hold', 'Pendulum rms', 'Arm mean', 'Arm rms', 'Falls'], [[c, f(S['SIM '+c]['hold_s'], 1)+' s', f(S['SIM '+c]['pend_rms_deg'], 2)+'°', f(S['SIM '+c]['arm_mean_deg'], 2)+'°', f(S['SIM '+c]['arm_rms_deg'], 1)+'°', S['SIM '+c]['falls']] for c in ('LQR', 'PP', 'PID')], 'SIMULATION, nominal run. Hold statistics leave out the first second. The hold ends with the simulation.')
p('After the catch the arm swings back within a few seconds and then stays close to the centre. All three controllers are far below the 1.5° target in simulation. On the rig all three are below 1.1° (Section 26). The real arm keeps rocking slowly, which this simulation does not show. Section 25.2 explains the difference.')

# ===================================================================== 20
h1('20. Standardized push tests')
p('To compare the controllers under exactly the same disturbance, we gave the simulated pendulum two pushes of 50 ms: 1 rad/s at 18 s and 2 rad/s at 24 s. Each row of {tab:push} covers the five seconds after one push.')
fig('push', 'sim_push.png', 'SIMULATION: pushes of 1 rad/s at 18 s and 2 rad/s at 24 s during the hold.', 15.4)
P = D('sim_push_metrics.csv'); P.sort(key=lambda r: float(r['kick_rad_s']))
tab('push', ['Controller', 'Push', 'Peak θ₁', 'Peak θ₀', 'Back inside ±2°', 'Peak u', 'Fell'], [[r['controller'], r['kick_rad_s']+' rad/s', f(r['max_theta1_deg'], 1)+'°', f(r['max_theta0_deg'], 1)+'°', f(r['recovery_s'], 2)+' s', f(r['u_peak_V'], 1)+' V', 'no' if r['fell'] == '0' else 'yes'] for r in P], 'SIMULATION, push tests. Peaks are absolute values.')
p('No controller fell, and all three are back inside ±2° in less than 0.8 s. The LQR has the smallest pendulum peak after both pushes (3.4° and 6.7°). The PID is back first after both (0.31 s and 0.35 s). The arm uses up to 40° of the available 50° after the large push, so pushes of 2 rad/s are close to the limit of this design.')

# ===================================================================== 21
h1('21. Robustness and error accumulation')
p('We integrated the pendulum error e = θ₁ over the five seconds after each push. IAE adds up all errors, ISE weights large errors more, and ITAE weights late errors more:')
eq('IAE=∫▒〖|e| dt〗,        ISE=∫▒〖e^2 dt〗,        ITAE=∫▒〖t|e| dt〗')
tab('err', ['Controller', 'Push', 'IAE', 'ISE', 'ITAE', 'rms voltage', 'Saturated'], [[r['controller'], r['kick_rad_s']+' rad/s', f(r['IAE_5s_rad_s'], 3), f(r['ISE'], 4), f(r['ITAE'], 3), f(r['u_rms_V'], 2)+' V', f(r['sat_pct'], 0)+' %'] for r in P], 'SIMULATION: IAE in rad·s, ISE in rad²·s, ITAE in rad·s². Saturated: share of samples at 11.9 V or more.')
p('After the small push PP has the smallest IAE and ITAE. After the large push the PID has the smallest IAE and ISE, and PP the smallest ITAE by a small margin. All three use almost the same effort, because most of the voltage goes into crossing the dead band.')
h2('21.1 Changed parameters')
p('We repeated the nominal run with one parameter changed at a time and the controllers unchanged.')
Q = {(r['controller'], r['variation']): r for r in D('sim_robustness.csv')}
tab('robust', ['Change in the plant', 'LQR', 'PP', 'PID'], [[n]+[f(Q[c, v]['pendRms_deg'], 2)+'°' for c in ('LQR', 'PP', 'PID')] for n, v in (('Nominal', 'nominal'), ('Motor gain B_u −20 %', 'Bu -20%'), ('Motor gain B_u +20 %', 'Bu +20%'), ('Dead band 5.2 V', 'dead band 5.2 V'), ('ω₀² −10 %', 'w0^2 -10%'), ('ω₀² +10 %', 'w0^2 +10%'), ('Delay 10 ms', 'delay 10 ms'))]
  + [['Dead band 6.2 V', 'no catch in 30 s', 'no catch in 30 s', 'no catch in 30 s'], ['Delay 30 ms, five starts', 'fell in 5 of 5', 'fell in 5 of 5', 'fell in 5 of 5']], 'SIMULATION: pendulum rms in the hold. No falls in the first seven rows.', [3.2, 2, 2, 2])
bl('No run fell with errors of 20 % in the motor gain or 10 % in the pendulum model.', 'A larger dead band affects the swing-up, not the balance: in runs of 61 s with 6.2 V all three caught after 36.7 s and then held.', 'Delay is the sensitive parameter. At 30 ms instead of 20 ms the pendulum is lost in all 15 runs (12 of 15 with the earlier 5.2 V offset). This fits the phase margins of about 30° in Section 16.')

# ===================================================================== 22
h1('22. Hardware-in-the-loop testing (HIL)')
p('For the hardware tests the controller and the Stateflow supervisor run on the ESP32. Simulink generates the code from `furuta_esp32.slx` and loads it onto the board, and the loop closes through the real motor, arm, pendulum and encoders. MATLAB only sends the commands and receives the data [15].')
fig('path', 'signal_path.png', 'One 5 ms step of the hardware program.', 14.5)
fig('hwtop', 'mdl_hw_top.png', 'HARDWARE: top level of `furuta_esp32.slx`. The model is one self-contained file: controller, gains, encoder driver and pins. hwRun, hwMode and hwZero are the Go/Stop, controller and Zero commands.', 15.6)
h2('22.1 Inside the controller block')
fig('hwctrl', 'mdl_hw_controller.png', 'HARDWARE: inside Furuta Controller. Sense converts counts to angles and speeds, the Supervisor chart decides the state and the voltage, and Log collects the data.', W)
tab('tasks', ['Where', 'Task during a run'], [['ESP32, every 5 ms', 'read both encoders, filter the speeds, run the chart, set PWM and direction'], ['Motor and pendulum', 'the bridge applies the voltage and the encoders return both angles'], ['MATLAB, over USB', 'Zero, controller choice, Go and Stop. Shows the live data'], ['Log, every 10 ms', 'angles, speeds, target, voltage, energy, state, controller, raw counts, duty and E-stop']], 'The control loop closes on the board. The computer is not part of it.', [2.6, 8])
h2('22.2 From encoder counts to the state')
p('Each encoder has two square signals A and B, shifted by a quarter period. Their order gives the direction. On every edge of A or B an interrupt compares the new pair with the previous one and adds −1, 0 or +1 from {tab:qtab}. A jump of both signals at once cannot come from a real step and counts zero. Counting every edge gives 4 × 600 = 2400 counts per turn of the pendulum.')
tab('qtab', ['Previous AB', 'New 00', 'New 01', 'New 10', 'New 11'], [['00', '0', '−1', '+1', '0'], ['01', '+1', '0', '0', '−1'], ['10', '−1', '0', '0', '+1'], ['11', '0', '+1', '−1', '0']], 'Decoder table (QTAB in the encoder code).', [2, 1.4, 1.4, 1.4, 1.4])
eq('θ_0=2π/1496  N_0,        θ_1=-2π/2400  N_1-π,        θ̇[k]=0.18 (θ[k]-θ[k-1])/T_s +0.82 θ̇[k-1]')
p('N₀ and N₁ are counted from the Zero command, with the pendulum hanging. This is why π is subtracted and why θ₁ = 0 is upright. The speed is the difference of two samples, smoothed by a low-pass filter.')
tab('pins', ['Signal', 'GPIO', 'Use'], [['Arm encoder A / B', '25 / 26', 'interrupt inputs'], ['Pendulum encoder A / B', '32 / 33', 'interrupt inputs with pull-ups'], ['L298N ENA', '5', 'PWM, 5 kHz, 8 bit'], ['L298N IN1 / IN2', '19 / 21', 'direction'], ['E-stop', '23', 'high = stop, 20 ms filter']], 'Wiring of the ESP32.', [3, 1.8, 4.4])
h2('22.3 Bring-up and tuning history')
p('We tuned the swing-up and the first stabilizers with our own C firmware (ESP-IDF) and then moved the same control law into Simulink and Stateflow. Every change and run is logged with its date in `TUNING_LOG.md` and `MATLAB_LOG.md`.')
tab('history', ['Stage', 'Change', 'Effect on the rig'], [['15 Dec', 'energy swing-up, phase lead 95 to 45 ms, filtered target', 'reached the top'], ['Balance', 'plain LQR', 'fell within 0.3 s'], ['Diagnosis', '20 ms delay found in the logs, predictor and dead-band compensation added', 'first long holds'], ['16 Dec', 'capture window in angle, speed and energy. PP and PID added', 'all three hold'], ['17 Dec', 'Simulink program on the ESP32, own encoder decoder, arm integral for LQR and PP', 'arm mean near 0°'], ['19 Dec', 'the whole program in one file, gains unchanged', 'all three caught at the first attempt']], 'Main steps on the hardware.', [1.5, 6, 3.4], 10)
p('The first closed-loop run of the Simulink program did not catch, because the pendulum count stayed frozen. The standard encoder block did not switch on the pull-up resistors that this encoder needs. Our own decoder with the table above solved it.')

# ===================================================================== 23
h1('23. Dashboard and digital twin')
p('The dashboard `furuta_dashboard.m` is one MATLAB window. It has the buttons Connect, Zero, Go and Stop, the controller choice, the state as a coloured banner, three live plots and the digital twin. The twin is a 3-D arm and pendulum with the real lengths, 57.3 mm and 135 mm, moved by the two angles that the ESP32 measures. It therefore shows what the controller sees [15].')
fig('dash', 'dashboard_replay.png', 'Dashboard with the digital twin, replaying a recorded LQR run (RIG data). Left: the twin. Right: θ₁, θ₀ and u. Bottom: the buttons.', W)
h2('23.1 Reading the plots')
p('The pendulum looks still while the arm moves slowly and the voltage changes sign quickly. This is normal: every small correction has to cross the dead band, so the voltage jumps between about +5.7 V and −5.7 V.')
h2('23.2 Synchronization')
p('The board sends a sample every 10 ms and the twin is drawn from the same samples as the plots, so both show the same instant. We used the dashboard live with the earlier Simulink build on 17 December. It reads the same signals from the final single-file program, but we have not yet repeated the live test with that file. Two problems were fixed on the way: Go now works after an E-stop, and commands are sent one at a time so that fast clicking no longer breaks the link.')

# ===================================================================== 24
h1('24. Physical trials and repeatability')
fig('frames', ['video_lqr.jpg', 'video_pp.jpg', 'video_pid.jpg'], 'RIG: frames from the raw recordings with LQR (22 s), PP (42 s) and PID (50 s). The measured results come from the data logs [20].', 11.5)
p('{tab:runs} lists every run of the Simulink program with the final gains. The three runs of 19 December used the single-file program of Section 22.')
tab('runs', ['Run', 'First catch', 'Longest hold', 'Pend. rms', 'Arm rms', 'End of the run'], [
 ['LQR, sl_lqi_r1', '30.62 s', '25.36 s', '0.62°', '4.9°', 'first catch lost after 0.4 s, caught again at 34.96 s, then stopped by us'], ['LQR, sl_lqi_r2', '1.84 s', '57.90 s', '0.88°', '4.1°', 'stopped by us'], ['**LQR, 19 Dec**', '8.32 s', '52.11 s', '0.76°', '6.4°', 'stopped by us'],
 ['PP, sl_pp2b_r1', '17.71 s', '≥ 15.11 s', '0.88°', '3.5°', 'recording ended while upright'], ['**PP, 19 Dec**', '6.03 s', '54.29 s', '1.02°', '5.8°', 'stopped by us'],
 ['PID, sl_pid_r2', '10.95 s', '49.69 s', '0.84°', '5.0°', 'stopped by us'], ['**PID, 19 Dec**', '29.89 s', '30.73 s', '0.65°', '4.9°', 'stopped by us']], 'RIG: all runs with the final gains. Times of the first catch are counted from Go.', [2.6, 1.6, 1.7, 1.5, 1.3, 4.2], 10)
fig('rig3', '2_hardware_runs_19_Dec_2026.png', 'RIG, 19 December: the three complete runs with the final program. Columns: LQR, PP, PID. Rows: pendulum, arm and voltage.', W)
p('Six of the seven first catches held. The catch time varies from 1.8 s to 30.6 s. The swing-up code is the same for all three controllers, so a late catch says nothing about LQR, PP or PID. It depends on friction and on how the first strokes happen to fall.')
h2('24.1 Pushes on the physical rig')
p('With the earlier C firmware we pushed the pendulum by hand on an audio cue. Only one push could be found clearly in the data. With the PID the pendulum reached 5.7°, balance was lost 3.3 s later, and the swing-up caught it again after 10.2 s. This shows the automatic recovery, but it cannot rank the three controllers. The equal pushes of Section 20 exist in simulation only.')

# ===================================================================== 25
h1('25. Simulation versus the physical rig')
p('We compared each controller with its run of 19 December. Both records are aligned at the moment of the catch, so the different swing-up times do not matter. The plant is symmetric, so a rig catch from the other side is mirrored.')
fig('svr', 'sim_vs_rig_capture.png', 'SIMULATION (colour) and RIG (black) from the moment of the catch: θ₁, θ₀ and u for LQR, PP and PID.', 15.2)
h2('25.1 What agrees')
bl('The catch: in both cases θ₁ falls from about 10° into ±3° in less than a second, with one overshoot of similar size.', 'The voltage: 5.0 to 5.3 V rms in simulation and 5.5 V on the rig.', 'The fast switching of the voltage between about +6 V and −6 V while balancing.')
h2('25.2 What differs and why')
tab('diff', ['Difference', 'Simulation', 'Rig', 'Probable cause'], [['Arm swing while balancing', '0.7 to 0.8° rms', '4.6 to 4.9° rms', 'the simulated dead band is fixed and fully cancelled, the real one changes and has play'], ['Pendulum rms', '0.14 to 0.16°', '0.74 to 0.95°', 'same cause'], ['Pendulum mean', '0.0°', '0.4 to 0.5°', 'small error of the encoder zero taken by hand'], ['Time to the first catch', '3.5 to 7.6 s', '1.8 to 30.6 s', 'friction, loose play and start position change from run to run']], 'Medians of all final runs (Section 26).', [2.8, 2.4, 2.4, 4.4], 10)
p('The main cause is the dead-band compensation, the voltage that is added so that a small correction can move the motor. The simulated motor has a fixed dead band of 5.7 V. The simulation adds 5.8 V (LQR and PID) or 5.9 V (PP), so every small correction moves the arm and it stays almost still. The rig program adds 5.2 V, and the real dead band changes with friction and gear play, so the real arm keeps rocking slowly.')
p('An earlier simulation with 5.2 V for both values supports this. Its arm swing was 4.2°, 5.2° and 4.3° for LQR, PP and PID, and its pendulum rms 0.74°, 1.09° and 0.78°, which is close to the rig. The final simulation therefore represents the catch, the settling and the voltage well, but it shows the hold calmer than it is on the rig. The offset of 5.8 V has not been tested on the rig.')
fig('spec', 'sim_vs_rig_spectrum.png', 'Arm motion by frequency during the hold, SIMULATION (colour) and RIG (black). The rig has a clear peak between 0.5 and 1 Hz from the rocking of the arm. The simulation has no such peak.', 14.5)

# ===================================================================== 26
h1('26. Settling time, rise time and effort')
p('The numbers in this section come from the workbook `Controller_Specs_Results.xlsx`, which measures simulation and rig runs with the same code [19]. The clock starts when the controller takes over.')
bl('**Settling time (±3°):** the first time after which θ₁ stays inside ±3° for one second.', '**Settling time (±2°):** the last time θ₁ leaves ±2° in the first five seconds. “> 4.5 s” means that it was still touching the limit at the end.', '**Rise time:** until θ₁ first falls to 10 % of its value at takeover.', '**Overshoot:** the largest angle on the other side of upright.')
h2('26.1 Settling time comparison')
hd, rw = sheet('Settling summary', 'Settling specs')
tab('settle', hd, rw, 'Settling time to ±3° of the three controllers. Each cell is the median, with the smallest and largest value in brackets. Simulation after the swing-up: 5 runs each. Hardware: 3 LQR, 2 PP and 2 PID runs.', [4.2, 3, 3, 3])
p('**All three controllers settle in less than one second, in simulation and on the hardware.** Alone in simulation the PID is the fastest (0.31 s), then PP (0.34 s) and the LQR (0.38 s). After the swing-up the order is the same: 0.19, 0.24 and 0.44 s. On the hardware the three medians are close together (0.35 to 0.44 s) and their ranges overlap, so two or three runs do not allow a ranking.')
p('From Go to a settled pendulum, most of the time is swing-up. This total mainly describes the swing-up of the day, not the controller.')
fig('settleall', '1_settling_all_runs.png', 'θ₁ after the controller takes over, every run. Top: SIMULATION, controller alone from 10°. Middle: SIMULATION after the swing-up. Bottom: HARDWARE after the swing-up. The grey band is ±3°. Each run is turned so that it starts on the positive side.', 15.6)
note('Every hardware run starts with the swing-up, so there is no hardware test of a controller alone. The hardware rows count from the moment the controller takes over, which is the closest comparison.')
h2('26.2 Controller alone (simulation)')
hd, rw = sheet('Alone - simulation', 'Spec')
sh = lambda t: t.replace(' after the controller takes over', '').replace(' of the takeover angle', '').replace('Pendulum steady-state error (mean)', 'Pendulum steady-state error').replace('Arm steady-state error (mean)', 'Arm steady-state error')
tab('alone', hd, [[sh(r[0])]+r[1:] for r in rw], 'SIMULATION, no swing-up: pendulum released 5° or 10° from upright, 15 s. Compare the 10° columns, because from 5° the first overshoot already stays inside ±3°.', [4.4, 1.6, 1.6, 1.6, 1.6, 1.6, 1.6], 9.5)
h2('26.3 With the swing-up: simulation and hardware')
for s_, k_, t_ in (('Swing-up - simulation', 'swsim', 'SIMULATION: five runs per controller, with the arm starting at −2° to +2°. Median, smallest and largest value.'), ('Swing-up - hardware', 'swhw', 'RIG: all runs with the final gains. Median, smallest and largest value. The LQR fall is in the older run sl_lqi_r1.')):
    hd, rw = sheet(s_, 'Spec'); tab(k_, hd, [[sh(r[0])]+r[1:] for r in rw], t_, [4.4, 3.6, 3.6, 3.6], 9.5)
hd, rw = sheet('Simulation vs hardware', 'Median')
tab('simhw', ['Median after the swing-up', 'LQR SIM', 'LQR RIG', 'PP SIM', 'PP RIG', 'PID SIM', 'PID RIG'], [[sh(r[0])]+r[1:] for r in rw], 'Simulation against hardware.', [4, 1.5, 1.5, 1.5, 1.5, 1.5, 1.5], 10)
hd, rw = sheet('Hardware 19 Dec 2026', 'Hardware, 19')
tab('dec19', ['RIG, 19 December, one run each']+hd[1:], [[sh(r[0])]+r[1:] for r in rw], 'RIG: the three runs with the final single-file program.', [5, 2, 2, 2], 9.5)
h2('26.4 Error integrals and effort after the catch')
rows = []
for n, k in (('LQR SIM', 'SIM LQR'), ('LQR RIG', 'RIG LQR (19 Dec)'), ('PP SIM', 'SIM PP'), ('PP RIG', 'RIG PP (19 Dec)'), ('PID SIM', 'SIM PID'), ('PID RIG', 'RIG PID (19 Dec)')):
    r = S[k]; rows.append([n, f(r['IAE_rad_s'], 3), f(r['ISE_rad2_s'], 4), f(r['ITAE_rad_s2'], 3), f(r['u_peak_V'], 1)+' V', f(r['u_rms_V'], 2)+' V', f(r['sat_pct'], 0)+' %', f(r['theta1_mean_deg'], 2)+'°', f(r['theta0_mean_deg'], 2)+'°'])
tab('effort', ['Run', 'IAE', 'ISE', 'ITAE', 'Peak u', 'rms u', 'Saturated', 'Mean θ₁', 'Mean θ₀'], rows, 'First five seconds after the catch: nominal simulation and runs of 19 December. The means are the steady-state errors, 3 to 13 s after the catch. Units as in Section 21.', [1.6, 1.2, 1.3, 1.2, 1.3, 1.3, 1.5, 1.4, 1.4], 10)
p('IAE and ISE are of the same size in simulation and on the rig, because the catch itself dominates them. ITAE weights late errors, so it is larger on the rig, where the arm keeps rocking. None of these runs was saturated in the first five seconds. On the rig the PID has the smallest error integrals. In simulation it has the smallest IAE and ISE, with PP almost equal in IAE and best in ITAE.')

# ===================================================================== 27
h1('27. Discussion and conclusions')
h2('27.1 Were the targets met?')
tab('check', ['Target', 'Simulation', 'Rig (7 runs)'], [['Automatic catch', 'yes, 15 of 15 runs', 'yes, 7 of 7. One first catch was lost and repeated'], ['30 s without a fall, repeated', 'yes, holds of 32 to 37 s', 'LQR 2 of 3 runs, PID 2 of 2. PP 1 of 2, the other recording ended at 15 s while upright'], ['Pendulum rms < 1.5°', 'yes, 0.14 to 0.16°', 'yes, 0.62 to 1.02°'], ['Settling to ±3° within 1 s', 'yes, 0.17 to 0.46 s', 'yes, 0.19 to 0.73 s'], ['Arm mean < 5°, travel < 50°', 'yes, travel up to 30°', 'yes, travel up to 28°'], ['No long saturation', 'yes', 'yes, largest 9.4 V in the first 5 s']], 'Targets of {tab:targets} against the results after the swing-up.', [2.8, 4, 4.6], 10)
h2('27.2 Which controller performed best?')
p('**PID is our choice for the demonstration.** In simulation it settles fastest, has the smallest overshoot after the catch and is back first after both pushes. On the rig it also has the smallest median pendulum rms (0.74°), and both of its runs held until we stopped them.')
p('**LQR** has the longest hold on the rig (57.9 s) and the smallest pendulum peak after both simulated pushes. Its weights make the tuning easy to explain. It is the most sensitive to extra delay. **Pole placement** has the largest phase margin and gives direct control over the speed of each motion, and it has the smallest error integral after the small push, but a faster choice of poles failed on the rig.')
p('The differences on the rig are small compared with the spread between runs. With two or three runs each, the hardware results show that all three work. They do not prove a ranking.')
h2('27.3 What worked, what did not, and the fixes')
tab('problems', ['Problem', 'Cause', 'Fix'], [['Pendulum fell right after the catch', '20 ms delay between arm and pendulum', '20 ms predictor in every stabilizer'], ['Small corrections had no effect', '5.7 V dead band of motor and gearbox', 'offset in the direction of the command: 5.2 V on the rig, 5.8 to 5.9 V in simulation'], ['Arm drifted towards the 50° limit', 'error of about 1° in the pendulum zero', 'integral of the arm angle'], ['Swing stalled before the top', 'noisy energy estimate', 'energy taken at the turning points'], ['Pendulum count frozen', 'encoder block without pull-ups', 'own decoder in the Simulink model'], ['Fast pole placement lost every catch', 'noise amplified to ±12 V', 'milder poles'], ['Arm encoder read zero (19 Dec)', 'loose wires', 'refitted, then checked by hand'], ['Phase 2 gains failed on the rig', 'CAD model without dead band and delay', 'model identified on the rig']], 'Problems during the project.', [3.2, 3.8, 3.6], 10)
h2('27.4 Limits of this work')
bl('Two or three rig runs per controller with the final gains. More runs are needed to rank them.', 'The equal push tests exist in simulation only. A repeatable mechanical push is the next experiment.', 'The simulation holds calmer than the rig, because its dead band is fixed and fully cancelled (Section 25.2). An offset of 5.8 V has not been tried on the rig.', 'The live dashboard still has to be tested with the final single-file program.')
h2('27.5 Conclusion')
p('We modelled the Furuta pendulum from its equations and from CAD, showed that upright is unstable but controllable and observable, and identified the parameters of the real rig. One energy-based swing-up and one Stateflow supervisor serve three stabilizers. The same logic and gains run in simulation and on the ESP32. On the rig every controller swings the pendulum up, catches it and balances it without help, and settles in less than one second.')

# ===================================================================== 28
h1('28. Individual contributions')
p('The project covered the following work packages: modelling and derivation, CAD and Simscape, parameter identification, stability analysis, PID, pole placement and LQR design, swing-up and Stateflow, mechanical assembly and wiring, ESP32 program, dashboard and digital twin, rig tests, report and video.')
NAMES = [[x['name'], x['id']] for x in csv.DictReader(open(os.path.join(HERE, 'team_members.csv'), encoding='utf-8'))]   # not on GitHub: names and IDs
tab('contrib', ['Member', 'ID', 'Contribution'], [[a, b, '[to be filled in by the team]'] for a, b in NAMES], 'Contribution of each team member.', [3.6, 1.6, 5.6])

# ===================================================================== 29
h1('29. References')
h3('Theory and design')
REF = [
 'MCT411 / MCT413s / MCT414, *Furuta Pendulum Project Description*, Ain Shams University, Fall 2026.',
 'B. S. Cazzolato and Z. Prime, “On the Dynamics of the Furuta Pendulum,” Journal of Control Science and Engineering, 2011, article 528341.',
 'K. J. Åström and K. Furuta, “Swinging up a Pendulum by Energy Control,” Automatica, 36(2), 2000.',
 'G. F. Franklin, J. D. Powell and M. Workman, Digital Control of Dynamic Systems, 3rd ed.',
 'K. Ogata, Modern Control Engineering, 5th ed., Prentice Hall, 2010.',
 'K. Furuta, M. Yamakita and S. Kobayashi, “Swing-up control of inverted pendulum using pseudo-state feedback,” Proc. IMechE Part I, 206(4), 1992.',
 'MathWorks documentation: Simscape Multibody, Simscape Electrical (H-Bridge), Control System Toolbox, Simulink Design Optimization, Stateflow, Arduino support package.',
 'Espressif, ESP-IDF Programming Guide v5.3.',
 'Ben Katz, “Furuta Pendulum,” video, https://www.youtube.com/watch?v=XKzzWe15DEw',
 'Robotics GEE, “Rotary Inverted Pendulum Control using LQR | STM32,” video, https://www.youtube.com/watch?v=1rarHSgbDhA',
 'Cillk 11, “Rotary Inverted Pendulum (PID),” video, https://www.youtube.com/watch?v=bY4t6yfBA24',
 'Previous ASU projects, videos: https://www.youtube.com/watch?v=D3wFRbZpMtU, https://www.youtube.com/watch?v=1aN-A-AvBck, https://www.youtube.com/watch?v=ilNLgx1Jl00',
 'Team 6, Modeling_and_Linearization (Base_Model, Linearization_Stability, Parameter-Estimation) and Rig/params/furuta_rig_params.m.',
 'Team 6, 3_ESP32_Firmware/TUNING_LOG.md: C firmware, runs and tuning steps, 15 and 16 December 2026.',
 'Team 6, Rig/hardware/furuta_esp32.slx, furuta_dashboard.m, design_lqr.m and design_pp.m.',
 'Team 6, MATLAB_LOG.md and Rig/releases: dated log of every change and run, saved builds.',
 'Team 6, Simple_Simulation/furuta_simple_sim_hbridge.slx and Report/data: simulations and margins.',
 'Team 6, Rig/results/hw_session: data of all rig runs of the Simulink program.',
 'Team 6, Controller_Specs_Simulation_vs_Hardware/Controller_Specs_Results.xlsx: settling times and specs.',
 'Team 6, 5_Video: raw recordings LQR.mp4, Pp.mp4, PID.mp4 and the demonstration video.']
for i, t in enumerate(REF, 1):
    if i == 13: (h3('Project files and records'), note('Paths are relative to 2_MATLAB_Final. Repository: https://github.com/Khalidekbal/Hybrid-Control'))
    R.ref(i, t.replace('*', ''))


# ===================================================================== appendices
h1('Appendix A. Project files')
p('All final files are on GitHub. The project is in the folder `Furuta_Clean/2_MATLAB_Final`:')
link('https://github.com/Khalidekbal/Hybrid-Control')
tab('files', ['File or folder', 'Content'], [
 ['run_all.m', 'the one file to run: sets all paths and parameters, then shows a menu (Appendix B.1)'],
 ['Simple_Simulation/furuta_simple_sim_hbridge.slx', 'the final simulation in one file: H-bridge, motor, Simscape pendulum, Stateflow chart and the three controllers, with the three STEP parts'],
 ['Rig/hardware/furuta_esp32.slx', 'the complete ESP32 program: encoder driver, controller, Stateflow chart, gains, pins'],
 ['Rig/hardware/furuta_dashboard.m', 'dashboard and digital twin'],
 ['Rig/hardware/design_lqr.m, design_pp.m', 'gain calculation'],
 ['Rig/params/furuta_rig_params.m', 'all rig parameters with their sources'],
 ['Controller_Specs_Simulation_vs_Hardware/', 'settling times and specs of simulation and rig: Excel file, data, figures and scripts'],
 ['Modeling_and_Linearization/', 'CAD model, linearization, parameter estimation, torque-input designs'],
 ['Rig/results/hw_session/', 'data of the rig runs'], ['Rig/releases/', 'dated builds'],
 ['Report/', 'scripts, data and figures of this report'], ['MATLAB_LOG.md', 'log of changes and runs'],
 ['HOW_TO_RUN_MANUALLY.md, HARDWARE_COMMANDS.md', 'step-by-step guides']], 'Main files in 2_MATLAB_Final.', [5, 6], 10)
p('The CAD models find the STEP files inside the project folder, so they open on any computer after `setup_project` or `run_all`.')

h1('Appendix B. Reproducing the results')
p('The software is MATLAB R2026a with Simulink, Stateflow, Simscape, Simscape Multibody, Simscape Electrical, Control System Toolbox, Embedded Coder and the Arduino support package with ESP32.')
h2('B.1 Simulation: start with run_all.m')
p('`run_all.m` is the only file that has to be started. Download the project from GitHub (Appendix A), open the folder `2_MATLAB_Final` in MATLAB and run it. It adds the paths, loads the parameters, prints the gains and shows this menu:')
code("""run_all                  % set-up, then the menu. run_all(2) goes straight to option 2
  1  Simulate one controller and watch it in the dashboard      SIMULATION
  2  Simulate all three controllers (table)                     SIMULATION
  3  Show the LQR and PP designs (gains, poles)
  4  Live dashboard on the rig                                  RIG
  5  Load the program onto the ESP32                            RIG
  6  Replay the best rig runs
  7  Open the two main models (simulation and ESP32)
  8  Settling time and specs, simulation against hardware""")
p('The same steps from the command line:')
code("""cd Furuta_Clean/2_MATLAB_Final
run_all(0)                       % paths and parameters only
L = design_lqr();                % LQR gain and poles
P = design_pp([-25.2+12.21i -25.2-12.21i -7.991 -2.102 -0.5]);
S = run_simple_sim(1);           % 1 LQR, 2 PP, 3 PID. SIMULATION
opt = struct('tEnd',31,'pushes',[18 20 .05; 24 40 .05]);
S2 = run_simple_sim(1,opt);      % with the two pushes of Section 20
furuta_dashboard(S)              % replay in the dashboard""")
h2('B.2 Rig')
steps('Motor power off, USB connected. Run `run_all` and choose 5 to load the program onto the ESP32, then 4 for the live dashboard.', 'Press Connect. Turn both joints by hand and press the E-stop to check the signals.', 'Centre the arm on its mark and let the pendulum hang still. Press Zero.', 'Motor power on, one hand on the switch, everyone clear of the arm.', 'Choose the controller and press Go. Press Stop to end the run and Save log to keep the data.')
h2('B.3 Figures and tables')
bl('`make_report_figures.m`, `make_stability_figures.m`, `make_closed_loop_figures.m`: plots and data files.', '`make_controller_specs.m` and `make_specs_workbook.py`: settling tables and Excel workbook.', '`build_final_report.py`: reads these data and writes this document.')

h1('Appendix C. Reading the hardware evidence')
fig('rigstates', 'rig_three_controllers.png', 'RIG, 19 December: angles and state of the chart during the three runs. The black line shows the change from SWINGUP to STABILIZE recorded on the board.', W, 13)
fig('rigzoom', 'rig_hold_zoom.png', 'RIG, 19 December: ten seconds of each hold, 2 to 12 s after the catch.', 15.4)
p('Earlier runs with the C firmware on 16 December used the same swing-up and the first version of the gains. We used them to judge the tuning steps. They are not part of the results in Section 26.')
tab('esp', ['Run', 'Controller', 'First catch', 'Held', 'Pend. rms', 'Arm mean'], [['s2', 'PID', '13.4 s', '46.8 s', '0.78°', '+0.02°'], ['s3', 'PID', '9.6 s', '50.7 s', '0.71°', '−0.10°'], ['s4', 'PID', '5.5 s', '54.6 s', '0.65°', '−0.01°'], ['s5', 'PID', '23.0 s', '37.2 s', '0.63°', '−0.21°'], ['s6', 'PID', '17.2 s', '43.2 s', '0.75°', '+0.21°'], ['s7', 'PID', '1.87 s', '58.5 s', '0.70°', '+0.06°'], ['s8', 'PID', '5.64 s', '54.6 s', '0.64°', '−0.08°'], ['s9', 'PID', '7.88 s', '52.4 s', '0.68°', '+0.10°'], ['s10', 'PID', '23.3 s', '36.8 s', '1.04°', '+0.98°'], ['s11', 'PID', '13.45 s', '46.8 s', '1.24°', '+0.62°'], ['l1', 'LQR, no integral', '14.0 s', '46.2 s', '0.95°', '+8.2°'], ['pp1', 'PP, no integral', '2.74 s', '57.4 s', '0.63°', '+4.1°'], ['pp2', 'PP, no integral', '8.25 s', '52.1 s', '0.62°', '+13.3°']],
 'RIG, C firmware, 60 s runs. Every first catch held until the stop. LQR and PP parked the arm off centre, which led to the arm integral.', [1, 2.4, 1.6, 1.4, 1.6, 1.6], 10)

h1('Appendix D. Hand derivation')
p('The scanned pages show our first derivation of the equations of motion and the state-space form (planar model, τ as input). The complete equations are in Section 4.')
for i in range(0, 6, 2): fig('scan%d' % i, [os.path.join(HERE, 'assets', 'math_p%d.jpg' % k) for k in (i+1, i+2)], 'Hand derivation, pages %d and %d.' % (i+1, i+2), W)

h1('Appendix E. Key code of the ESP32 program')
p('These functions are inside the Stateflow chart of `furuta_esp32.slx`. They are printed as they run on the board, without the comments. C holds the gains and limits.')
h2('E.1 Capture test and fallback')
code("function ok = capture_ready(x_)\nE = 0.5*x_(4)^2/C.w0sq + cos(x_(3)) - 1;\nok = abs(x_(3)) < C.captureAngle && abs(x_(3) + x_(4)/sqrt(C.w0sq)) < C.captureZ && ...\n     abs(x_(1)) < C.captureArm && abs(x_(2)) < C.captureArmVel && ...\n     E > C.captureEmin && E < C.captureEmax;\nend\n\nfunction f = stab_fallback(x_)\nf = abs(x_(3)) > C.fallbackAngle || abs(x_(1)) > C.stabArmFallback;\nend")
h2('E.2 Stabilizer (LQR case)')
code("T  = C.predSteps*C.Ts;                       % 4 steps of 5 ms = 20 ms\ndv = dth0 - hist_(2);\ndx = th0 - hist_(1) - hist_(2)*T;\ng  = C.w0sq*sin(th1);   c = cos(th1);\nth1p  = th1 + dth1*T + 0.5*g*T*T + C.predKp*c*dx;\ndth1p = dth1 + g*T + C.predKp*c*dv;\nth1 = th1p; dth1 = dth1p;\n\nK = C.K_LQR;\nxin = min(max(xi_ + th0*C.Ts, -C.pid.intLimit), C.pid.intLimit);\nu_ = -(K(1)*th0 + K(2)*dth0 + K(3)*th1 + K(4)*dth1 + C.KI_LQR*xin);\nif C.KI_LQR ~= 0 && abs(u_) + C.dbV < C.supplyV && abs(th0) < C.armSwingLimit\n    xi_ = xin;                               % no wind-up\nend\n\nif abs(u_) > C.dbMinV                        % dead-band compensation\n    if u_ > 0, u_ = u_ + C.dbV; else, u_ = u_ - C.dbV; end\nend\nif th0 >= C.armSwingLimit && u_ > 0          % soft limit at 70 deg\n    u_ = -C.bounceV;\nelseif th0 <= -C.armSwingLimit && u_ < 0\n    u_ = C.bounceV;\nend\nu_ = min(max(u_, -C.supplyV), C.supplyV);")
h2('E.3 Energy pump of the swing-up')
code("pump_amp = sqrt(2*C.w0sq*max(E + 2, 0));\nth1_mid = th1 + dth1*0.5*C.swLead;           % pendulum 45 ms ahead\ndth1_p  = dth1 + C.w0sq*sin(th1_mid)*C.swLead;\nth1_p   = th1 + 0.5*(dth1 + dth1_p)*C.swLead;\npump = min(max(C.swPumpGain*dth1_p*cos(th1_p)/max(pump_amp, C.swPumpMin), -1), 1);\nE_err = C.swEtarget - E;\nif E_err > 0                                  % add energy\n    stroke = min(max(C.swStrokeMin + pumpScale*C.swKTP*E_err, C.swStrokeMin), 1);\nelse                                          % remove energy\n    stroke = max(C.swKEover*E_err, -C.swStrokeOver);\nend\nif E_err < -C.swOverMinE, stroke = min(stroke, -C.swStrokeOverMin); end\nr = -stroke*pump*C.swArmRad;")

h1('Appendix F. Where each requirement is answered')
tab('rubric', ['Required item of the project description', 'Where'], [['Contribution of each team member', 'Section 28'], ['Mathematical modelling and assumptions', 'Sections 4 and 5, Appendix D'], ['Parameter identification', 'Section 6'], ['Validation of Simscape against the state-space model', 'Sections 7 and 8.3'], ['Stability, controllability and observability', 'Sections 2 and 8'], ['Design procedure and control requirements', 'Section 3.1'], ['PID, pole placement and LQR: method, tuning, Q and R', 'Sections 13 to 15'], ['Closed-loop poles and margins', 'Section 16'], ['Energy-based swing-up', 'Sections 10 and 11'], ['Stateflow implementation, safety and recovery', 'Sections 17 and 18'], ['Simulation results and comparison of metrics', 'Sections 19, 20 and 26'], ['Robustness and disturbance rejection', 'Sections 20 and 21'], ['Hardware implementation (HIL), wiring and encoders', 'Section 22'], ['Dashboard and digital twin', 'Section 23'], ['Experiments, repeated runs', 'Section 24, Appendix C'], ['Simulation against experiment', 'Sections 25 and 26'], ['Rise, settling, overshoot, steady-state error, IAE, ISE, ITAE, effort', 'Sections 21 and 26'], ['What worked, what failed, limits', 'Section 27'], ['References including videos', 'Section 29'], ['Version history and how to run', 'Section 22.3, Appendices A and B']], 'Checklist against the project description [1].', [7, 4.4], 10.5)

if __name__ == '__main__':
    from PIL import Image
    for a, b in (('pd_notation.jpeg', 'assets_notation.png'), ('pd_procedure.png', 'assets_procedure.png')):
        Image.open(os.path.join(HERE, 'assets', a)).convert('RGB').save(os.path.join(HERE, 'figures', b))
    R.cover(NAMES, 'rig_photo_upright.jpg'); R.toc(); R.build()
    R.d.core_properties.title = 'Furuta Pendulum, Final Report, Team 6'; R.d.core_properties.author = 'Team 6'
    R.d.save(sys.argv[1]); print('figures', R.nf, 'tables', R.nt)
