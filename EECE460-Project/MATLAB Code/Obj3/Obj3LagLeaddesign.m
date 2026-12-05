%% Objective 3 - lag-lead outer loop (root locus + frequency response)
clear; clc; close all
s = tf('s'); Td = 0.01; N = 50;
Cf  = 224.0 + 23.61*N*s/(s+N);                              % inner PD (%/rad)
Gx0 = 0.08929/(s*(s+9.642));  Gt0 = -0.4460*s/((s+9.642)*(s^2+0.434*s+49));
Gx  = 0.2005/(s*(s+27.96));   Gt  = -0.970*s/((s+27.96)*(s^2+0.327*s+47.44));
L20 = minreal(zpk((224+23.61*s)*Gx0/(1 - (224+23.61*s)*Gt0)));  % design model, ideal PD, no delay
Gx0.InputDelay = Td; Gt0.InputDelay = Td; Gx.InputDelay = Td; Gt.InputDelay = Td;
L2d = Gx0*feedback(Cf, Gt0, +1);  L2c = Gx*feedback(Cf, Gt, +1);

C  = 5.017*(s+10.05)*(s+0.01)/((s+40)*(s+0.0005));          % lead * lag
F  = 0.9953*(s+0.01005)/(s+0.01);                           % reference prefilter
Cz = c2d(C, Td, 'zoh'), Fz = c2d(F, Td, 'zoh')              % rig coefficients
pcl = rlocus(C*L20, 1)                                      % closed-loop poles at the design gain

figure(1); rlocus(C*L20); hold on; plot(real(pcl), imag(pcl), 'rs', 'MarkerSize', 8)
sgrid(0.591, []); xline(-2.3, 'r--'); axis([-15 2 -10 10])
title('Root locus of C^+L_2 (lag-lead)')                    % export: LLRootlocusobj3.png
figure(2); margin(C*L2d); grid on; title('Lag-lead C^+L_2')  % export: LLBodeobj3.png
allmargin(C*L2c)                                            % combined-model margins