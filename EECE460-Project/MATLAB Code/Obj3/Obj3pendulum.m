%% Objective 3 - inner (anti-sway) loop on the combined gray-box model
clear; clc; close all
s = tf('s'); Td = 0.01; N = 50;
Gx  = 0.2005/(s*(s+27.96));                         Gx.InputDelay  = Td;
Gth = -0.970*s/((s+27.96)*(s^2+0.327*s+47.44));     Gth.InputDelay = Td;
Cf  = 224.0 + 23.61*N*s/(s+N);                      % C_theta = -Cf

Lc = -Cf*Gth;                                       % inner loop gain

% frequency response (exact delay)
figure(1); margin(Lc); grid on; title('Bode plot of the inner loop L_c')
figure(4); nyquist(Lc); grid on; title('Nyquist plot of L_c')
figure(5); nyquist(Lc); grid on; axis([-2 1 -1.5 1.5]); title('Nyquist plot of L_c near -1')
p = pole(pade(feedback(Lc, 1), 2)); p = p(abs(p) < 60)   % inner closed-loop poles

Ui  = feedback(Cf, Gth, +1);                        % theta_ref -> -u
figure(2); step(5*(-Gth*Ui), 3); grid on; ylabel('\theta (deg)')
title('\theta for a 5^\circ step in \theta_{ref}')
figure(3); step(deg2rad(5)*(-Gx*Ui), 3); grid on; ylabel('x (m)')
title('x for a 5^\circ step in \theta_{ref}')