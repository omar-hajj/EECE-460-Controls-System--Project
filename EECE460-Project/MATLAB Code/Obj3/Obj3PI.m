%% Objective 3 - PI outer loop
%  Gain designed on the step/ramp model, evaluated on the combined model (option A).
clear; clc; close all
s = tf('s'); Td = 0.01; N = 50; Kp = 224.0; Kd = 23.61;

Gx0  = 0.08929/(s*(s+9.642));
Gth0 = -0.4460*s/((s+9.642)*(s^2+0.434*s+49));
L20  = minreal((Kp+Kd*s)*Gx0/(1 - (Kp+Kd*s)*Gth0));

zI  = 0.5;                                          % PI zero
Lpi = minreal((s+zI)/s*L20);
w   = tan(acos(0.591));
sig = fzero(@(x) angle(-evalfr(Lpi, x*(-1+1j*w))), [1 3]);
Kpi = 1/abs(evalfr(Lpi, sig*(-1+1j*w)));
fprintf('PI: C+ = %.3f (s + %.1f)/s\n', Kpi, zI)

Gx  = 0.2005/(s*(s+27.96));                         Gx.InputDelay  = Td;
Gth = -0.970*s/((s+27.96)*(s^2+0.327*s+47.44));     Gth.InputDelay = Td;
T   = feedback(Kpi*(s+zI)/s*Gx*feedback(Kp + Kd*N*s/(s+N), Gth, +1), 1);
figure; step(0.3*T, 8); grid on; yline([0.297 0.303], 'r--'); title('PI, 0.3 m step')
stepinfo(0.3*T, 'SettlingTimeThreshold', 0.01)