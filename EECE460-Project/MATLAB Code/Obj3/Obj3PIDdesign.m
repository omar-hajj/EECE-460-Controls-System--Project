%% Objective 3 - PID outer loop by root locus (angle deficiency)
%  Designed on the step/ramp model, evaluated on the combined model (option A).
clear; clc; close all
s = tf('s'); Td = 0.01; N = 50; Kp = 224.0; Kd = 23.61;

%% Design (design model, no delay)
Gx0  = 0.08929/(s*(s+9.642));
Gth0 = -0.4460*s/((s+9.642)*(s^2+0.434*s+49));
L20  = minreal(zpk((Kp+Kd*s)*Gx0/(1 - (Kp+Kd*s)*Gth0)));

s1    = -3 + 3j;                                    % desired dominant pole
phi_c = 180 - rad2deg(angle(evalfr(L20, s1)));  phi_c = mod(phi_c+180, 360) - 180;
zc    = -real(s1) + imag(s1)/tand(phi_c);           % PD zero from the deficiency
zI    = 0.5;                                        % PI zero
Lpid  = minreal((s+zc)*(s+zI)/s*L20);
sig   = fzero(@(x) angle(-evalfr(Lpid, x*(-1+1j))), [1.5 4]);   % zeta = 0.707 line
K     = 1/abs(evalfr(Lpid, sig*(-1+1j)));
Kp_x = K*(zc+zI); Ki_x = K*zc*zI; Kd_x = K;
fprintf('deficiency %.1f deg, zero -%.2f -> Kp = %.3f, Ki = %.3f, Kd = %.3f\n', phi_c, zc, Kp_x, Ki_x, Kd_x);
[z, p] = zpkdata(L20, 'v');
figure(5); hold on; grid on
for q = [z; p].'
    plot([real(q) real(s1)], [imag(q) imag(s1)], ':', 'Color', [.5 .5 .5])
    text(real(q)+0.2, imag(q)-0.5, sprintf('%.1f^\\circ', rad2deg(angle(s1 - q))))
end
plot(real(p), imag(p), 'bx', real(z), imag(z), 'bo', -zc, 0, 'ro', real(s1), imag(s1), 'kp')
plot([-zc real(s1)], [0 imag(s1)], 'r-')
text(-zc-1, -0.8, sprintf('PD zero -%.2f (%.1f^\\circ)', zc, phi_c), 'Color', 'r')
text(real(s1)+0.3, imag(s1)+0.5, 's_1 = -3 + 3j')
axis([-16 1 -8 8]); title('Angle deficiency at s_1')

%% Root locus with PID
figure(4); rlocus(Lpid); hold on; sgrid(0.707, [])
plot(-sig, [sig -sig], 'ks', 'MarkerFaceColor', 'k'); axis([-20 1 -10 10])
title('Root locus of the PID-compensated loop')

%% Evaluation (combined model, with delay)
Gx  = 0.2005/(s*(s+27.96));                         Gx.InputDelay  = Td;
Gth = -0.970*s/((s+27.96)*(s^2+0.327*s+47.44));     Gth.InputDelay = Td;
L2  = Gx*feedback(Kp + Kd*N*s/(s+N), Gth, +1);      % -X/Theta_ref
C   = Kp_x + Ki_x/s + Kd_x*N*s/(s+N);
T   = feedback(C*L2, 1);                            % X/X_ref
Tth = Gth*feedback(Kp + Kd*N*s/(s+N), Gth, +1)*C*feedback(1, C*L2);   % Theta/X_ref

figure(1); step(0.3*T, 8); grid on; yline([0.297 0.303], 'r--'); ylabel('x (m)')
figure(2); step(rad2deg(0.3)*Tth, 8); grid on; yline([-3 3], 'r--'); ylabel('\theta (deg)')
stepinfo(0.3*T, 'SettlingTimeThreshold', 0.01)
figure(3); margin(pid(1.8, 0.03, 0.35, 1/N)*L2); grid on
title('C^+L_2 with the final PID')
