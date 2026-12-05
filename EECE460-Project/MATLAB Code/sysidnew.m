%% EECE 460 - System identification at the new (looser) belt tension
%  Put this script in the same folder as the sysid_*.mat files and run it.
%  Each file holds ScopeData2 (cart position, m), ScopeData3 (theta, deg)
%  and ScopeData4 (motor command, %), all sampled at Ts = 0.01 s.
clear; clc; close all
Ts = 0.01;

%% 1) Breakaway (static dead zone) from the 5 %/s ramps
%  Breakaway = command at which the cart speed first exceeds 2 cm/s.
%  ramp_pos_2 and ramp_pos_3 jumped straight to a non-zero command,
%  so only pos_1 and the three negative ramps are fully valid.
rampFiles = {'sysid_ramp_pos_1','sysid_ramp_neg_1','sysid_ramp_neg_2','sysid_ramp_neg_3'};
fprintf('--- Breakaway from ramps ---\n')
for k = 1:numel(rampFiles)
    [t,x,~,u] = loadRun(rampFiles{k});
    v = movmean(gradient(x,Ts),15);      % base MATLAB smoothing (no toolbox needed)
    i = find(abs(v) > 0.02, 1);
    fprintf('%-18s breakaway at u = %6.1f %%\n', rampFiles{k}, u(i));
end

%% 2) Steady speed vs command from the step pulses
stepCmd = [40 50 60 70 85 100 -40 -50 -60 -70 -85 -100];
vss = zeros(size(stepCmd));
for k = 1:numel(stepCmd)
    if stepCmd(k) > 0, f = sprintf('sysid_step_p%d',stepCmd(k));
    else,              f = sprintf('sysid_step_n%d',-stepCmd(k)); end
    [t,x,~,u] = loadRun(f);
    on  = find(abs(u - stepCmd(k)) < 0.5);
    t0  = t(on(1)); t1 = t(on(end));
    m   = t > t0+0.4 & t < t1-0.05 & abs(x) < 0.45;   % settled part, before the end stop
    p   = polyfit(t(m), x(m), 1);
    vss(k) = p(1);
end
% Linear fit v = K(|u| - dz) over the 40-70 % range (85/100 % start to saturate)
fprintf('\n--- Steady-speed fit (40-70 %%) ---\n')
for sgn = [1 -1]
    idx = sign(stepCmd) == sgn & abs(stepCmd) <= 70;
    p = polyfit(abs(stepCmd(idx)), abs(vss(idx)), 1);
    fprintf('dir %+d : K = %.5f m/s per %%,  dz = %.1f %%\n', sgn, p(1), -p(2)/p(1));
end
figure; plot(stepCmd, vss, 'ko', 'MarkerFaceColor','k'); grid on
xlabel('command u (%)'); ylabel('steady cart speed (m/s)'); title('Steady speed vs command')

%% 3) Nonlinear fit of K, dz+, dz-, tau (delay fixed at one sample)
%  Model:  tau*dv/dt + v = K*(u(t-Td) - dz*sign(v)),   stiction below breakaway
fitFiles = {'sysid_step_p40','sysid_step_p50','sysid_step_p60','sysid_step_p70', ...
            'sysid_step_n40','sysid_step_n50','sysid_step_n60','sysid_step_n70'};
D = cell(size(fitFiles));
for k = 1:numel(fitFiles)
    [t,x,~,u] = loadRun(fitFiles{k});
    x = x - x(1);
    iEnd = find(abs(x) >= 0.43, 1); if isempty(iEnd), iEnd = numel(t); end
    D{k} = struct('t',t(1:iEnd),'x',x(1:iEnd),'u',u(1:iEnd));
end
cost = @(p) sum(cellfun(@(d) sum((simCart(d.t,d.u,p,1)-d.x).^2), D));
p0   = [0.0092 12 13 0.10];
pHat = fminsearch(cost, p0, optimset('MaxFunEvals',4000,'MaxIter',4000));
fprintf('\n--- Nonlinear fit ---\nK = %.5f m/s/%%, dz+ = %.2f %%, dz- = %.2f %%, tau = %.4f s\n', pHat);

% Validation on the ramps (not used in the fit)
figure; hold on; grid on
for k = 1:numel(rampFiles)
    [t,x,~,u] = loadRun(rampFiles{k}); x = x - x(1);
    iEnd = find(abs(x) >= 0.43, 1); if isempty(iEnd), iEnd = numel(t); end
    t = t(1:iEnd); x = x(1:iEnd); u = u(1:iEnd);
    X = simCart(t,u,pHat,1);
    fit = 100*(1 - norm(X-x)/norm(x-mean(x)));
    plot(t,x,'LineWidth',2); plot(t,X,'--');
    fprintf('%-18s validation fit = %.1f %%\n', rampFiles{k}, fit);
end
xlabel('t (s)'); ylabel('x (m)'); title('Ramp validation: measured (solid) vs model (dashed)')

%% 4) Updated transfer functions
K   = pHat(1);  tau = pHat(4);
wp  = 7.00;  zp = 0.031;            % free swings after each step (9 runs)
G   = wp^2/9.81;                    % m_p*l/J_O, confirmed by forced swing (~5.0)
s   = tf('s');
Gx     = K/(s*(tau*s+1));                                    % X/U, for Objective 3
Gtheta = -K*G*s/((tau*s+1)*(s^2+2*zp*wp*s+wp^2));            % Theta/U
Gx.InputDelay = Ts; Gtheta.InputDelay = Ts;
Gx, Gtheta

%% 5) PD redesign with the same specs (s1 = -4 + j4), same deficiency-angle method
s1  = -4 + 4j;
L0  = -Gtheta; L0.InputDelay = 0;
phL = rad2deg(angle(evalfr(L0,s1)));
phi_c = -180 - phL; phi_c = mod(phi_c+180,360) - 180;
zc  = 4 + 4/tand(phi_c);  alpha = 1/zc;
Kc  = 1/abs((alpha*s1+1)*evalfr(L0,s1));
Kp  = Kc; Kd = Kc*alpha;
fprintf('\nDeficiency = %.2f deg, zc = %.2f\n', phi_c, zc);
fprintf('Kp = %.1f %%/rad (%.3f %%/deg),  Kd = %.2f %%s/rad (%.4f %%s/deg)\n', ...
        Kp, Kp*pi/180, Kd, Kd*pi/180);
CL = feedback(L0*(Kp+Kd*s), 1); disp(pole(minreal(CL)))

%% ---------- local functions ----------
function [t,x,th,u] = loadRun(name)
    % Finds the file even if it sits next to the script rather than in the
    % current folder, or has extra text around the name.
    here = fileparts(mfilename('fullpath'));
    hits = [dir(fullfile(pwd, '**', ['*' name '*.mat'])); dir(fullfile(here, '**', ['*' name '*.mat']))];   % includes subfolders
    if isempty(hits)
        error(['Could not find a .mat file matching "%s".\nCurrent folder: %s\n' ...
               'Put the sysid_*.mat files in that folder, or cd to the folder that has them.'], ...
               name, pwd);
    end
    S  = load(fullfile(hits(1).folder, hits(1).name));
    if ~isfield(S,'ScopeData2') || ~isfield(S,'ScopeData4')
        error('%s does not contain ScopeData2/ScopeData4 (has: %s)', hits(1).name, strjoin(fieldnames(S),', '));
    end
    % force everything to column vectors of the same length
    % (a row/column mix makes the logical masks N-by-N and breaks indexing)
    t  = double(S.ScopeData2.time(:));
    x  = double(S.ScopeData2.signals.values(:));
    th = double(S.ScopeData3.signals.values(:));
    u  = double(S.ScopeData4.signals.values(:));
    n  = min([numel(t) numel(x) numel(th) numel(u)]);
    t = t(1:n); x = x(1:n); th = th(1:n); u = u(1:n);
end

function X = simCart(t,u,p,dly)
    K = p(1); dzp = p(2); dzn = p(3); tau = p(4);
    usp = 18.5; usn = 23.5;               % breakaway from the ramps
    n = 10; dt = (t(2)-t(1))/n;
    ud = [zeros(dly,1); u(1:end-dly)];
    v = 0; x = 0; X = zeros(size(t));
    for k = 1:numel(t)
        uk = ud(k);
        if uk >= 0, us = usp; else, us = usn; end
        for j = 1:n
            if ~(v == 0 && abs(uk) < us)
                if v ~= 0, sg = sign(v); else, sg = sign(uk); end
                if sg > 0, fr = dzp; else, fr = dzn; end
                vn = v + (K*(uk - fr*sg) - v)/tau*dt;
                if v ~= 0 && sign(vn) ~= sign(v), vn = 0; end
                v = vn;
            end
            x = x + v*dt;
        end
        X(k) = x;
    end
end