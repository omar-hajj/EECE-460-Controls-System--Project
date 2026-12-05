%% Objective 2 - lead design Gc(s) = Kc (s + z)/(s + p)
clear; close all; clc;
s = tf('s');  M = obj2_models();  d2r = M.d2r;
P   = M.P;  Pnd = P;  Pnd.InputDelay = 0;
s1  = -4 + 4j;
Ls1 = evalfr(Pnd, s1)*exp(-M.Td*s1);                      % plant at s1, exact delay
phi_c  = mod(180 - rad2deg(angle(Ls1)) + 180, 360) - 180;
leadAt = @(z, p) 1/abs((s1 + z)/(s1 + p)*Ls1);            % magnitude condition -> Kc (%/rad)
poleOf = @(z) -real(s1) + imag(s1)/tand(rad2deg(angle(s1 + z)) - phi_c);   % angle condition
clOf   = @(Kc, z, p) sort(pole(feedback(Kc*(s + z)/(s + p)*pade(P, 2), 1)));

%% A) Root locus: bisector, zero sweep, chosen design
fprintf('A: deficiency phi_c = %.2f deg\n', phi_c);
bis = 180 + rad2deg(angle(s1))/2;
hit = @(a) real(s1) - imag(s1)*cosd(a)/sind(a);           % real-axis intersection
zB = -hit(bis + phi_c/2);  pB = -hit(bis - phi_c/2);
cl = clOf(leadAt(zB, pB), zB, pB);
fprintf('   bisector: zero -%.2f, pole -%.2f, alpha %.3f -> poles %s (s1 not dominant)\n', ...
        zB, pB, zB/pB, mat2str(cl(abs(cl) < 100).', 3));
for z = [4 5 6 6.5 7]
    pz = poleOf(z);  cl = clOf(leadAt(z, pz), z, pz);  cl = cl(abs(cl) < 100);
    fprintf('   zero -%.1f: pole -%6.2f, alpha %.3f, Kc %6.2f %%/deg, poles %s\n', ...
            z, pz, z/pz, leadAt(z, pz)*d2r, mat2str(cl.', 3));
end
zA = 6.5;  pA = poleOf(zA);  KA = leadAt(zA, pA);
fprintf('   chosen: zero -%.2f, pole -%.3f, Kc = %.3f %%/deg\n', zA, pA, KA*d2r);
figure('Name','Lead root locus');
rlocus((s + zA)/(s + pA)*pade(P, 2)); hold on; sgrid(0.707, []);
plot([-4 -4], [4 -4], 'ks', 'MarkerFaceColor', 'k'); axis([-36 3 -20 20]);
title(sprintf('Lead root locus: zero -%.2f, pole -%.2f', zA, pA));

%% B) Frequency response (course lead procedure)
K   = 3.91/d2r;                                           % same proportional gain as the PD
mg1 = allmargin(K*P);  PM1 = mg1.PhaseMargin(end);
phi_m = 65.5 - PM1 + 12;                                  % +12 deg for the crossover shift
alpha = (1 - sind(phi_m))/(1 + sind(phi_m));
w   = logspace(log10(7.5), 2, 20000);
mG1 = 20*log10(squeeze(abs(freqresp(K*P, w))));
wm  = w(find(mG1 <= 10*log10(alpha), 1));
T   = 1/(sqrt(alpha)*wm);
fprintf('\nB: PM1 = %.1f deg at %.2f rad/s, phi_m = %.1f, alpha = %.4f, |G1| = %.2f dB at wm = %.2f\n', ...
        PM1, mg1.PMFrequency(end), phi_m, alpha, 10*log10(alpha), wm);
fprintf('   T = %.4f s, zero -%.3f, pole -%.3f, Kc = K/alpha = %.3f %%/deg\n', T, 1/T, 1/(alpha*T), K/alpha*d2r);

%% C) Assessment and Simulink coefficients
Kci = 17.26;  zi = 7.1576;  pi_ = 31.6031;                % implemented lead (%/deg)
obj2_assess(KA*(s + zA)/(s + pA), 'Lead, root locus', M, false);
obj2_assess((K/alpha)*(s + 1/T)/(s + 1/(alpha*T)), 'Lead, frequency response', M, false);
obj2_assess(Kci/d2r*(s + zi)/(s + pi_), 'Lead implemented 17.26(s+7.16)/(s+31.6)', M, true);
Ts  = 0.01;                                               % backward Euler, theta in degrees
num = Kci*[1 + zi*Ts, -1];  den = [1 + pi_*Ts, -1];
fprintf('\nDiscrete Transfer Fcn (Ts = 0.01): num = [%.4f %.4f], den = [1 %.4f]\n', ...
        num/den(1), den(2)/den(1));

%% ===================== local functions =====================

function M = obj2_models()
%OBJ2_MODELS  Objective 2 plant models (controller sign u = +C*theta, loop L = C*P)
%   M.P  : -G_theta, design model, with 10 ms delay  [rad/%]
%   M.Pc : -G_theta, combined model, with 10 ms delay
%   M.Gd, M.Gdc : Theta/T_tap for the same two pendulum models
s = tf('s');
M.Td  = 0.01;
M.d2r = pi/180;
M.P   = 0.4460*s/((s + 9.642)*(s^2 + 0.434*s + 49));    M.P.InputDelay  = M.Td;
M.Pc  = 0.970*s/((s + 27.96)*(s^2 + 0.327*s + 47.44));  M.Pc.InputDelay = M.Td;
J_O   = 2.81e-3;
M.Gd  = (1/J_O)/(s^2 + 0.434*s + 49);
M.Gdc = (1/J_O)/(s^2 + 0.327*s + 47.44);
end

function obj2_assess(C, name, M, makePlots)
%OBJ2_ASSESS  Evaluate controller C (%/rad) on the design and combined models:
%   crossover, PM, GM, delay margin, number of 0-dB crossings, dominant poles,
%   tap response (0.01 N m s), and the command per 0.088 deg sensor step.
if nargin < 4, makePlots = true; end
mdl = {M.P, M.Pc};  Gd = {M.Gd, M.Gdc};  lab = {'design  ', 'combined'};
t = 0:0.001:3;  tap = 0.01;
Cinf = abs(evalfr(C, 1j*pi/0.01))*M.d2r;          % gain at the Nyquist frequency, %/deg
fprintf('\n=== %s ===  gain at %.0f rad/s: %.1f %%/deg -> %.2f %% per 0.088 deg sensor step\n', ...
        name, pi/0.01, Cinf, 0.088*Cinf);
fprintf('model     wc(rad/s)  PM(deg)  GM(dB)  DM(ms)  #0dB  dominant poles     zeta  sigma_min  peak  rebound  Ts3\n');
if makePlots, figure('Name', ['Tap response: ' name]); hold on; grid on; end
for k = 1:2
    mg = allmargin(C*mdl{k});
    GM = 20*log10(min(mg.GainMargin(mg.GainMargin > 1)));
    Lp = C*pade(mdl{k}, 2);
    cl = pole(feedback(Lp, 1));  cl = cl(abs(cl) < 100);          % drop the far Pade poles
    cx = cl(imag(cl) > 1e-6);                                      % slowest complex pole
    if isempty(cx), c = NaN; else, [~, j] = min(-real(cx)); c = cx(j); end
    y  = rad2deg(tap*impulse(minreal(Gd{k}*feedback(1, Lp), 1e-6), t));
    [pk, i] = max(abs(y));  yy = y(i:end)*sign(y(i));
    fprintf('%s  %6.2f    %6.1f   %5.1f   %5.0f   %d    %6.2f +/- j%5.2f  %.2f   %5.2f    %5.1f  %5.1f%%   %.2f s\n', ...
            lab{k}, mg.PMFrequency(end), mg.PhaseMargin(end), GM, 1000*mg.DelayMargin(end), ...
            numel(mg.PMFrequency), real(c), imag(c), -real(c)/abs(c), min(-real(cl)), pk, ...
            100*max(0, -min(yy))/pk, t(find(abs(y) > 3, 1, 'last')));
    if makePlots, plot(t, y, 'LineWidth', 1.1); end
end
if ~makePlots, return; end
yline([-3 3], 'g:');  xline(1.5, 'k--', '1.5 s');
legend('Design model (39)', 'Combined model (41)');
xlabel('Time (s)'); ylabel('\theta (deg)'); title(['Tap response, ' name]);

Lp = C*pade(M.P, 2);                               % root locus: k scales C, k = 1 is the design
cl = pole(feedback(Lp, 1));  cl = cl(abs(cl) < 100);
figure('Name', ['Root locus: ' name]);
rlocus(Lp); hold on; sgrid(0.707, []);
plot(real(cl), imag(cl), 'ks', 'MarkerSize', 7, 'MarkerFaceColor', 'k');
xline(-2, 'g--', '\zeta\omega_n = 2');  axis([-40 5 -25 25]);
title(['Root locus of the controlled loop, ' name ' (squares: k = 1)']);

figure('Name', ['Bode comparison: ' name]);
bode(tf(2/M.d2r)*M.P, C*M.P, {0.1, 1000}); grid on;
legend('Uncompensated (P, K = 2 %/deg)', name, 'Location', 'southwest');
title('Bode diagram, uncompensated vs controlled (10 ms delay)');
figure('Name', ['Bode: ' name]);    margin(C*M.P); grid on; title(['Bode with margins, ' name]);
figure('Name', ['Nyquist: ' name]); nyquist(C*M.P); hold on;
plot(-1, 0, 'r+', 'MarkerSize', 10, 'LineWidth', 1.5); axis([-2 1 -1.5 1.5]);
title(['Nyquist near -1, ' name]);
end