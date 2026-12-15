% step4_build.m
% Step 4: builds step4_pulsating.slx from step2_dclink.slx (step2_dclink.slx is not changed).
% Three changes to the step 2 model:
%   1. The load: 3 kW pulsating at 100 Hz, p(t) = 3000 + 3000*sin(2*pi*100*t + phase),
%      as a single-phase inverter draws from its DC link (block "Load power", replaces Constant1).
%   2. A battery-current feedforward from the takeover on: -p_ff(t)/200 added to the voltage
%      loop's output (blocks "Feedforward power", "Gate feedforward", "Per battery volt",
%      "Add feedforward"). With Amplitude 0 the battery gives the average power (3 kW);
%      with Amplitude 3000 it gives the load's instantaneous power.
%   3. A slow voltage loop (10 Hz at 1 mF instead of 200 Hz), so that it refills the DC link
%      after the dip without chasing the 100 Hz ripple.
% It also logs the battery current (as ibat) and sets the run to 60 ms.
% Run it with MATLAB's current folder set to the folder that holds step2_dclink.slx.

src = 'step2_dclink';
mdl = 'step4_pulsating';
if bdIsLoaded(mdl), close_system(mdl, 0); end
load_system(src);
save_system(src, mdl);          % the model in memory is now step4_pulsating
load_system(mdl);

% 1. The load: 3 kW pulsating at 100 Hz
posC = get_param([mdl '/Constant1'], 'Position');
delete_line(mdl, 'Constant1/1', 'Divide/1');
delete_block([mdl '/Constant1']);
add_block('simulink/Sources/Sine Wave', [mdl '/Load power'], ...
    'Position', posC + [-15 -5 15 5], 'Amplitude', '3000', 'Bias', '3000', ...
    'Frequency', '2*pi*100', 'Phase', '0');
add_line(mdl, 'Load power/1', 'Divide/1', 'autorouting', 'on');

% 2. Battery-current feedforward, switched on with the takeover (Step2)
delete_line(mdl, 'PID Controller/1', 'Subtract/1');
add_block('simulink/Math Operations/Sum', [mdl '/Add feedforward'], ...
    'Inputs', '++', 'Position', [900 418 925 442]);
add_block('simulink/Sources/Sine Wave', [mdl '/Feedforward power'], ...
    'Position', [640 600 680 640], 'Amplitude', '0', 'Bias', '3000', ...
    'Frequency', '2*pi*100', 'Phase', '0');
add_block('simulink/Math Operations/Product', [mdl '/Gate feedforward'], ...
    'Inputs', '**', 'Position', [740 605 770 635]);
add_block('simulink/Math Operations/Gain', [mdl '/Per battery volt'], ...
    'Gain', '-1/200', 'Position', [810 605 850 635]);
add_line(mdl, 'Feedforward power/1', 'Gate feedforward/1', 'autorouting', 'on');
add_line(mdl, 'Step2/1', 'Gate feedforward/2', 'autorouting', 'on');
add_line(mdl, 'Gate feedforward/1', 'Per battery volt/1', 'autorouting', 'on');
add_line(mdl, 'PID Controller/1', 'Add feedforward/1', 'autorouting', 'on');
add_line(mdl, 'Per battery volt/1', 'Add feedforward/2', 'autorouting', 'on');
add_line(mdl, 'Add feedforward/1', 'Subtract/1', 'autorouting', 'on');

% 3. Slow voltage loop: crossover 10 Hz at 1 mF, Kp = 2*pi*10*C*400/200, Ki = Kp*2*pi*10/10
set_param([mdl '/PID Controller'], 'P', '0.1257', 'I', '0.79');

% Log the battery current (positive = charging) and run 60 ms
ph = get_param(sprintf('%s/PS-Simulink\nConverter', mdl), 'PortHandles');
set_param(ph.Outport(1), 'DataLogging', 'on', 'DataLoggingNameMode', 'Custom', ...
          'DataLoggingName', 'ibat');
set_param(mdl, 'SignalLogging', 'on', 'SignalLoggingName', 'logsout', 'StopTime', '0.06');

save_system(mdl);
fprintf('Built %s.slx from %s.slx.\n', mdl, src);
