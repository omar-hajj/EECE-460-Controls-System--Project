%% Objective 3 - open-loop analysis of the outer loop (combined gray-box model)
clear; clc; close all
s = tf('s'); Td = 0.01; N = 50;
Gx  = 0.2005/(s*(s+27.96));                         Gx.InputDelay  = Td;   % X/U
Gth = -0.970*s/((s+27.96)*(s^2+0.327*s+47.44));     Gth.InputDelay = Td;   % Theta/U
Cf  = 224.0 + 23.61*N*s/(s+N);                      % inner PD (%/rad), filtered

L2  = Gx*feedback(Cf, Gth, +1);    % -X/Theta_ref, plant seen by C+
L2p = minreal(pade(L2, 2));        % Pade model for pzmap / rlocus

figure(1); pzmap(L2p); grid on; axis([-50 2 -40 40]); title('Pole-zero map of L_2')

% gain that puts the cart (real) pole at sigma = -2.3
k23 = fzero(@(k) cartPole(k, L2p) + 2.3, [0.5 3]);
p   = pole(feedback(k23*L2p, 1));  p = p(abs(p) < 10)
figure(2); rlocus(L2p); hold on; sgrid(0.591, []); xline(-2.3, 'r--');
plot(real(p), imag(p), 'ks', 'MarkerFaceColor', 'k'); axis([-10 1 -8 8])

% frequency response for C+ = 1 rad/m (exact delay)
figure(3); margin(L2); grid on; title('Bode plot of L_2')
figure(4); nyquist(L2); grid on; axis([-2 0.5 -2 2]); title('Nyquist plot of L_2 near -1')
fprintf('C+ = %.2f rad/m puts the cart pole at -2.3\n', k23);

function sr = cartPole(k, L)
p  = pole(feedback(k*L, 1));
sr = max(real(p(abs(imag(p)) < 1e-6 & abs(p) < 10)));
end
% closed-loop 0.3 m step with proportional C+ (exact delay)
figure(5); hold on; grid on
for Cp = [1 1.64 2]
    step(0.3*feedback(Cp*L2, 1), 5)
end
yline([0.297 0.303], 'r--'); xline(2, 'k:')
legend('C^+ = 1', 'C^+ = 1.64', 'C^+ = 2'); title('Closed-loop step response (P)')
stepinfo(0.3*feedback(1.64*L2, 1), 'SettlingTimeThreshold', 0.01)