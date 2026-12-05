%% sysid_gantry.m  -  EECE 460 gantry, Objective 1 system identification
%
% Model (pendulum locked):
%     X(s)/U(s) = Ku / ( s (tau*s + 1) )     u = duty cycle [%], x = cart position [m]
% plus a dead zone u0 from Coulomb friction: only |u| > u0 moves the cart,
%     steady speed  vss = Ku * (u - u0*sign(u)).
%
% DATA: one .mat file per run in the current folder, each holding
%     t  [s]  sample times          (column vector)
%     u  [%]  duty cycle commanded  (column vector, logged AFTER any saturation/safety switch)
%     x  [m]  cart position         (column vector, already converted from encoder counts)
%   Files named run_*.mat are used for fitting, val_*.mat only for validation.
%   Example after a Simulink run with To Workspace blocks (Timeseries) u_log and x_log:
%     t = out.x_log.Time; x = out.x_log.Data; u = out.u_log.Data;
%     save run_A30_1.mat t u x
%
% Each pulse (stretch of constant nonzero u) is fitted in POSITION, which avoids
% differentiating quantized encoder data:
%     x(t) = x0 + vss*t + (v0 - vss)*tau*(1 - exp(-t/tau))
% Ku and u0 then come from a straight-line fit of vss against u.

clear; clc; close all;

%% ---------------- Settings ----------------------------------------------
fitFiles = dir('run_*.mat');
valFiles = dir('val_*.mat');
minPulse = 0.08;    % [s] ignore pulses shorter than this
preWin   = 0.05;    % [s] window before a pulse used to estimate the starting speed
tauMinU  = 45;      % [%] pulses with |u| below this are left out of tau (too close to the dead zone)

% Appendix 1
mc = 0.162;  mp = 0.085;  r = 6.366e-3;  N = 6.3;

% Fill in when known (leave NaN to skip that part)
Vsup = NaN;    % [V]       voltage across the motor at 100 % duty (supply minus driver drop)
Rm   = NaN;    % [ohm]     armature resistance
Kt   = NaN;    % [N m/A]   torque constant (catalog estimate ~0.011)
Km   = Kt;     % [V s/rad] back-EMF constant, equal to Kt in SI units

if isempty(fitFiles)
    error('No run_*.mat files found in %s', pwd);
end

%% ---------------- Fit every pulse in every run --------------------------
Fname = {}; Upct = []; Vss = []; Tau = []; Rms = []; Dur = [];

for f = 1:numel(fitFiles)
    [t, u, x] = load_run(fitFiles(f));
    segs = find_pulses(t, u, minPulse);
    if isempty(segs)
        warning('%s: no pulses found.', fitFiles(f).name);
        continue;
    end

    figure('Name', fitFiles(f).name);
    plot(t, x*1e3, 'k'); hold on; grid on;
    xlabel('t [s]'); ylabel('x [mm]');
    title(fitFiles(f).name, 'Interpreter', 'none');

    for k = 1:size(segs, 1)
        i0 = segs(k,1);  i1 = segs(k,2);
        v0 = start_speed(t, x, i0, preWin);
        ts = t(i0:i1) - t(i0);
        [vss, tau, rmsErr, xfit] = fit_pulse(ts, x(i0:i1), v0);
        plot(t(i0:i1), xfit*1e3, 'r--', 'LineWidth', 1.5);

        Fname{end+1,1} = fitFiles(f).name;   %#ok<SAGROW>
        Upct(end+1,1)  = u(i0);              %#ok<SAGROW>
        Vss(end+1,1)   = vss;                %#ok<SAGROW>
        Tau(end+1,1)   = tau;                %#ok<SAGROW>
        Rms(end+1,1)   = rmsErr;             %#ok<SAGROW>
        Dur(end+1,1)   = ts(end);            %#ok<SAGROW>

        if ts(end) < 5*tau
            warning('%s, u = %g%%: pulse lasts only %.1f tau, steady speed may not be reached.', ...
                    fitFiles(f).name, u(i0), ts(end)/tau);
        end
    end
    legend('measured', 'fit', 'Location', 'best');
end

results = table(Fname, Upct, Vss, Tau*1e3, Rms*1e3, Dur, ...
    'VariableNames', {'file', 'u_pct', 'vss_m_per_s', 'tau_ms', 'fit_rms_mm', 'pulse_s'});
disp(results);

%% ---------------- Gain Ku and dead zone u0 ------------------------------
if numel(unique(abs(Upct))) < 2
    error('Need pulses at two or more amplitudes to separate Ku from the dead zone.');
end
c      = [Upct, sign(Upct)] \ Vss;      % vss = Ku*u + c2*sign(u)
Ku     = c(1);
u0     = -c(2) / c(1);
useTau = abs(Upct) >= tauMinU;
if ~any(useTau), useTau = true(size(Tau)); end
tauHat = median(Tau(useTau));

fprintf('\n---- Identified model ----\n');
fprintf('Ku  = %.4g (m/s)/%%   (both directions pooled)\n', Ku);
fprintf('u0  = %.2f %%   (dead zone)\n', u0);
fprintf('tau = %.1f ms   (median of %d pulses with |u| >= %g %%, range %.1f to %.1f ms)\n', ...
        tauHat*1e3, nnz(useTau), tauMinU, min(Tau(useTau))*1e3, max(Tau(useTau))*1e3);

Ppool = [Ku u0; Ku u0];                 % rows: [Ku u0] for positive, negative direction
Pdir  = Ppool;
dirs  = {Upct > 0, 'positive'; Upct < 0, 'negative'};
for d = 1:2
    m = dirs{d,1};
    if numel(unique(Upct(m))) >= 2
        p = polyfit(Upct(m), Vss(m), 1);
        Pdir(d,:) = [p(1), abs(p(2)/p(1))];
        fprintf('  %s pulses only: Ku = %.4g, u0 = %.2f %%, median tau = %.1f ms\n', ...
                dirs{d,2}, p(1), abs(p(2)/p(1)), median(Tau(m & useTau))*1e3);
    end
end

fprintf('\nX(s)/U(s) = %.4g / ( s (%.4g s + 1) )   [u in %%, x in m]\n', Ku, tauHat);

figure('Name', 'Steady speed and time constant');
subplot(2,1,1);
plot(Upct, Vss, 'ko', 'MarkerFaceColor', 'k'); hold on; grid on;
ug = linspace(min([Upct; 0]), max([Upct; 0]), 400);
vg = Ku*(ug - u0*sign(ug));  vg(abs(ug) <= u0) = 0;
plot(ug, vg, 'r-', 'LineWidth', 1.5);
xlabel('u [%]'); ylabel('v_{ss} [m/s]');
title(sprintf('K_u = %.4g (m/s)/%%,  u_0 = %.1f %%', Ku, u0));
subplot(2,1,2);
plot(Upct, Tau*1e3, 'ko', 'MarkerFaceColor', 'k'); hold on; grid on;
yline(tauHat*1e3, 'r-', 'median');
xlabel('u [%]'); ylabel('\tau [ms]');

%% ---------------- Volts and physical parameters -------------------------
if ~isnan(Vsup)
    K = Ku * 100 / Vsup;
    fprintf('X(s)/V(s) = %.4g / ( s (%.4g s + 1) )   [v in V]\n', K, tauHat);
    if ~isnan(Rm) && ~isnan(Kt)
        gv    = N*Kt / (Rm*r);
        btot  = gv / K;
        meff  = tauHat * btot;
        Jrot  = (meff - mc - mp) * r^2 / N^2;
        bemf  = N^2*Kt*Km / (Rm*r^2);
        bfric = btot - bemf;
        fprintf('\n---- Physical breakdown ----\n');
        fprintf('g_v     = %.4g N/V\n', gv);
        fprintf('b_total = %.4g N s/m\n', btot);
        fprintf('   back-EMF   N^2 Kt Km/(Rm r^2) = %.4g N s/m\n', bemf);
        fprintf('   friction   b + b_rot N^2/r^2  = %.4g N s/m\n', bfric);
        fprintf('m_eff   = %.4g kg   (mc + mp = %.3f kg)\n', meff, mc + mp);
        fprintf('J_rot   = %.4g kg m^2\n', Jrot);
        if bfric < 0
            warning('Friction part is negative: Vsup, Rm or Kt is off (often Vsup, from the driver voltage drop).');
        end
        if Jrot < 0
            warning('m_eff < mc + mp: check tau, Rm and Kt.');
        end
    end
end

%% ---------------- Validation --------------------------------------------
% Every model uses the same identified Ku, u0 and tau. They differ only in
%   - where the dead zone acts: on the input ("input DZ") or as friction against
%     the cart's velocity ("Coulomb"), which matters when the cart reverses or coasts;
%   - whether one pooled gain or separate gains per direction are used ("asym").
% Position fit: an integrating model turns any small gain error into drift, so it
% is a harsh test on long runs. Velocity fit is not affected by accumulated drift.
models = {'input',   Ppool, 'input DZ, pooled';
          'input',   Pdir,  'input DZ, asym  ';
          'coulomb', Ppool, 'Coulomb,  pooled';
          'coulomb', Pdir,  'Coulomb,  asym  '};
fprintf('\n---- Validation ----\n');
for f = 1:numel(valFiles)
    [t, u, x] = load_run(valFiles(f));
    vm = gradient(x, t);
    XM = zeros(numel(t), size(models,1));
    fprintf('%s\n', valFiles(f).name);
    for m = 1:size(models,1)
        xm   = simulate_model(t, u, x(1), models{m,2}, tauHat, models{m,1});
        XM(:,m) = xm;
        vmod = gradient(xm, t);
        fitX = 100 * (1 - norm(x - xm) / norm(x - mean(x)));
        fitV = 100 * (1 - norm(vm - vmod) / norm(vm - mean(vm)));
        fprintf('   %s:  position fit %6.1f %%   velocity fit %6.1f %%   end drift %7.1f mm\n', ...
                models{m,3}, fitX, fitV, (x(end) - xm(end))*1e3);
    end
    figure('Name', valFiles(f).name);
    subplot(2,1,1);
    plot(t, x*1e3, 'k-', t, XM(:,2)*1e3, 'r--', t, XM(:,4)*1e3, 'b-.', 'LineWidth', 1.2);
    grid on; ylabel('x [mm]');
    legend('measured', 'input DZ, asym', 'Coulomb, asym', 'Location', 'best');
    title(valFiles(f).name, 'Interpreter', 'none');
    subplot(2,1,2);
    plot(t, vm, 'k-', t, gradient(XM(:,2), t), 'r--', t, gradient(XM(:,4), t), 'b-.', 'LineWidth', 1.2);
    grid on; xlabel('t [s]'); ylabel('v [m/s]');
end

%% ---------------- Input delay check -------------------------------------
% A digital loop usually adds a delay of about one or two samples (sensor read,
% computation, PWM update). It hardly shows in slow tests but costs phase at high
% frequency. For each candidate delay Td the pulses are refitted (so tau does not
% absorb the delay), then every validation run is simulated with the input-dead-zone,
% pooled-gain model and scored on velocity fit.
if ~isempty(valFiles)
    TdGrid  = 0:0.005:0.04;
    KuG = zeros(size(TdGrid)); u0G = KuG; tauG = KuG; meanFit = KuG;
    perFile = zeros(numel(TdGrid), numel(valFiles));
    for i = 1:numel(TdGrid)
        [Up, Vs, Ta] = fit_all_pulses(fitFiles, minPulse, preWin, TdGrid(i));
        c = [Up, sign(Up)] \ Vs;
        KuG(i) = c(1);  u0G(i) = -c(2)/c(1);
        sel = abs(Up) >= tauMinU;  if ~any(sel), sel = true(size(Ta)); end
        tauG(i) = median(Ta(sel));
        for f = 1:numel(valFiles)
            [t, u, x] = load_run(valFiles(f));
            ud = delay_input(t, u, TdGrid(i));
            xm = simulate_model(t, ud, x(1), [KuG(i) u0G(i); KuG(i) u0G(i)], tauG(i), 'input');
            vm = gradient(x, t);  vmod = gradient(xm, t);
            perFile(i,f) = 100 * (1 - norm(vm - vmod) / norm(vm - mean(vm)));
        end
        meanFit(i) = mean(perFile(i,:));
    end

    fprintf('\n---- Input delay check (input dead zone, pooled gains) ----\n');
    fprintf('  Td [ms]   Ku [(m/s)/%%]   u0 [%%]   tau [ms]   mean velocity fit [%%]\n');
    for i = 1:numel(TdGrid)
        fprintf('  %6.1f    %10.5f    %6.2f    %7.1f        %6.1f\n', ...
                TdGrid(i)*1e3, KuG(i), u0G(i), tauG(i)*1e3, meanFit(i));
    end
    [~, ib] = max(meanFit);
    fprintf('\n  Velocity fit per validation run, Td = 0 vs Td = %.0f ms:\n', TdGrid(ib)*1e3);
    for f = 1:numel(valFiles)
        fprintf('    %-22s %6.1f %%  ->  %6.1f %%\n', valFiles(f).name, perFile(1,f), perFile(ib,f));
    end
    fprintf('\n  Best: X(s)/U(s) = %.4g e^(-%.3f s) / ( s (%.4g s + 1) ),  dead zone %.1f %%\n', ...
            KuG(ib), TdGrid(ib), tauG(ib), u0G(ib));

    figure('Name', 'Input delay check');
    plot(TdGrid*1e3, perFile, 'o-'); hold on; grid on;
    plot(TdGrid*1e3, meanFit, 'k-', 'LineWidth', 2.5);
    xlabel('input delay T_d [ms]'); ylabel('velocity fit [%]');
    legend([strrep({valFiles.name}, '_', '\_'), {'mean'}], 'Location', 'bestoutside');
end

%% ======================= Local functions =================================
function [Up, Vs, Ta] = fit_all_pulses(fitFiles, minPulse, preWin, Td)
% Refit every pulse of every run with a fixed input delay Td (no plots)
    Up = []; Vs = []; Ta = [];
    for f = 1:numel(fitFiles)
        [t, u, x] = load_run(fitFiles(f));
        segs = find_pulses(t, u, minPulse);
        for k = 1:size(segs, 1)
            i0 = segs(k,1);  i1 = segs(k,2);
            v0 = start_speed(t, x, i0, preWin);
            ts = t(i0:i1) - t(i0);
            [vss, tau] = fit_pulse(ts, x(i0:i1), v0, Td);
            Up(end+1,1) = u(i0);  Vs(end+1,1) = vss;  Ta(end+1,1) = tau;   %#ok<AGROW>
        end
    end
end

function ud = delay_input(t, u, Td)
% u delayed by Td, zero before the delay has elapsed
    if Td == 0
        ud = u;
    else
        ud = interp1(t, u, t - Td + 1e-9, 'previous', 0);
    end
end

function [t, u, x] = load_run(fileInfo)
    D = load(fullfile(fileInfo.folder, fileInfo.name));
    t = double(D.t(:));  u = double(D.u(:));  x = double(D.x(:));
    if numel(t) ~= numel(u) || numel(t) ~= numel(x)
        error('%s: t, u and x must have the same length.', fileInfo.name);
    end
end

function segs = find_pulses(t, u, minDur)
% [start, end] indices of every stretch where u is constant and nonzero
    chg    = [true; abs(diff(u)) > 1e-9];
    starts = find(chg);
    ends   = [starts(2:end) - 1; numel(u)];
    keep   = abs(u(starts)) > 1e-9 & (t(ends) - t(starts)) >= minDur;
    segs   = [starts(keep), ends(keep)];
end

function v0 = start_speed(t, x, i0, win)
% Cart speed just before a pulse (about zero if it was at rest)
    idx = find(t >= t(i0) - win & t <= t(i0));
    if numel(idx) < 5
        v0 = 0;
        return;
    end
    p  = polyfit(t(idx) - t(i0), x(idx), 1);
    v0 = p(1);
end

function [vss, tau, rmsErr, xfit] = fit_pulse(ts, xs, v0, Td)
% Fit x(t) = x0 + vss*t + (v0 - vss)*tau*(1 - exp(-t/tau)) to one pulse,
% with the response starting Td after the input changes (Td = 0 if omitted)
    if nargin < 4, Td = 0; end
    x0    = xs(1);
    tsd   = max(ts - Td, 0);
    model = @(q) x0 + v0*min(ts, Td) + q(1)*tsd + (v0 - q(1))*exp(q(2))*(1 - exp(-tsd/exp(q(2))));
    cost  = @(q) sum(((xs - model(q))*1e3).^2);          % mm^2, for good scaling

    % Initial guess from the straight tail: x ~ x0 + vss*t + (v0 - vss)*tau
    tail = max(1, round(0.6*numel(ts))):numel(ts);
    p    = polyfit(ts(tail), xs(tail), 1);
    tau0 = (p(2) - x0) / (v0 - p(1));
    if ~isfinite(tau0) || tau0 <= 0 || tau0 > ts(end)
        tau0 = 0.05;
    end

    opts = optimset('TolX', 1e-9, 'TolFun', 1e-12, 'MaxIter', 5000, 'MaxFunEvals', 10000);
    q    = fminsearch(cost, [p(1), log(tau0)], opts);
    vss  = q(1);
    tau  = exp(q(2));
    xfit = model(q);
    rmsErr = sqrt(mean((xs - xfit).^2));
end

function xm = simulate_model(t, u, x0, prm, tau, mode)
% prm = [Ku u0 for u > 0; Ku u0 for u < 0]
% mode 'input'  : dead zone on the input, then a linear first-order lag
%                 tau*dv/dt = Ku*(u - u0*sign(u)) - v  for |u| > u0,  tau*dv/dt = -v otherwise
% mode 'coulomb': friction opposes the cart's velocity
%                 tau*dv/dt = Ku*u - Ku*u0*sign(v) - v,  and the cart sticks at v = 0 while |u| <= u0
% Both agree for a pulse from rest; they differ on reversals and when the input returns to 0.
    nsub = 20;                                   % integration substeps per sample
    xm = zeros(size(t));  xm(1) = x0;  v = 0;  xc = x0;
    for k = 1:numel(t) - 1
        h  = (t(k+1) - t(k)) / nsub;
        uk = u(k);
        rd = 1 + (uk < 0);                       % row for the drive direction
        Kd = prm(rd,1);  u0d = prm(rd,2);
        for j = 1:nsub
            if strcmp(mode, 'input')
                if abs(uk) > u0d
                    target = Kd*(uk - u0d*sign(uk));
                else
                    target = 0;
                end
                vnew = v + h*(target - v)/tau;
            else
                if v == 0
                    if abs(uk) <= u0d
                        dv = 0;                                   % stuck
                    else
                        dv = Kd*(uk - u0d*sign(uk)) / tau;        % breaks away
                    end
                else
                    rv = 1 + (v < 0);                             % row for the motion direction
                    dv = (Kd*uk - prm(rv,1)*prm(rv,2)*sign(v) - v) / tau;   % sliding
                end
                vnew = v + h*dv;
                if v ~= 0 && sign(vnew) ~= sign(v)
                    vnew = 0;                    % stop at zero; next substep decides stick or slip
                end
            end
            xc = xc + h*(v + vnew)/2;
            v  = vnew;
        end
        xm(k+1) = xc;
    end
end
