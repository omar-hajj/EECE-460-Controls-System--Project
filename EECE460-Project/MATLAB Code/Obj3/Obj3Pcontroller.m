%% Objective 3 - proportional outer loop
%  Gain designed on the step/ramp model, evaluated on the combined model (option A).
clear; clc; close all
s = tf('s'); Td = 0.01; N = 50; Kp = 224.0; Kd = 23.61;

% design model (no delay) -> gain on the zeta = 0.591 line
Gx0  = 0.08929/(s*(s+9.642));
Gth0 = -0.4460*s/((s+9.642)*(s^2+0.434*s+49));
L20  = minreal((Kp+Kd*s)*Gx0/(1 - (Kp+Kd*s)*Gth0));
w    = tan(acos(0.591));
sig  = fzero(@(x) angle(-evalfr(L20, x*(-1+1j*w))), [1 3]);
Cp   = 1/abs(evalfr(L20, sig*(-1+1j*w)));
fprintf('C+ = %.3f rad/m\n', Cp);

% combined model with delay -> evaluation
[T, Tth] = closeLoops(Cp, Kp, Kd, N, Td);
figure(1); step(0.3*T, 5); grid on; ylabel('x (m)'); title('P controller, 0.3 m step')
figure(2); step(rad2deg(0.3)*Tth, 5); grid on; ylabel('\theta (deg)')
stepinfo(0.3*T, 'SettlingTimeThreshold', 0.01)

function [T, Tth] = closeLoops(C, Kp, Kd, N, Td)
s = tf('s');
Gx  = 0.2005/(s*(s+27.96));                         Gx.InputDelay  = Td;
Gth = -0.970*s/((s+27.96)*(s^2+0.327*s+47.44));     Gth.InputDelay = Td;
Ui  = feedback(Kp + Kd*N*s/(s+N), Gth, +1);
T   = feedback(C*Gx*Ui, 1);                         % X/X_ref
Tth = Gth*Ui*C*feedback(1, C*Gx*Ui);                % Theta/X_ref
end