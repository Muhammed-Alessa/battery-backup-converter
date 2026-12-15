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
- At start-up the inductor current carries an offset that dies out over about 1 to 2 ms; it does not change the averages. A sudden phase jump leaves the same kind of offset, which is the next thing to study.

![Step 3 DAB power vs phase shift](step3/step3_power_vs_phase.png)
