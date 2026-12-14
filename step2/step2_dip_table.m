% step2_dip_table.m
% Lowest DC-link voltage after the grid cut, for 3 capacitors x 3 takeover delays,
% from the model step2_dclink.slx and from the energy formula sqrt(V0^2 - 2*P*td/C).
% Run it with MATLAB's current folder set to the folder that holds step2_dclink.slx.

mdl  = 'step2_dclink';
load_system(mdl);

P    = 3000;      % load power (W)
V0   = 400;       % DC-link voltage before the cut (V)
tcut = 0.02;      % grid cut time (s), set by Step1

C  = [0.5e-3 1e-3 2e-3];   % DC-link capacitance (F), columns
td = [1e-3 2e-3 5e-3];     % takeover delay after the cut (s), rows

Vsim  = zeros(3,3);
Vform = zeros(3,3);
for i = 1:3
    for j = 1:3
        set_param([mdl '/Capacitor'], 'c', num2str(C(j)));
        set_param([mdl '/Step2'], 'Time', num2str(tcut + td(i)));
        out = sim(mdl, 'StopTime', '0.06');
        t = out.vdc.Time;
        v = out.vdc.Data;
        Vsim(i,j)  = min(v(t > tcut));                 % lowest voltage after the cut
        Vform(i,j) = sqrt(V0^2 - 2*P*td(i)/C(j));     % energy formula
        fprintf('C = %.1f mF, td = %d ms: model %.1f V, formula %.1f V\n', ...
                C(j)*1e3, round(td(i)*1e3), Vsim(i,j), Vform(i,j));
    end
end

% put the model back as it was
set_param([mdl '/Capacitor'], 'c', '1e-3');
set_param([mdl '/Step2'], 'Time', '0.022');

rows = {'td = 1 ms'; 'td = 2 ms'; 'td = 5 ms'};
T = table(Vsim(:,1), Vform(:,1), Vsim(:,2), Vform(:,2), Vsim(:,3), Vform(:,3), ...
    'RowNames', rows, 'VariableNames', ...
    {'model_0p5mF','formula_0p5mF','model_1mF','formula_1mF','model_2mF','formula_2mF'});
disp(T)
writetable(T, 'step2_dip_table.csv', 'WriteRowNames', true);
