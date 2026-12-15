% step3_power_sweep.m
% Power through the DAB for several phase shifts, from the model step3_dab.slx
% and from the single-phase-shift equation
%   P = Vbat*(Vdc/n)*phi*(pi - |phi|) / (2*pi^2*fsw*L)
% Positive phi: the battery bridge lags, power flows into the battery (charging).
% Negative phi: the battery bridge leads, power flows out of the battery (discharging).
% Run it with MATLAB's current folder set to the folder that holds step3_dab.slx.

mdl  = 'step3_dab';
load_system(mdl);

Vbat = 48;        % battery voltage (V)
Vdc  = 400;       % DC-link voltage (V)
n    = 8;         % transformer winding ratio (400 V side : 48 V side)
L    = 1.1e-6;    % series inductance on the battery side (H)
Tsw  = 20e-6;     % switching period (s), 50 kHz
fsw  = 1/Tsw;

phi_deg = [-90 -60 -30 -15 0 15 30 60 90];   % phase shifts to test (degrees)
Imodel  = zeros(size(phi_deg));
Iform   = zeros(size(phi_deg));

for k = 1:numel(phi_deg)
    % a negative angle is the same as a delay of (360 + angle) degrees
    delay = mod(phi_deg(k), 360) / 360 * Tsw;
    set_param([mdl '/Pulse Generator1'], 'PhaseDelay', num2str(delay, 12));

    out = sim(mdl, 'StopTime', '3e-3');
    t = out.ibat.Time;
    i = out.ibat.Data(:);

    % time average over the last 1 ms (50 switching periods), after the start-up offset has died out
    keep = t >= 2e-3;
    tk = t(keep);  ik = i(keep);
    Imodel(k) = trapz(tk, ik) / (tk(end) - tk(1));

    phi = phi_deg(k) * pi/180;
    Iform(k) = Vbat*(Vdc/n)*phi*(pi - abs(phi)) / (2*pi^2*fsw*L) / Vbat;

    fprintf('phi = %4d deg: model %7.1f A (%6.2f kW), equation %7.1f A (%6.2f kW)\n', ...
        phi_deg(k), Imodel(k), Vbat*Imodel(k)/1e3, Iform(k), Vbat*Iform(k)/1e3);
end

% put the model back as it was (30 degrees)
set_param([mdl '/Pulse Generator1'], 'PhaseDelay', '20e-6*30/360');

Pmodel_kW = Vbat*Imodel(:)/1e3;
Pform_kW  = Vbat*Iform(:)/1e3;
tbl = table(phi_deg(:), Imodel(:), Iform(:), Pmodel_kW, Pform_kW, ...
    'VariableNames', {'phi_deg','I_model_A','I_equation_A','P_model_kW','P_equation_kW'});
disp(tbl)
writetable(tbl, 'step3_power_sweep.csv');

% figure: equation as a line, model as circles
phi_fine = linspace(-90, 90, 181);
pf = phi_fine * pi/180;
Pf = Vbat*(Vdc/n) .* pf .* (pi - abs(pf)) / (2*pi^2*fsw*L);
figure;
plot(phi_fine, Pf/1e3, 'LineWidth', 1.5); hold on;
plot(phi_deg, Pmodel_kW, 'o', 'MarkerSize', 8, 'LineWidth', 1.5);
grid on;
xlabel('Phase shift \phi (degrees)');
ylabel('Power into the battery (kW)');
title('Step 3: DAB power vs phase shift (400 V : 48 V, 8:1, 50 kHz, 1.1 \muH)');
legend('Equation', 'Model', 'Location', 'northwest');
exportgraphics(gcf, 'step3_power_vs_phase.png', 'Resolution', 150);
