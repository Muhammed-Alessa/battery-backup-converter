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
