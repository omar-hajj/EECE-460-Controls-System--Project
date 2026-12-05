%% make_o1_rlocus.m - root locus figure for Objective 1, subsection D
% Run in MATLAB. Saves fig_o1_rlocus.png.
% The loci are computed directly (closed-loop roots over a sweep of gain)
% instead of with rlocus(), whose R2024b chart object cannot be layered or
% combined with a shaded region and a custom legend.
b  = 0.0890;                                 % design model b/(s(s + a))
aP = 9.615;                                  % P loop:   s^2 + 9.615 s + b*Kp
aL = 20;                                     % lead loop after cancellation: s^2 + 20 s + b*Kc
K  = [linspace(0, 2000, 4000) linspace(2000, 40000, 4000)];

% both closed-loop roots of s^2 + a s + b K, as two continuous branches
br = @(a) deal((-a + sqrt(complex(a^2 - 4*b*K)))/2, (-a - sqrt(complex(a^2 - 4*b*K)))/2);
[P1, P2] = br(aP);
[L1, L2] = br(aL);
pP = roots([1 aP b*530]);                    % final P design
pL = roots([1 aL b*2290]);                   % final lead design

figure('Units','centimeters','Position',[2 2 9 8.5]);
tiledlayout(1,1, 'Padding','compact');  ax = nexttile;  hold(ax,'on');
% target region: sigma >= 2.3 and zeta >= 0.591 (|Im| <= 1.366 |Re|)
hR = patch(ax, [-2.3 -8.78 -22 -22 -8.78 -2.3], [3.14 12 12 -12 -12 -3.14], ...
           [0.85 0.9 1], 'EdgeColor','none');
plot(ax, [-22 2], [0 0], ':', 'Color', [0.5 0.5 0.5]);           % real axis
hL = plot(ax, real(L1), imag(L1), 'b-', real(L2), imag(L2), 'b-', 'LineWidth', 1);
hP = plot(ax, real(P1), imag(P1), 'k-', real(P2), imag(P2), 'k-', 'LineWidth', 1.5);
plot(ax, [0 -aP -aL], [0 0 0], 'kx', 'MarkerSize', 8, 'LineWidth', 1.2);  % open-loop poles
plot(ax, -aP, 0, 'bo', 'MarkerSize', 8);                          % lead zero on the motor pole
hM1 = plot(ax, real(pP), imag(pP), 'ks', 'MarkerFaceColor','k', 'MarkerSize', 6);
hM2 = plot(ax, real(pL), imag(pL), 'bo', 'MarkerFaceColor','b', 'MarkerSize', 6);
axis(ax, [-22 2 -12 12]);  grid(ax,'on');  box(ax,'on');  ax.Layer = 'top';
xlabel(ax, 'Real axis (s^{-1})');  ylabel(ax, 'Imaginary axis (s^{-1})');
lgd = legend(ax, [hR hP(1) hL(1) hM1(1) hM2(1)], ...
       {'targets met','P loop','lead loop','K_p = 530','K_c = 2290'}, ...
       'Orientation','horizontal', 'NumColumns', 3, 'FontSize', 7);
lgd.Layout.Tile = 'south';                   % below the plot and its x-axis label
exportgraphics(gcf, 'fig_o1_rlocus.png', 'Resolution', 300);
