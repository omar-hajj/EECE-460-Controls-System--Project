%% Objective 2 - PD design
clear; close all; clc;
s = tf('s');  M = obj2_models();  d2r = M.d2r;  Td = M.Td;
P = M.P;  Pnd = P;  Pnd.InputDelay = 0;
p = pole(Pnd);                                            % -9.642, -0.217 +/- j7.00

%% A) Root locus at s1 = -4 + j4
s1      = -4 + 4j;
ang_p   = rad2deg(angle(s1 - p));
ang_del = -rad2deg(Td*imag(s1));
angL    = rad2deg(angle(s1)) - sum(ang_p) + ang_del;      % zero at 0, poles, delay
phi_c   = mod(180 - angL + 180, 360) - 180;
fprintf('A: zero at 0 %+.2f, poles %s, delay %+.2f -> angle %.2f, deficiency %.2f deg\n', ...
        rad2deg(angle(s1)), mat2str(ang_p.', 4), ang_del, angL, phi_c);
zc    = -real(s1) + imag(s1)/tand(phi_c);                 % PD zero at -zc
alpha = 1/zc;
K     = 1/abs((alpha*s1 + 1)*evalfr(Pnd, s1)*exp(-Td*s1));
C_RL  = K*(alpha*s + 1);
fprintf('   zero -%.3f, K = %.1f %%/rad -> Kp = %.3f %%/deg, Kd = %.4f %%s/deg\n', zc, K, K*d2r, K*alpha*d2r);

figure('Name','Angle deficiency'); hold on; grid on; axis equal;
for k = 1:3, plot([real(p(k)) real(s1)], [imag(p(k)) imag(s1)], 'r'); end
plot([0 real(s1)], [0 imag(s1)], 'g');  plot([-zc real(s1)], [0 imag(s1)], 'b--', 'LineWidth', 1.2);
plot(real(p), imag(p), 'rx', 'MarkerSize', 10, 'LineWidth', 2);
plot(0, 0, 'go', -zc, 0, 'bo', real(s1), imag(s1), 'ks', 'MarkerFaceColor', 'k');
text(-zc+0.5, 0.6, sprintf('\\phi_c = %.1f^\\circ', phi_c), 'Color', 'b');
xlim([-12 2]); ylim([-8 8]); xlabel('Real axis (s^{-1})'); ylabel('Imaginary axis (rad/s)');
title('Angle deficiency at s_1 = -4 + j4');

figure('Name','PD root locus');
rlocus((alpha*s + 1)*pade(P, 2)); hold on; sgrid(0.707, []);
cl = pole(feedback(C_RL*pade(P, 2), 1));  cl = cl(abs(cl) < 100);
plot(real(cl), imag(cl), 'ks', 'MarkerFaceColor', 'k'); axis([-36 3 -20 20]);
title(sprintf('PD root locus, zero at -%.2f', zc));

%% B) Frequency response at wc = 14 rad/s (2x pendulum frequency)
wc = 14;
[mP, phP] = bode(P, wc);  phP = mod(phP + 180, 360) - 180;
fprintf('\nB: at wc = %g rad/s: |P| = %.6f, phase = %.2f deg\n', wc, mP, phP);
fprintf('   (zero %+.2f, cart pole %+.2f, pendulum %+.2f, delay %+.2f)\n', 90, -atand(wc/9.642), ...
        -rad2deg(angle(49 - wc^2 + 1j*0.434*wc)), -rad2deg(Td*wc));
for PMt = [65.5 75 85]
    phi = -180 + PMt - phP;  T = tand(phi)/wc;  Kf = 1/(mP*sqrt(1 + (wc*T)^2));
    cl = pole(feedback(Kf*(T*s + 1)*pade(P, 2), 1));  cl = cl(abs(cl) < 100 & imag(cl) > 0);
    fprintf('   PM %4.1f: phi %.2f, zero -%.3f, Kp %.3f, Kd %.4f, zeta %.2f\n', PMt, phi, 1/T, ...
            Kf*d2r, Kf*T*d2r, min(-real(cl)./abs(cl)));
end
C_FR = Kf*(T*s + 1);                                      % PM = 85 deg pass

%% C) Assessment
Kp = 3.91;  Kd = 0.412;  N = 50;                          % implemented gains, PD-block filter
obj2_assess(tf(2/d2r), 'P, K = 2 %/deg', M, false);
obj2_assess(C_RL,  'PD, root locus', M, false);
obj2_assess(C_FR,  'PD, frequency response', M, false);
obj2_assess((Kp + Kd*s)/d2r, 'PD implemented 3.91 + 0.412s', M, true);
obj2_assess((Kp + Kd*N*s/(s + N))/d2r, 'PD implemented, derivative filter N = 50', M, false);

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