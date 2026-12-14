# battery-backup-converter
Simulink models of a battery backup converter for homes on weak grids: bidirectional DC-DC, DC link and outage ride-through

## Step 1: battery current control (averaged model)

- Model: [`step1/step1_averaged.slx`](step1/step1_averaged.slx) (MATLAB R2023b, Simscape Electrical).
- Circuit: a 400 V DC link on side 1 and a 200 V battery on side 2 of a nonisolated Bidirectional DC-DC Converter with averaged switches, L = 1 mH. Positive current charges the battery.
- Current loop: PI with Kp = 0.031 A⁻¹ and Ki = 39.5 A⁻¹s⁻¹ (designed for a 2 kHz crossover), output limited to ±0.5 with clamping anti-windup, plus a 0.5 duty feedforward (V_bat / V_dc). A first-order lag with a 25 µs time constant stands in for the PWM delay.
- Test: the current reference steps from +10 A (charging) to -10 A (discharging) at 1 ms. The current undershoots to about -11 A and settles within about 2.5 ms. The dip at start-up comes from the lag starting at zero.

![Step 1 current step test](step1/step1_step_test.png)

Credit: the Average Modulator and Gate Driver subsystems come from the MATLAB File Exchange model "Bidirectional converter average model" (version 1.0.0).
