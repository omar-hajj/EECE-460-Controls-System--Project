files = dir('sysid_step_*.mat');
res = zeros(numel(files), 3);                       % [A  v_ss  tau]
for i = 1:numel(files)
    S = load(files(i).name);
    t = S.ScopeData2.time;  x = S.ScopeData2.signals.values(:);  u = S.ScopeData4.signals.values(:);
    [~, im] = max(abs(u));  A = u(im);              % step amplitude (%)
    on = find(u == A);  k = on(1):on(end);          % samples while the step is applied
    tt = t(k) - t(k(1));  xx = x(k);
    h = tt > tt(end)/2;  pf = polyfit(tt(h), xx(h), 1);  vss = pf(1);
    % time constant = time for the speed to reach 63.2 % of v_ss (first-order lag)
    v = movmean(gradient(xx, tt), 5);
    tau = tt(find(abs(v) >= 0.632*abs(vss), 1));
    res(i,:) = [A vss tau];
end
res = sortrows(res, 1);
disp(array2table(res, 'VariableNames', {'A_pct','vss_m_per_s','tau_s'}));

M  = [res(:,1), -sign(res(:,1))];
p  = M \ res(:,2);
Ku = p(1);  u0k = p(2)/Ku;  tau = median(res(:,3));
fprintf('\nKu = %.5f (m/s)/%%   kinetic dead zone u0 = %.1f %%   tau = %.0f ms (median)\n', Ku, u0k, 1000*tau);
fprintf('Plant: X/U = %.4f / ( s (%.3f s + 1) ) = %.4f / ( s (s + %.2f) )\n', Ku, tau, Ku/tau, 1/tau);
rf = dir('sysid_ramp_*.mat');
fprintf('\nBreakaway from the ramps:\n');
for i = 1:numel(rf)
    S = load(rf(i).name);
    x = S.ScopeData2.signals.values(:);  u = S.ScopeData4.signals.values(:);
    j = find(abs(x - x(1)) > 0.0005, 1);          % first 0.5 mm of motion
    fprintf('  %-22s starts moving at u = %+5.1f %%\n', rf(i).name, u(j));
end
figure; plot(res(:,1), res(:,2), 'o', 'MarkerFaceColor', 'b'); hold on; grid on;
Af = linspace(-100, 100, 401);  plot(Af, Ku*(Af - u0k*sign(Af)), 'r-');
xlabel('duty cycle u (%)'); ylabel('steady speed (m/s)'); legend('steps','dead-zone line fit','Location','northwest');
title(sprintf('Ku = %.4f (m/s)/%%, dead zone %.1f %%', Ku, u0k));
exportgraphics(gcf, 'sysid_speed_vs_duty.png');
