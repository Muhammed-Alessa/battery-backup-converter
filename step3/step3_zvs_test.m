% step3_zvs_test.m
% Step 3, part D: does the DAB keep soft switching (ZVS) through the
% charge-to-discharge phase jump?
% Runs step3_jump.slx twice, with the jump at 3.005 ms and at 3.000 ms, as in
% part C. At every switching moment of both bridges it reads the inductor
% current (the signal shown in Scope3) and marks the moment soft or hard:
%   400 V bridge turning on:      soft if the current is negative
%   400 V bridge turning off:     soft if the current is positive
%   battery bridge turning on:    soft if the current is positive
%   battery bridge turning off:   soft if the current is negative
% (the current is positive when it flows from the 400 V side to the battery
% side, the same sign as in part C).
% The model has ideal switches with no capacitance, so this checks only the
% direction of the current, the condition for zero-voltage switching.
% Saves step3_zvs_test.png, step3_zvs_summary.csv and step3_zvs_edges.csv.
% Run it with MATLAB's current folder set to the folder that holds step3_jump.slx.

mdl = 'step3_jump';
load_system(mdl);
stepBlk   = [mdl '/Step'];
stepTime0 = get_param(stepBlk, 'Time');     % put back at the end

% Log three signals: the inductor current (Scope3's input), the 400 V
% bridge's gate (Pulse Generator) and the battery bridge's gate (Switch8)
ph  = get_param([mdl '/Scope3'], 'PortHandles');
src = get_param(get_param(ph.Inport(1), 'Line'), 'SrcPortHandle');
set_param(src, 'DataLogging', 'on', 'DataLoggingNameMode', 'Custom', ...
          'DataLoggingName', 'iL');
pgHV = sprintf('%s/Pulse\nGenerator', mdl);
if getSimulinkBlockHandle(pgHV) < 0
    error('Block "Pulse Generator" (the 400 V bridge''s gate) not found in %s.', mdl);
end
ph = get_param(pgHV, 'PortHandles');
set_param(ph.Outport(1), 'DataLogging', 'on', 'DataLoggingNameMode', 'Custom', ...
          'DataLoggingName', 'gHV');
ph = get_param([mdl '/Switch8'], 'PortHandles');
set_param(ph.Outport(1), 'DataLogging', 'on', 'DataLoggingNameMode', 'Custom', ...
          'DataLoggingName', 'gBat');
set_param(mdl, 'SignalLogging', 'on', 'SignalLoggingName', 'logsout');

tJump  = [3.005e-3, 3.000e-3];   % jump times (s)
tStart = 2.9e-3;                 % check the edges from here to the end (4.5 ms)
summary = zeros(2, 12);
edgeTables = cell(2, 1);

figure('Color', 'w', 'Position', [100 100 950 680]);
for k = 1:2
    set_param(stepBlk, 'Time', num2str(tJump(k), 12));
    out = sim(mdl, 'StopTime', '4.5e-3');

    s  = out.logsout.get('iL').Values;
    tI = s.Time(:);  iL = squeeze(s.Data);  iL = iL(:);
    [tu, ia] = unique(tI);  iu = iL(ia);

    [tH, rH] = gateEdges(out.logsout.get('gHV').Values);
    [tB, rB] = gateEdges(out.logsout.get('gBat').Values);
    tE   = [tH; tB];
    rise = [rH; rB];
    isHV = [true(size(tH)); false(size(tB))];
    [tE, o] = sort(tE);  rise = rise(o);  isHV = isHV(o);
    keep = tE >= tStart;
    tE = tE(keep);  rise = rise(keep);  isHV = isHV(keep);

    iE = interp1(tu, iu, tE);          % inductor current at each switching moment
    soft = false(size(tE));
    soft( isHV &  rise) = iE( isHV &  rise) < 0;
    soft( isHV & ~rise) = iE( isHV & ~rise) > 0;
    soft(~isHV &  rise) = iE(~isHV &  rise) > 0;
    soft(~isHV & ~rise) = iE(~isHV & ~rise) < 0;

    before = tE < tJump(k) - 1e-12;
    after  = ~before;
    hard   = after & ~soft;
    nHard  = [sum(hard & isHV & rise), sum(hard & isHV & ~rise), ...
              sum(hard & ~isHV & rise), sum(hard & ~isHV & ~rise)];
    if any(hard)
        firstHard = min(tE(hard));  lastHard = max(tE(hard));
        worst = max(abs(iE(hard)));
    else
        firstHard = NaN;  lastHard = NaN;  worst = NaN;
    end
    check = mean(iE(before & isHV & rise));   % about -81 A if the signs are right

    summary(k, :) = [tJump(k)*1e3, sum(before), sum(before & ~soft), ...
                     sum(after), sum(hard), nHard, firstHard*1e3, lastHard*1e3, worst];

    fprintf(['%s:\n  before the jump: %d switching moments, %d hard\n' ...
             '  after the jump: %d switching moments, %d hard ' ...
             '(400 V bridge on %d, off %d; battery bridge on %d, off %d)\n' ...
             '  hard switching from %.4f to %.4f ms, largest wrong-way current %.1f A\n' ...
             '  check: current when the 400 V bridge turns on before the jump %.1f A (expected about -81 A)\n'], ...
            sprintf('Jump at %.3f ms', tJump(k)*1e3), sum(before), sum(before & ~soft), ...
            sum(after), sum(hard), nHard, firstHard*1e3, lastHard*1e3, worst, check);

    bridge = repmat({'battery'}, numel(tE), 1);  bridge(isHV) = {'400V'};
    turns  = repmat({'off'}, numel(tE), 1);      turns(rise)  = {'on'};
    edgeTables{k} = table(repmat(tJump(k)*1e3, numel(tE), 1), tE*1e3, ...
                bridge, turns, iE, soft, 'VariableNames', ...
                {'jump_ms', 'time_ms', 'bridge', 'turns', 'iL_A', 'soft'});

    subplot(2, 1, k);
    hL = plot(tI*1e3, iL, 'Color', [0 0.45 0.74]);
    hold on;
    hX = xline(tJump(k)*1e3, '--', 'Color', [0.85 0.33 0.10], 'LineWidth', 1.2);
    w  = tE >= 2.95e-3 & tE <= 3.55e-3;
    hS = plot(tE(w & soft)*1e3, iE(w & soft), 'o', 'MarkerSize', 3.5, ...
              'MarkerFaceColor', [0.13 0.55 0.13], 'MarkerEdgeColor', 'none');
    hH = plot(tE(w & ~soft)*1e3, iE(w & ~soft), 'x', 'MarkerSize', 8, ...
              'LineWidth', 1.6, 'Color', [0.80 0.10 0.10]);
    hold off;
    grid on;
    xlim([2.95 3.55]);  ylim([-100 250]);
    ylabel('Inductor current (A)');
    word = 'moments';
    if sum(hard) == 1, word = 'moment'; end
    title(sprintf('Jump at %.3f ms: %d hard-switched %s after the jump', ...
                  tJump(k)*1e3, sum(hard), word));
    legend([hL hX hS hH], {'Inductor current', 'Jump', 'Soft switching (ZVS)', ...
           'Hard switching'}, 'Location', 'northeast');
end
xlabel('Time (ms)');

set_param(stepBlk, 'Time', stepTime0);

T = array2table(summary, 'VariableNames', {'jump_ms', 'moments_before', ...
    'hard_before', 'moments_after', 'hard_after', 'hard_400V_on', 'hard_400V_off', ...
    'hard_battery_on', 'hard_battery_off', 'first_hard_ms', 'last_hard_ms', ...
    'worst_wrong_way_current_A'});
writetable(T, 'step3_zvs_summary.csv');
writetable(vertcat(edgeTables{:}), 'step3_zvs_edges.csv');
exportgraphics(gcf, 'step3_zvs_test.png', 'Resolution', 150);
disp(T);

function [tE, rise] = gateEdges(s)
    % times at which a logged gate signal crosses 0.5, and whether it rises
    t = s.Time(:);
    g = squeeze(s.Data);  g = g(:) >= 0.5;
    k = find(diff(g) ~= 0) + 1;
    tE   = t(k);
    rise = g(k);
end
