/* Prediction for step 5 (15 Dec 2026): the step 3 DAB (48 V battery, 1:8 transformer, inductor L on the
   battery side, 50 kHz single phase shift, 2 x 1 mOhm switches each side) feeding a 400 V DC link of
   capacitance C with a 3 kW load pulsating at 100 Hz, p(t) = 3000 + 3000 sin(2 pi 100 t + ph). The grid
   (400 V through 0.01 Ohm) is lost at 2.5 ms; td later the battery bridge's phase is set each instant
   so that the DAB delivers the load's instantaneous power, from P = K phi (pi - |phi|) with
   K = 48 (Vdc/8) / (2 pi^2 f L) and the measured Vdc; the takeover gate can ramp from 0 to 1 over Tr.
   Load phase ph = -100 pi td puts the gap on the load's peak (the worst case).
   Build: gcc -O3 -o step5_dab_dclink_predict step5_dab_dclink_predict.c -lm
   Run:   ./step5_dab_dclink_predict C td L Tr                                            */
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
int main(int argc, char **argv) {
    double C = atof(argv[1]), td = atof(argv[2]), L = atof(argv[3]), Tr = atof(argv[4]);
    double fsw = 50e3, T = 1 / fsw, Vb = 48, n = 8, R = 2e-3 + 2e-3 / 64, P0 = 3000;
    double tl = 2.5e-3, tend = 12.5e-3, ph = -100 * M_PI * td, Rg = 0.01;
    double dt = 5e-9, iL = 0, V = 400, vmin = 400, tmin = 0, ipk = 0;
    long N = (long)(tend / dt);
    for (long k = 0; k < N; k++) {
        double t = k * dt;
        double p = P0 + P0 * sin(2 * M_PI * 100 * t + ph);
        double on = Tr > 0 ? (t - (tl + td)) / Tr : (t >= tl + td ? 1 : 0);
        if (on < 0) on = 0;
        if (on > 1) on = 1;
        double K = Vb * (V / n) / (2 * M_PI * M_PI * fsw * L);
        double P = -on * p;                                   /* into the battery: negative = discharge */
        double x = M_PI * M_PI - 4 * fabs(P) / K;
        if (x < 0) x = 0;
        double phi = (P > 0 ? 1 : (P < 0 ? -1 : 0)) * (M_PI - sqrt(x)) / 2;
        double saw = fmod(t, T) / T;
        double s1 = saw < 0.5 ? 1 : -1;
        double s2 = fmod(saw - phi / (2 * M_PI) + 10.0, 1.0) < 0.5 ? 1 : -1;
        iL += (s1 * V / n - s2 * Vb - R * iL) / L * dt;       /* positive from the 400 V side to the battery */
        double ig = t < tl ? (400 - V) / Rg : 0;
        V += (ig - p / (V > 100 ? V : 100) - s1 * iL / n) / C * dt;
        if (t > tl && t < tl + 3e-3 && V < vmin) { vmin = V; tmin = t; }
        if (t > tl + td && fabs(iL) > ipk) ipk = fabs(iL);
    }
    printf("C = %.2f mF, td = %.2f ms, L = %.2f uH, ramp %.3f ms: lowest DC link %.1f V at %.3f ms, "
           "peak inductor current after the takeover %.1f A, DC link at %.1f ms %.1f V\n",
           C * 1e3, td * 1e3, L * 1e6, Tr * 1e3, vmin, tmin * 1e3, ipk, tend * 1e3, V);
    return 0;
}
