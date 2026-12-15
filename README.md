# battery-backup-converter
Simulink models of a battery backup converter for homes on weak grids: bidirectional DC-DC, DC link and outage ride-through

## Step 1: battery current control (averaged model)

- Model: [`step1/step1_averaged.slx`](step1/step1_averaged.slx) (MATLAB R2023b, Simscape Electrical).
- Circuit: a 400 V DC link on side 1 and a 200 V battery on side 2 of a nonisolated Bidirectional DC-DC Converter with averaged switches, L = 1 mH. Positive current charges the battery.
- Current loop: PI with Kp = 0.031 A⁻¹ and Ki = 39.5 A⁻¹s⁻¹ (designed for a 2 kHz crossover), output limited to ±0.5 with clamping anti-windup, plus a 0.5 duty feedforward (V_bat / V_dc). A first-order lag with a 25 µs time constant stands in for the PWM delay.
- Test: the current reference steps from +10 A (charging) to -10 A (discharging) at 1 ms. The current undershoots to about -11 A and settles within about 2.5 ms. The dip at start-up comes from the lag starting at zero.

![Step 1 current step test](step1/step1_step_test.png)

Credit: the Average Modulator and Gate Driver subsystems come from the MATLAB File Exchange model "Bidirectional converter average model" (version 1.0.0).

## Step 1: battery current control (switching model)

- Model: [`step1/step1_switching.slx`](step1/step1_switching.slx) (MATLAB R2023b, Simscape Electrical).
- Same circuit and current loop as the averaged model, but with ideal semiconductor switches driven at 20 kHz: the duty is compared with a 0-to-1 sawtooth carrier, and the pulse P drives one switch while 1 - P drives the other. The 25 µs lag is shortened to 1 µs, since the PWM now supplies the real delay. Maximum solver step: 0.5 µs.
- Test: the same +10 A to -10 A step at 1 ms. The inductor current ripple is about 5 A peak to peak, as expected from V_dc·D(1 - D)/(L·f_sw) at D = 0.5. The middle of the ripple band dips to about -11.8 A after the step and then settles more slowly than in the averaged model, because the controller sees the ripple at the moment the carrier crosses the duty. Sampling the current in the middle of each pulse would remove this; that is left for a later step.

![Step 1 switching model step test](step1/step1_switching_test.png)

## Step 2: DC link, a 3 kW load and a grid cut

- Model: [`step2/step2_dclink.slx`](step2/step2_dclink.slx) (MATLAB R2023b, Simscape Electrical), built on the step 1 averaged model.
- Circuit: a 400 V source (the grid side) feeds the DC link through a switch that opens at 20 ms. The DC link has a 1 mF capacitor and a 3 kW constant-power load (a controlled current source drawing 3000 / V_dc). The step 1 battery converter sits on the same DC link.
- Takeover: a voltage PI (Kp = 2.5 A/V, Ki = 316 A/(V·s), a 200 Hz loop, battery current limited to ±30 A with clamping anti-windup) acts on V_dc − 400 V and sets the battery current reference. It is held at zero until the takeover instant, here 2 ms after the cut.
- Result at 1 mF and a 2 ms takeover: the DC link falls to 383.7 V, then recovers to 400 V. The battery current hits the −30 A limit, then settles at −15 A (3 kW / 200 V).

![Step 2 takeover](step2/step2_takeover.png)

### Dip table

[`step2/step2_dip_table.m`](step2/step2_dip_table.m) runs the model for three capacitors and three takeover delays t_d, and compares the lowest DC-link voltage with the energy balance V_min = sqrt(V0² − 2·P·t_d / C) (V0 = 400 V, P = 3 kW). Results in [`step2/step2_dip_table.csv`](step2/step2_dip_table.csv):

| t_d | C = 0.5 mF: model / formula | C = 1 mF | C = 2 mF |
|---|---|---|---|
| 1 ms | 382.7 / 384.7 V | 391.5 / 392.4 V | 395.1 / 396.2 V |
| 2 ms | 367.2 / 368.8 V | 383.7 / 384.7 V | 392.0 / 392.4 V |
| 5 ms | 316.9 / 316.2 V | 360.0 / 360.6 V | 380.3 / 380.8 V |

The model sits up to 2 V below the formula, because the battery current needs a moment to ramp up after the takeover. The one case above the formula (0.5 mF, 5 ms) comes from the idle battery drifting to a small discharge current while the voltage falls. The dip depends only on t_d / C: 0.5 mF with a 1 ms takeover gives about the same dip as 1 mF with 2 ms. **A takeover twice as fast lets the DC-link capacitor be half the size.**

## Step 3: dual active bridge (DAB), open loop

- Model: [`step3/step3_dab.slx`](step3/step3_dab.slx) (MATLAB R2023b, Simscape Foundation blocks), built from parts so that every value is explicit: two full bridges of four ideal switches each (closed resistance 1 mΩ), an ideal transformer with an 8:1 winding ratio (400 V side : 48 V side), and a 1.1 µH series inductor on the 48 V side. A 400 V source stands for the DC link and a 48 V source for the battery.
- Modulation: single phase shift. Both bridges make 50 % square waves at 50 kHz, and the battery bridge is delayed by the phase shift φ.
- Check: [`step3/step3_power_sweep.m`](step3/step3_power_sweep.m) runs the model for φ from −90° to 90° and compares the battery power (battery current averaged over the last 1 ms of a 3 ms run) with the single-phase-shift equation P = V_bat · (V_dc / n) · φ · (π − |φ|) / (2π² · f_sw · L). Results in [`step3/step3_power_sweep.csv`](step3/step3_power_sweep.csv):

| φ | −90° | −60° | −30° | −15° | 0° | 15° | 30° | 60° | 90° |
|---|---|---|---|---|---|---|---|---|---|
| model (kW) | −5.39 | −4.82 | −3.02 | −1.65 | 0.00 | 1.67 | 3.05 | 4.86 | 5.52 |
| equation (kW) | −5.45 | −4.85 | −3.03 | −1.67 | 0 | 1.67 | 3.03 | 4.85 | 5.45 |

- The model stays within about 1.2 % of the equation. Positive φ charges the battery, negative φ discharges it, and the power peaks at about ±5.45 kW at ±90°. A takeover from charging to discharging is the phase shift changing sign.
- At start-up the inductor current carries an offset that dies out over about 1 to 2 ms; it does not change the averages. A sudden phase jump leaves the same kind of offset (part C below).

![Step 3 DAB power vs phase shift](step3/step3_power_vs_phase.png)

## Step 3, part C: the charge-to-discharge phase jump

- Model: [`step3/step3_jump.slx`](step3/step3_jump.slx) (MATLAB R2023b), the step 3 DAB with one change: a Switch hands the battery bridge's gate signal from Pulse Generator1 (φ = +30°, charging at 3.03 kW) to Pulse Generator2 (φ = −30°, a 330° delay, discharging) at the time set in the Step block. This is the takeover: the phase shift changes sign in one step.
- Test: [`step3/step3_jump_test.m`](step3/step3_jump_test.m) runs the model twice, with the jump at 3.005 ms (90° after the 400 V bridge switches on) and at 3.000 ms (exactly when it switches on), and logs the inductor current. Results in [`step3/step3_jump_test.csv`](step3/step3_jump_test.csv):

| Jump at | Peak / trough in the first two cycles after the jump | DC offset at 3.02 ms | DC offset at 4.42 ms | Battery current, cycle before → first full cycle after |
|---|---|---|---|---|
| 3.005 ms (90° after the 400 V edge) | 226.8 / 54.3 A | 137.9 A | 10.4 A | +63.5 → −61.9 A |
| 3.000 ms (on the 400 V edge) | 83.8 / −81.0 A | 1.3 A | 0.1 A | +63.5 → −62.8 A |

- Both jumps reverse the power within one 20 µs switching period: the battery current goes from about +63.5 A (charging) to about −62 A (discharging) in the first full cycle after the jump.
- The difference is the DC offset left in the inductor current. Jumping 90° after the 400 V bridge switches on lifts the whole current by about 145 A, so the peak reaches about 227 A against ±82 A in steady state. The offset falls from 137.9 A at 3.02 ms to 10.4 A at 4.42 ms, a time constant of 0.54 ms, equal to L/R with about 2 mΩ of switch resistance. Jumping exactly when the 400 V bridge switches on leaves about 1 A.
- Why: the inductor current cannot jump, so after the phase change it starts from the old steady-state value instead of the new one, and the difference stays on as a DC offset. For +30° → −30° the old and new steady-state currents are equal (−81.8 A) only at the 400 V bridge's switching edges; from 30° to 150° after an edge they are about 145 A apart. So a jump at an arbitrary instant leaves the full offset about two times out of three. The start-up offset in the open-loop runs has the same cause: the current starts at 0 A where the steady state needs −81.8 A.
- In real hardware an offset like this would push the current far above its rating and could saturate the inductor. A fast takeover therefore needs the phase change to be timed or shaped, not only made quickly. Soft switching through the jump: part D below.

![Step 3 phase jump](step3/step3_jump_test.png)

## Step 3, part D: soft switching through the jump

- Test: [`step3/step3_zvs_test.m`](step3/step3_zvs_test.m) runs [`step3/step3_jump.slx`](step3/step3_jump.slx) with the jump at 3.005 ms and at 3.000 ms, logs the inductor current and the gate signals of both bridges, and checks every switching moment from 2.9 ms on. A switch turns on at zero voltage only if the inductor current flows the right way at that moment (current positive from the 400 V side to the battery side):

| Bridge | Turning on is soft if | Turning off is soft if |
|---|---|---|
| 400 V bridge | i_L < 0 | i_L > 0 |
| battery bridge | i_L > 0 | i_L < 0 |

- The switches in the model are ideal, with no capacitance, so this checks only the direction of the current. Real switches also need a minimum current to charge and discharge their capacitances during the dead time.
- Results in [`step3/step3_zvs_summary.csv`](step3/step3_zvs_summary.csv), with every switching moment in [`step3/step3_zvs_edges.csv`](step3/step3_zvs_edges.csv):

| Jump at | Before the jump: moments / hard | After the jump: moments / hard | Hard moments | Hard from → to | Largest wrong-way current |
|---|---|---|---|---|---|
| 3.005 ms (90° after the 400 V edge) | 22 / 0 | 300 / 37 | battery bridge off 22, 400 V bridge on 15 | 3.008 → 3.428 ms | 78.8 A |
| 3.000 ms (on the 400 V edge) | 20 / 0 | 302 / 1 | battery bridge on 1 | at 3.000 ms | 80.9 A |

- Before either jump every switching moment is soft: at 30° and 48 V both bridges are inside the zero-voltage-switching limits of the single-phase-shift DAB (Kheraluwala et al., IEEE Trans. Ind. Appl., 1992).
- Jumping 90° after the 400 V edge loses soft switching 37 times over 0.42 ms. The 145 A offset from part C lifts the current, so the battery bridge turns off against up to 79 A and the 400 V bridge turns on against up to 59 A flowing the wrong way, until the offset has decayed below the current margins of the new steady state (66.7 A and 81.8 A).
- Jumping on the 400 V edge leaves no offset but switches hard once: at that instant the old gate (Pulse Generator1) is low and the new one (Pulse Generator2) is high, so the battery bridge turns on together with the 400 V bridge while the current is −80.9 A.
- So a one-step phase change cannot give both: the instants without an offset are exactly the instants where the step forces an extra battery-bridge edge against the current. Published transient methods reshape the pulses during the reversal to remove the DC bias and keep zero-voltage switching (for example Yin et al., IEEE Trans. Ind. Electron., 2021; Han et al., IEEE Trans. Ind. Appl., 2024). The takeover in this project will use such a method instead of a plain jump.

![Step 3 soft switching through the jump](step3/step3_zvs_test.png)

## Step 4: DC link with a 100 Hz pulsating load

- Model: [`step4/step4_pulsating.slx`](step4/step4_pulsating.slx) (MATLAB R2023b), made from the step 2 model by [`step4/step4_build.m`](step4/step4_build.m) (run it in a folder that also holds `step2_dclink.slx`). Three changes:
  - The load draws p(t) = 3000 + 3000·sin(2π·100·t + phase) W, as a single-phase inverter at 3 kW draws from its DC link: 0 to 6 kW, 100 times a second.
  - From the takeover on, a feedforward adds −p_ff(t) / 200 V to the battery current reference, where p_ff is either the load's average power (3 kW, so 15 A) or its instantaneous power.
  - The voltage PI is slowed to a 10 Hz loop (gains scaled with C), so that it refills the DC link after the dip without chasing the 100 Hz ripple.
- Before the cut, the 400 V source supplies the load's pulsating power and the DC link carries no ripple. This stands for an online (double-conversion) unit whose rectifier draws its power in phase with the inverter.
- Test: [`step4/step4_sweep.m`](step4/step4_sweep.m) cuts the grid at 20 ms at the worst instant for each case (average: the load power at its mean and rising; instantaneous: the gap centred on the load's peak), lets the battery take over t_d = 0.5, 1 or 2 ms later, and sweeps C = 0.25, 0.5, 1 and 2 mF. It compares the lowest DC-link voltage with the energy model V_min = sqrt(V0² − 2E/C), where the energy taken from the capacitor is E = P·t_d + P/ω (average) or E = P·t_d + (P/ω)·sin(ω·t_d) (instantaneous), with ω = 2π·50 rad/s. Results in [`step4/step4_sweep.csv`](step4/step4_sweep.csv), lowest DC-link voltage, model / energy model:

| Battery gives | t_d | C = 0.25 mF | C = 0.5 mF | C = 1 mF | C = 2 mF |
|---|---|---|---|---|---|
| average | 0.5 ms | 300.6 / 267.6 V | 351.2 / 340.3 V | 375.9 / 371.4 V | 388.0 / 385.9 V |
| average | 1 ms | 286.1 / 244.1 V | 344.4 / 331.4 V | 372.7 / 367.3 V | 386.4 / 384.0 V |
| average | 2 ms | 251.9 / 188.7 V | 328.6 / 312.7 V | 365.0 / 359.0 V | 382.6 / 380.1 V |
| instantaneous | 0.5 ms | 357.5 / 368.8 V | 379.1 / 384.7 V | 389.6 / 392.4 V | 394.7 / 396.2 V |
| instantaneous | 1 ms | 325.1 / 335.3 V | 363.8 / 369.0 V | 382.1 / 384.8 V | 391.1 / 392.5 V |
| instantaneous | 2 ms | 256.3 / 259.0 V | 333.2 / 337.0 V | 367.6 / 369.8 V | 384.0 / 385.2 V |

- Battery gives only the average: the DC link needs 1 mF to stay at or above 360 V for every takeover time tested. After the takeover the capacitor still carries the 100 Hz swing (about 26 V peak to peak at 1 mF, close to P / (ω·V·C) = 24 V), and that swing, not the takeover speed, sets its size. The model sits above the energy model because the voltage loop starts refilling the link.
- Battery follows the load: the capacitor shrinks with the takeover time, 1 mF at 2 ms and 0.5 mF at 1 ms. At 0.5 ms, 0.25 mF just misses (357.5 V against 368.8 V in the energy model). The gap is the battery converter's current rise: with 1 mH and 200 V it needs about 0.15 to 0.2 ms to reach the 30 A peak, which acts as extra takeover delay. The DAB of step 3 reverses its current within one 20 µs switching period, so it should close most of that gap (step 5 below models it).
- The price of following the load: the battery current pulses between 0 and 32 to 35 A at 100 Hz instead of staying near 15 A.
- So a small DC link needs both a fast takeover and a battery converter that carries the 100 Hz power. Where that 100 Hz power should go, the capacitor or the battery, is the trade-off to study next.
- The Average Modulator and Gate Driver subsystems are the File Exchange parts credited in step 1.

![Step 4 DC link with a 100 Hz pulsating load](step4/step4_sweep.png)

## Step 5: the DAB on the DC link

- Model: [`step5/step5_dab_dclink.slx`](step5/step5_dab_dclink.slx) (MATLAB R2023b), the step 3 DAB with its 400 V source moved behind the DC link of step 4:
  - A grid breaker (an ideal switch, 10 mΩ when closed) connects the 400 V source to the DC link and opens at 2.5 ms.
  - The DC link is a 0.25 mF capacitor starting at 400 V.
  - The load is a controlled current source drawing p(t) / v from the DC link, with p(t) = 3000 + 3000·sin(2π·100·t + phase) W as in step 4. The phase, −100π·0.5·10⁻³ rad, centres the 0.5 ms gap on the load's 6 kW peak, the worst case. The measured voltage v passes a 10 µs filter (Transfer Fcn, which avoids an algebraic loop) and a 100 V floor (Saturation).
  - The inductor is cut from 1.1 µH to 0.8 µH so that the DAB can carry the load's 6 kW peak: at 400 V its maximum is 5.45 kW with 1.1 µH and 7.5 kW with 0.8 µH.
- Phase control: a MATLAB Function (`phase_control`) makes the battery bridge's gate. From the takeover on, it sets the phase shift each instant so that the DAB carries the load's instantaneous power, by inverting the step 3 equation with the measured DC-link voltage: K = V_bat · (v / n) / (2π² · f_sw · L), P = −on · p(t), φ = sign(P) · (π − sqrt(π² − 4|P| / K)) / 2. It outputs g = 0.5 + sin(2π · f_sw · t − φ), and the battery bridge's switches close while g > 0.5, their threshold, so the bridge's edges move smoothly with φ. Before the takeover on = 0, so φ = 0 and the DAB carries no power. There is no voltage loop: the DAB follows the load by feedforward only.
- Takeover: the Takeover block (a Ramp starting at 3 ms) and a 0-to-1 Saturation make on. With slope 1e9 /s it steps at once (jump); with slope 2e4 /s, the model's setting, it rises over 0.05 ms, 2.5 switching periods (ramp).
- Test: [`step5/step5_test.m`](step5/step5_test.m) runs both takeovers to 12.5 ms and logs the DC link and the inductor current. Results in [`step5/step5_summary.csv`](step5/step5_summary.csv), with in brackets the predictions of [`step5/step5_dab_dclink_predict.c`](step5/step5_dab_dclink_predict.c), an independent switching model of the same circuit in C (5 ns steps; build and run commands at its top), written before the Simulink runs:

| Takeover | Lowest DC link, 2.5 to 5.5 ms | DC link at 12.5 ms | Peak inductor current in the 1 ms after the takeover | Largest DC offset of the inductor current | DC offset at 3.5 ms |
|---|---|---|---|---|---|
| jump | 367.8 V at 3.01 ms (367.8 V) | 367.2 V (367.8 V) | 373.4 A (374.4 A) | 185.1 A | 51.7 A |
| ramp over 0.05 ms | 366.6 V at 5.49 ms (366.7 V) | 365.9 V (366.5 V) | 211.0 A (211.1 A) | 31.7 A | 5.7 A |

- The DC offset is the inductor current's mean over each 20 µs switching period.
- The DAB closes the gap that step 4 left. With 0.25 mF and a 0.5 ms takeover the DC link now stays at 367.8 V, against 357.5 V in step 4, where the 1 mH converter needed 0.15 to 0.2 ms to raise its current. The DAB delivers the commanded power within about one switching period, so the dip comes close to the 368.8 V of step 4's energy model, which assumes the battery takes the whole load at once.
- The jump, made on a 400 V bridge edge, leaves a 185 A DC offset in the inductor current. It decays with L/R ≈ 0.39 ms and lifts the peak to 373 A, against about 190 A in steady state. Spreading the same change over 0.05 ms keeps the offset at 32 A and the peak at 211 A. The cost is energy: without a voltage loop the link settles about 1.2 V lower.
- With feedforward only, the DC link keeps drifting down slowly after the takeover, about 0.6 V more than the C model by 12.5 ms. A voltage loop on top of the feedforward would hold it.
- A lesson from the build: a Rate Limiter as the ramp made the simulation miss one battery-bridge switching edge during the ramp (it switched 2.85 µs late), which showed as a false 305 A offset. A Ramp block followed by a Saturation, both continuous, fixed it; every switching edge then falls within 0.01 µs of the C model.

![Step 5 DAB on the DC link](step5/step5_test.png)
