% step4_sweep.m
% Step 4: the DC link with a 100 Hz pulsating 3 kW load, sweeping the capacitance.
% The grid is lost at 20 ms and the battery converter takes over td later, in two ways:
%   average:       the battery gives the load's average power (3 kW, 15 A)
%   instantaneous: the battery gives the load's instantaneous power (0 to 6 kW at 100 Hz)
% Each case is run at its worst instant of grid loss (average: the load power at its mean
% and rising; instantaneous: the gap centred on the load's peak). The lowest DC-link
% voltage is compared with the energy model sqrt(V0^2 - 2E/C), where the energy taken from
% the capacitor is E = P*td + P/w (average) or E = P*td + (P/w)*sin(w*td) (instantaneous).
% Builds step4_pulsating.slx first if it is missing (step4_build.m).
% Saves step4_sweep.csv and step4_sweep.png.
% Run it with MATLAB's current folder set to the folder that holds the models.

mdl = 'step4_pulsating';
if ~exist([mdl '.slx'], 'file'), step4_build; end
load_system(mdl);

P = 3000;  V0 = 400;  Vbat = 200;  w = 2*pi*50;  tLoss = 0.02;  fc = 10;
C  = [0.25 0.5 1 2]*1e-3;      % DC-link capacitance (F)
td = [0.5 1 2]*1e-3;           % takeover delay after the grid loss (s)
modeName = {'average', 'instantaneous'};
floorV = 360;                  % lowest DC-link voltage the inverter may see (V)

res = zeros(0, 7);
KT = cell(1, 2);  KV = cell(1, 2);  KTi = cell(1, 2);  KI = cell(1, 2);
for m = 1:2
    for i = 1:numel(td)
        for j = 1:numel(C)
            if m == 1
                ph = 0;  ampFF = 0;
            else
                ph = pi/2 - w*td(i);  ampFF = P;
            end
            set_param([mdl '/Load power'], 'Phase', num2str(ph, 12));
            set_param([mdl '/Feedforward power'], 'Phase', num2str(ph, 12), ...
                      'Amplitude', num2str(ampFF));
            set_param([mdl '/Capacitor'], 'c', num2str(C(j)));
            Kp = 2*pi*fc*C(j)*V0/Vbat;  Ki = Kp*2*pi*fc/10;
            set_param([mdl '/PID Controller'], 'P', num2str(Kp, 6), 'I', num2str(Ki, 6));
            set_param([mdl '/Step2'], 'Time', num2str(tLoss + td(i), 12));

            out = sim(mdl);
            t  = out.vdc.Time;  v = squeeze(out.vdc.Data);
            s  = out.logsout.get('ibat').Values;
            ti = s.Time;  ib = squeeze(s.Data);

            vmin = min(v(t > tLoss));
            if m == 1
                E = P*td(i) + P/w;
            else
                E = P*td(i) + (P/w)*sin(w*td(i));
            end
            x = V0^2 - 2*E/C(j);
            vf = NaN;
            if x > 0, vf = sqrt(x); end
            peakDis = max(-ib(ti > tLoss));               % largest battery discharge current
            late    = t >= 0.045;
            ripple  = max(v(late)) - min(v(late));        % DC-link swing 25 to 40 ms after the loss
            res(end+1, :) = [m, td(i)*1e3, C(j)*1e3, vmin, vf, peakDis, ripple]; %#ok<AGROW>
            fprintf('%-13s td = %.1f ms, C = %.2f mF: lowest %.1f V (energy model %.1f V), peak battery discharge %.1f A\n', ...
                    modeName{m}, td(i)*1e3, C(j)*1e3, vmin, vf, peakDis);
            if i == 1 && j == 1                           % traces for 0.25 mF and 0.5 ms
                KT{m} = t;  KV{m} = v;  KTi{m} = ti;  KI{m} = ib;
            end
        end
    end
end

% put the model back as it was built
set_param([mdl '/Load power'], 'Phase', '0');
set_param([mdl '/Feedforward power'], 'Phase', '0', 'Amplitude', '0');
set_param([mdl '/Capacitor'], 'c', '1e-3');
set_param([mdl '/PID Controller'], 'P', '0.1257', 'I', '0.79');
set_param([mdl '/Step2'], 'Time', '0.022');

T = table(modeName(res(:,1))', res(:,2), res(:,3), res(:,4), res(:,5), res(:,6), res(:,7), ...
    'VariableNames', {'battery_gives', 'td_ms', 'C_mF', 'lowest_V', 'energy_model_V', ...
    'peak_battery_discharge_A', 'swing_after_25ms_V'});
writetable(T, 'step4_sweep.csv');
disp(T);

fprintf('\nSmallest tested capacitor that keeps the DC link at or above %d V:\n', floorV);
for m = 1:2
    for i = 1:numel(td)
        r = res(res(:,1) == m & res(:,2) == td(i)*1e3, :);
        ok = r(r(:,4) >= floorV, 3);
        if isempty(ok)
            fprintf('  %-13s td = %.1f ms: none of the tested values\n', modeName{m}, td(i)*1e3);
        else
            fprintf('  %-13s td = %.1f ms: %.2f mF\n', modeName{m}, td(i)*1e3, min(ok));
        end
    end
end

% Figure
col = [0 0.45 0.74; 0.85 0.33 0.10; 0.47 0.67 0.19];
figure('Color', 'w', 'Position', [100 60 950 900]);

subplot(3, 1, 1);
plot(KT{1}*1e3, KV{1}, '--', 'Color', [0.5 0.5 0.5], 'LineWidth', 1.2);  hold on;
plot(KT{2}*1e3, KV{2}, '-', 'Color', col(1, :), 'LineWidth', 1.4);
yline(floorV, ':', sprintf('%d V', floorV));
xline(tLoss*1e3, '--', 'grid lost');
hold off;  grid on;  xlim([15 60]);
ylabel('DC-link voltage (V)');
title('C = 0.25 mF, battery takes over 0.5 ms after the grid is lost');
legend({'battery gives the average power', 'battery gives the instantaneous power'}, ...
       'Location', 'southeast');

subplot(3, 1, 2);
plot(KTi{1}*1e3, -KI{1}, '--', 'Color', [0.5 0.5 0.5], 'LineWidth', 1.2);  hold on;
plot(KTi{2}*1e3, -KI{2}, '-', 'Color', col(1, :), 'LineWidth', 1.4);
xline(tLoss*1e3, '--', 'grid lost');
hold off;  grid on;  xlim([15 60]);
ylabel('Battery discharge current (A)');
xlabel('Time (ms)');
legend({'average', 'instantaneous'}, 'Location', 'northwest');

subplot(3, 1, 3);
hold on;
h = gobjects(0);  lbl = {};
for i = 1:numel(td)
    rB = res(res(:,1) == 2 & res(:,2) == td(i)*1e3, :);
    rA = res(res(:,1) == 1 & res(:,2) == td(i)*1e3, :);
    h(end+1) = plot(rB(:,3), rB(:,4), '-o', 'Color', col(i, :), 'LineWidth', 1.4, ...
                    'MarkerFaceColor', col(i, :)); %#ok<SAGROW>
    lbl{end+1} = sprintf('instantaneous, takeover %.1f ms', td(i)*1e3); %#ok<SAGROW>
    h(end+1) = plot(rA(:,3), rA(:,4), '--s', 'Color', col(i, :), 'LineWidth', 1.0); %#ok<SAGROW>
    lbl{end+1} = sprintf('average, takeover %.1f ms', td(i)*1e3); %#ok<SAGROW>
end
yline(floorV, ':', sprintf('%d V', floorV));
hold off;  grid on;
set(gca, 'XScale', 'log', 'XTick', C*1e3);
xlim([0.2 2.5]);
xlabel('DC-link capacitance (mF)');
ylabel('Lowest DC-link voltage (V)');
title('Lowest DC-link voltage after the grid is lost, at the worst instant');
legend(h, lbl, 'Location', 'southeast', 'NumColumns', 2);

exportgraphics(gcf, 'step4_sweep.png', 'Resolution', 150);
