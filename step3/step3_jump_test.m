% step3_jump_test.m
% Step 3, part C: the charge-to-discharge phase jump in the DAB.
% Runs step3_jump.slx twice. In both runs the battery bridge's phase jumps
% from +30 deg (charging, Pulse Generator1) to -30 deg (discharging,
% Pulse Generator2) at the Step block's time:
%   run 1: at 3.005 ms, 90 deg after the 400 V bridge switches on
%   run 2: at 3.000 ms, exactly when the 400 V bridge switches on
% It plots the inductor current (the signal shown in Scope3) for both runs
% and saves step3_jump_test.png and step3_jump_test.csv.
% Run it with MATLAB's current folder set to the folder that holds step3_jump.slx.

mdl = 'step3_jump';
load_system(mdl);
stepBlk   = [mdl '/Step'];
stepTime0 = get_param(stepBlk, 'Time');     % put back at the end

% Log the inductor current: the signal that feeds Scope3
ph  = get_param([mdl '/Scope3'], 'PortHandles');
src = get_param(get_param(ph.Inport(1), 'Line'), 'SrcPortHandle');
set_param(src, 'DataLogging', 'on', 'DataLoggingNameMode', 'Custom', ...
          'DataLoggingName', 'iL');
set_param(mdl, 'SignalLogging', 'on', 'SignalLoggingName', 'logsout');

Tsw   = 20e-6;                    % switching period (s), 50 kHz
tJump = [3.005e-3, 3.000e-3];     % jump times (s)
name  = {'jump at 3.005 ms (90 deg after the 400 V bridge switches on)', ...
         'jump at 3.000 ms (exactly when the 400 V bridge switches on)'};
ttl   = {'Jump at 3.005 ms, 90^{\circ} after the 400 V bridge switches on', ...
         'Jump at 3.000 ms, exactly when the 400 V bridge switches on'};
res = zeros(2, 7);

figure('Color', 'w', 'Position', [100 100 900 650]);
for k = 1:2
    set_param(stepBlk, 'Time', num2str(tJump(k), 12));
    out = sim(mdl, 'StopTime', '4.5e-3');

    s  = out.logsout.get('iL').Values;
    t  = s.Time;          iL = s.Data(:);
    tb = out.ibat.Time;   ib = out.ibat.Data(:);

    w  = t >= tJump(k) & t <= tJump(k) + 2*Tsw;   % first two cycles after the jump
    pk = max(iL(w));
    tr = min(iL(w));
    c1 = swingCentre(t, iL, 3.02e-3, Tsw);        % DC offset in the cycle from 3.02 ms
    c2 = swingCentre(t, iL, 4.42e-3, Tsw);        % and in the cycle from 4.42 ms
    ibBefore = cycleMean(tb, ib, 3.000e-3 - Tsw, Tsw);  % battery current, last cycle before
    ibAfter  = cycleMean(tb, ib, 3.020e-3, Tsw);        % and first full cycle after
    res(k, :) = [tJump(k)*1e3, pk, tr, c1, c2, ibBefore, ibAfter];

    fprintf(['%s:\n  first two cycles after the jump: peak %.1f A, trough %.1f A\n' ...
             '  offset %.1f A at 3.02 ms, %.1f A at 4.42 ms\n' ...
             '  battery current %.1f A in the cycle before the jump, %.1f A in the first full cycle after\n'], ...
            name{k}, pk, tr, c1, c2, ibBefore, ibAfter);

    subplot(2, 1, k);
    plot(t*1e3, iL, 'Color', [0 0.45 0.74]);
    hold on;
    xline(tJump(k)*1e3, '--', 'Color', [0.85 0.33 0.10], 'LineWidth', 1.2);
    hold off;
    grid on;
    xlim([0 4.5]);  ylim([-100 250]);
    ylabel('Inductor current (A)');
    title(ttl{k});
end
xlabel('Time (ms)');

set_param(stepBlk, 'Time', stepTime0);

T = array2table(res, 'VariableNames', {'jump_ms', 'peak_A', 'trough_A', ...
    'offset_3p02ms_A', 'offset_4p42ms_A', 'ibat_before_A', 'ibat_after_A'});
writetable(T, 'step3_jump_test.csv');
exportgraphics(gcf, 'step3_jump_test.png', 'Resolution', 150);
disp(T);

function c = swingCentre(t, x, a, T)
    % centre of the swing (max + min)/2 over one switching period from time a
    w = t >= a & t <= a + T;
    c = (max(x(w)) + min(x(w))) / 2;
end

function m = cycleMean(t, x, a, T)
    % time average over one switching period from time a
    w  = t >= a & t <= a + T;
    tw = t(w);
    m  = trapz(tw, x(w)) / (tw(end) - tw(1));
end
