%% Objective 2 - open-loop analysis (Section D)
%  Loop L = K*(-G_theta); K quoted in %/deg, MATLAB works in %/rad
clear; close all; clc;
s = tf('s');  d2r = pi/180;
P    = 0.4460*s/((s + 9.642)*(s^2 + 0.434*s + 49));   % -G_theta
P.InputDelay = 0.01;
P_nd = P;  P_nd.InputDelay = 0;                        % delay-free
P_pd = pade(P, 2);                                     % rational model for root locus
G_d  = (1/2.81e-3)/(s^2 + 0.434*s + 49);               % Theta/T_tap
K2   = 2/d2r;  L = K2*P;                               % K = 2 %/deg

%% 1) Bode and margins
figure('Name','Bode');
bode(K2*P_nd, 'b', L, 'r--', {0.1, 1000}); grid on;
legend('No delay', '10 ms delay', 'Location', 'southwest'); title('K[-G_\theta(s)], K = 2 %/deg');
figure('Name','Margins'); margin(L); grid on;
mg = allmargin(L);
fprintf('Gain crossovers (rad/s): %s, phase margins (deg): %s  -> use the upper one\n', ...
    mat2str(mg.PMFrequency.', 3), mat2str(mg.PhaseMargin.', 3));
fprintf('GM = %.1f dB at %.1f rad/s\n', 20*log10(mg.GainMargin(1)), mg.GMFrequency(1));
fprintf('Delay margin = %.0f ms\n', 1000*mg.DelayMargin(end));
[mpk, ~, w] = bode(L, logspace(-1, 3, 20000));  [mpk, i] = max(squeeze(mpk));
fprintf('Resonant peak = %.1f dB at %.2f rad/s\n', 20*log10(mpk), w(i));

%% 2) Stability: Routh (delay-free) and Nyquist (with delay)
den = conv([1 9.642], [1 0.434 49]);
fprintf('\nRouth: s^3 + %.3f s^2 + (%.2f + 0.446K) s + %.2f = 0 -> b1 = %.3f + 0.446K > 0 for all K > 0\n', ...
    den(2), den(3), den(4), den(3) - den(4)/den(2));
fprintf('Open-loop RHP poles: %d\n', sum(real(pole(P_nd)) > 0));
G1 = P/d2r;                                            % K = 1 %/deg, critical point at -1/K
figure('Name','Nyquist (normalized)'); nyquist(G1); grid on; hold on;
plot(-1/2, 0, 'r+', 'MarkerSize', 10, 'LineWidth', 1.5);
title('Normalized Nyquist of -G_\theta(j\omega)e^{-0.01j\omega}');
figure('Name','Nyquist zoom'); nyquist(G1); hold on;
plot(-1/2, 0, 'r+', 'MarkerSize', 10, 'LineWidth', 1.5);
axis([-0.6 0.1 -0.35 0.35]); title('Near the origin');
mg1  = allmargin(G1);  xneg = -1/mg1.GainMargin(1);
re   = nyquist(G1, logspace(-1, 2, 20000));  xpos = max(squeeze(re));
fprintf('Negative real-axis crossing: %.4f -> stable for 0 < K < %.1f %%/deg\n', xneg, -1/xneg);
fprintf('Rightmost point: %.2f -> with the wrong sign, unstable for |K| > %.2f %%/deg\n\n', xpos, 1/xpos);

%% 3) Root locus and best damping with P
figure('Name','Root locus');
rlocus(P_nd, 'b', P_pd, 'r'); hold on;
plot([-4 -4], [4 -4], 'ks', 'MarkerFaceColor', 'k');
xline(-2, 'g--', '\zeta\omega_n = 2'); sgrid(0.707, []); axis([-14 4 -16 16]);
legend('No delay', '10 ms delay (Pade)', 'Target -4 \pm j4', 'Location', 'southwest');
title('Root locus of 1 + K[-G_\theta(s)] = 0');
for Lk = {P_nd, P_pd}
    zbest = 0;  Kbest = 0;
    for Kd = linspace(0.01, 40, 4000)
        [~, z] = swingPair(Kd/d2r*Lk{1});
        if z > zbest, zbest = z; Kbest = Kd; end
    end
    fprintf('Max damping with P: zeta = %.2f at K = %.1f %%/deg\n', zbest, Kbest);
end

%% 4) Tap response (0.01 N m s) and pole table
t = 0:0.001:4;  tap = 0.01;
yOL = rad2deg(tap*impulse(G_d, 0:0.001:30));
fprintf('\nOpen loop: peak %.1f deg, inside +/-3 deg after %.1f s\n', max(abs(yOL)), ...
    0.001*(find(abs(yOL) > 3, 1, 'last') - 1));
figure('Name','Tap response'); hold on; grid on;
plot(t, rad2deg(tap*impulse(G_d, t)), 'Color', [0.6 0.6 0.6]);
fprintf('K (%%/deg)  swing poles        zeta  sigma  OS(%%)  Ts(+/-3 deg)\n');
for Kd = [1 2 3]
    y = rad2deg(tap*impulse(minreal(G_d*feedback(1, Kd/d2r*P_pd), 1e-6), t));
    plot(t, y, 'LineWidth', 1.1);
    [c, z] = swingPair(Kd/d2r*P_pd);
    fprintf('%5d     %6.2f +/- j%5.2f   %.2f  %.2f  %5.1f   %.2f s\n', Kd, real(c), imag(c), z, ...
        -real(c), 100*exp(-pi*z/sqrt(1 - z^2)), t(find(abs(y) > 3, 1, 'last')));
end
yline([-3 3], 'g:');  xline(1.5, 'k--', '1.5 s');
xlabel('Time (s)'); ylabel('\theta (deg)');
legend('Open loop', 'K = 1 %/deg', 'K = 2 %/deg', 'K = 3 %/deg');
title('Response to a 0.01 N\cdotm\cdots tap (10 ms delay)');

%% ---------- local function ----------
function [c, z] = swingPair(L)
% upper swing pole of the closed loop (far Pade poles ignored) and its damping
cl = pole(feedback(L, 1));
cl = cl(abs(cl) < 100 & imag(cl) > 0);
[~, j] = max(imag(cl));
c = cl(j);  z = -real(c)/abs(c);
end