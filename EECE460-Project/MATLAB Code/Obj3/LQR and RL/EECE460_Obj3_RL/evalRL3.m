P = load('rl3_policy.mat');
fprintf('average episode reward on new episodes: LQR + I %.2f | RL %.2f (higher is better)\n', ...
    runEpisodes('lqr', 7), runEpisodes(P, 7));
tests = {0.30,'nominal',0; -0.30,'nominal',0; 0.05,'nominal',0; 0.30,'combined',0; 0.30,'worst',0; 0,'nominal',15};
fprintf('%-28s | %-56s | %s\n', 'test', 'LQR + I', 'RL');
for k = 1:size(tests,1)
    [mL, xL, thL, t] = stepTest('lqr', tests{k,:});
    [mR, xR, thR]    = stepTest(P,     tests{k,:});
    fprintf('r %5.2f m, %-8s, th0 %2d deg | ts %.2f s, fin %5.1f mm, th %4.1f deg, ts_th %.2f s, flips %2d | ts %.2f s, fin %5.1f mm, th %4.1f deg, ts_th %.2f s, flips %2d\n', ...
        tests{k,1}, tests{k,2}, tests{k,3}, mL, mR);
    if k == 1 || k == 5 || k == 6
        figure('Name', sprintf('Test %d', k));  tiledlayout(2,1);
        nexttile; plot(t, xL*1e3, 'b', t, xR*1e3, 'r'); grid on; ylabel('x (mm)'); legend('LQR + I', 'RL', 'Location', 'best');
        title(sprintf('Simulated: r = %.2f m, %s cart, start swing %d deg', tests{k,1}, tests{k,2}, tests{k,3}));
        nexttile; plot(t, thL, 'b', t, thR, 'r'); grid on; ylabel('\theta (deg)'); xlabel('t (s)'); yline([-3 3], 'k:');
        exportgraphics(gcf, sprintf('rl3_vs_lqr_test%d.png', k));
    end
end
function a = act(P, o, S)
if ischar(P)            % LQR + band integrator, same chain as on the rig
    K = [875 234.6564 -373.0163 6.9427];  Ki = 1000;
    a = max(min((K(1)*0.3*o(1) - K(2)*0.8*o(2) - K(3)*0.35*o(3) - K(4)*3*o(4) + Ki*S.I)/80, 1), -1);
else                    % the network, no exploration noise
    a = tanh(P.W3*max(P.W2*max(P.W1*o + P.b1, 0) + P.b2, 0) + P.b3);
end
end
function R = runEpisodes(P, seed)
s = rng;  rng(seed);  R = 0;
for i = 1:100
    [o, S] = gantry3Reset();
    for k = 1:400
        [o, r, d, S] = gantry3Step(act(P, o, S), S);  R = R + r;
        if d, break; end
    end
end
R = R/100;  rng(s);
end
function [m, x, th, t] = stepTest(P, rf, mode, th0)
[o, S] = gantry3Reset(rf, mode, th0);  N = 400;  x = zeros(N,1);  th = x;  a = x;
for k = 1:N
    a(k) = act(P, o, S);  [o, ~, ~, S] = gantry3Step(a(k), S);  x(k) = S.x;  th(k) = rad2deg(S.th);
end
t = (1:N)'*0.01;
kk = find(abs(x - rf) > 0.003, 1, 'last');
if isempty(kk), tsx = 0; elseif kk == N, tsx = NaN; else, tsx = t(kk+1); end
jj = find(abs(th) > 3, 1, 'last');
if isempty(jj), tst = 0; elseif jj == N, tst = NaN; else, tst = t(jj+1); end
an = a(abs(a) > 0.05);  flips = sum(abs(diff(sign(an))) > 0);
m = [tsx, (rf - x(end))*1e3, max(abs(th)), tst, flips];
end
