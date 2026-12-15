% step5_test.m
% Runs the step 5 model (step5_dab_dclink.slx) for two takeovers and reports
% the lowest DC-link voltage and the DAB inductor current.
%   jump : the battery bridge's phase shift jumps to its new value at 3 ms
%   ramp : the takeover signal rises from 0 to 1 in 0.05 ms (Takeover ramp block)
% The grid is lost at 2.5 ms and the battery takes over at 3 ms (0.5 ms later).
% Writes step5_summary.csv and step5_test.png next to this script.

mdl  = 'step5_dab_dclink';
here = fileparts(mfilename('fullpath'));
load_system(fullfile(here, [mdl '.slx']));
tk = [mdl '/Takeover'];             % Ramp block, followed by a 0-to-1 Saturation

name   = {'jump'; 'ramp'};
slope  = {'1e9'; '2e4'};           % slope of the takeover ramp (1/s): 1 ns or 0.05 ms
pred   = [367.8 374 367.8; 366.7 211 366.5];  % prediction (C model): lowest vdc in 2.5-5.5 ms (V),
                                               % peak |iL| (A), vdc at 12.5 ms (V)
T      = 20e-6;                    % switching period (s)
t_loss = 2.5e-3;  t_on = 3e-3;  t_end = 12.5e-3;

vmin = zeros(2,1); tmin = vmin; vend = vmin; ipk = vmin; offpk = vmin; off05 = vmin;
R = cell(2,1);
for k = 1:2
    in = Simulink.SimulationInput(mdl);
    in = in.setBlockParameter(tk, 'slope', slope{k});
    in = in.setModelParameter('StopTime', num2str(t_end));
    out = sim(in);

    tv = out.vdc.Time;  v = squeeze(out.vdc.Data);
    ti = out.iL.Time;   i = squeeze(out.iL.Data);

    % lowest DC-link voltage in the 3 ms after the grid is lost, and the voltage at the end
    m = tv >= t_loss & tv <= t_loss + 3e-3;
    [vmin(k), j] = min(v(m));  tvm = tv(m);  tmin(k) = tvm(j);
    vend(k) = v(end);

    % peak inductor current in the first 1 ms after the takeover
    w = ti >= t_on & ti <= t_on + 1e-3;
    ipk(k) = max(abs(i(w)));

    % DC offset of iL: its mean over each switching period
    [tu, iu] = unique(ti, 'last');
    tg = (t_on - 5*T) : T/2000 : (t_end - T);
    ig = interp1(tu, i(iu), tg);
    np = floor(numel(tg) / 2000);
    off  = mean(reshape(ig(1:np*2000), 2000, np), 1);
    toff = tg(1) + ((1:np) - 0.5) * T;
    a = toff > t_on;
    offpk(k) = max(abs(off(a)));
    off05(k) = abs(interp1(toff, off, t_on + 0.5e-3));

    R{k} = struct('tv', tv, 'v', v, 'ti', ti, 'i', i, 'toff', toff, 'off', off);
end

S = table(name, round(vmin,1), round(tmin*1e3,3), pred(:,1), round(vend,1), pred(:,3), ...
          round(ipk,1), pred(:,2), round(offpk,1), round(off05,2), 'VariableNames', ...
          {'takeover', 'vdc_min_V', 't_vdc_min_ms', 'pred_vdc_min_V', 'vdc_end_V', ...
           'pred_vdc_end_V', 'iL_peak_A', 'pred_iL_peak_A', 'iL_offset_peak_A', ...
           'iL_offset_at_3p5ms_A'});
writetable(S, fullfile(here, 'step5_summary.csv'));
disp(S)

% figure: DC link, inductor current at the takeover, DC offset of iL
close(findall(0, 'Type', 'figure', 'Name', 'step5_test'));
f = figure('Name', 'step5_test', 'Color', 'w', 'Position', [100 60 900 900]);
c = [0 0.447 0.741; 0.85 0.325 0.098];

subplot(3,1,1); hold on; box on; grid on;
for k = 1:2
    plot(R{k}.tv*1e3, R{k}.v, 'Color', c(k,:), 'DisplayName', name{k});
end
xline(t_loss*1e3, '--k', 'grid lost', 'HandleVisibility', 'off');
xline(t_on*1e3, ':k', 'takeover', 'HandleVisibility', 'off');
xlim([0 t_end*1e3]);
xlabel('time (ms)'); ylabel('DC link (V)');
title('0.25 mF DC link, battery takes over 0.5 ms after the grid is lost');
legend('Location', 'southwest');

subplot(3,1,2); hold on; box on; grid on;
for k = 1:2
    plot(R{k}.ti*1e3, R{k}.i, 'Color', c(k,:));
end
xlim([2.96 3.30]);
xlabel('time (ms)'); ylabel('inductor current (A)');
title('DAB inductor current at the takeover');

subplot(3,1,3); hold on; box on; grid on;
for k = 1:2
    plot(R{k}.toff*1e3, R{k}.off, '.-', 'Color', c(k,:));
end
xlim([2.9 5]);
xlabel('time (ms)'); ylabel('mean of i_L per period (A)');
title('DC offset of the inductor current');

exportgraphics(f, fullfile(here, 'step5_test.png'), 'Resolution', 150);
