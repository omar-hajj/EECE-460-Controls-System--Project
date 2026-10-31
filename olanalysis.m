%% Open-Loop Analysis of the Cart Position(Obj1: pendulum fixed)
%  G(s) = X(s)/U(s) = 0.138 / ( s (s + 14.62) )
clear; clc; close all;

s = tf('s');
G = 0.138 / (s*(s + 14.62));


%% Poles and zeros of G(s)
p = pole(G)         
z = zero(G)          

figure('Name','Poles and Zeros');
pzmap(G); grid on;
title('Pole-Zero Mapping of G(s)');
%% Open Loop Step response 
t = 0:0.001:2;                 % 2 s window (matches the settling-time spec)
[x, t] = step(G, t);           % position response to a unit step
v = step(s*G, t);              % velocity response: V(s) = s*X(s)

figure('Name','Open-Loop Step Response');
subplot(2,1,1);
plot(t, x*1000, 'LineWidth', 1.5); grid on;
xlabel('Time (s)'); ylabel('Cart position x (mm)');
title('Open-Loop Unit Step Response: Position (unbounded ramp)');

subplot(2,1,2);
v = step(s*G, t);                       % velocity response, sG(s)
plot(t, v, 'LineWidth', 1.5); grid on; hold on;
yline(0.138/14.62, '--r', 'Steady-state velocity');
xlabel('Time (s)'); ylabel('Cart velocity (m/s)');
title('Open-Loop Unit Step Response: Velocity (settles, first order)');

%% 3) Root locus 
figure('Name','Root Locus');
rlocus(G); grid on;
axis([-20 2 -15 15]);
title('Root Locus of G(s)')
hold on;
plot(-7.31, 0, 'ks', 'MarkerFaceColor', 'k');
legend('Locus', 'Breakaway (s = -7.31, K = 387)'); %breakaway point
 

%% 3) Root locus with performance bounds
zeta_min = 0.591;                 % overshoot <= 10 %
sigma_min = 2;                    % 2 % band, Ts <= 2 s  (use 2.3 for the 1 % / +-3 mm band)
wn_min   = sigma_min/zeta_min;    % = 3.38 rad/s

figure('Name','Root Locus according to performance specs');
rlocus(G); grid off; hold on;
axis([-20 2 -15 15]);
title('Root Locus of G(s) with performance bounds')

% shaded region where the closed-loop poles meet both specs
th = acos(zeta_min);  xL = -40;
hReg = patch([-sigma_min xL xL -sigma_min], ...
    [sigma_min*tan(th) -xL*tan(th) xL*tan(th) -sigma_min*tan(th)], ...
    [0.6 0.9 0.6], 'EdgeColor','none', 'FaceAlpha',0.18);
uistack(hReg, 'bottom');          % keep the locus on top of the shading

% bound lines
sgrid(zeta_min, wn_min);                                     % zeta = 0.591 rays, wn = 3.38 circle
hSig = xline(-sigma_min, 'g--', 'LineWidth', 1.2);           % settling boundary  Re(s) = -sigma_min
% thin out the default locus so the highlighted part stands out
set(findobj(gca, 'Type', 'line', '-and', 'LineStyle', '-'), 'LineWidth', 0.8);

% part of the locus that meets the linear specs: 186 <= K <= 1107
Kin = linspace(186, 1107, 3000);   rin = rlocus(G, Kin);
hIn = plot(real(rin.'), imag(rin.'), '-', 'Color', [1 0.85 0], 'LineWidth', 4);

% part that also avoids saturation on a 0.3 m step: 186 <= K <= 333
Kok = linspace(186, 333, 1000);    rok = rlocus(G, Kok);
hOk = plot(real(rok.'), imag(rok.'), '-', 'Color', [0 1 1], 'LineWidth', 6);
% breakaway point
hBrk = plot(-7.31, 0, 'ks', 'MarkerFaceColor', 'k');

% closed-loop poles at the K limits
s = tf('s');
K_os = 1107;  K_sat = 333;  K_ts = 186;                      % K_ts = 213 for the 1 % band
pOS  = pole(feedback(K_os*G,1));   hOS  = plot(real(pOS),  imag(pOS),  'r^', 'MarkerFaceColor','r');
pSat = pole(feedback(K_sat*G,1));  hSat = plot(real(pSat), imag(pSat), 'mo', 'MarkerFaceColor','m');
pTs  = pole(feedback(K_ts*G,1));   hTs  = plot(real(pTs),  imag(pTs),  'bd', 'MarkerFaceColor','b');

uistack([hBrk; hOS; hSat; hTs], 'top');      % markers drawn over the thick lines

legend([hReg hSig hIn(1) hOk(1) hBrk hOS(1) hSat(1) hTs(1)], ...
    {'Spec region (\zeta \geq 0.591, \zeta\omega_n \geq 2)', ...
    'Settling boundary Re(s) = -2', ...
    'Locus meeting specs (186 \leq K \leq 1107)', ...
    'Meets specs, no saturation (186 \leq K \leq 333)', ...
    'Breakaway (s = -7.31, K = 387)', ...
    'K = 1107 (OS = 10 %)', ...
    'K = 333 (saturation limit)', ...
    'K = 186 (Ts = 2 s)'}, 'Location', 'southwest');