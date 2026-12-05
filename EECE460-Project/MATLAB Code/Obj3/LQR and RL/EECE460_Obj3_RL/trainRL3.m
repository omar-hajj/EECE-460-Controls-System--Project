seed = 2;  episodes = 800;  check = 25;        
gamma = 0.99;  tau = 5e-3;  B = 256;           
lrA = 1e-4;  lrC = 1e-3;                       
tsig = 0.1;  tclip = 0.25;                     
noiseLevels = [0.15 0.10 0.06 0.04];           
rng(seed);
gradCheck();
if exist('rl3_policy.mat', 'file')
    bk = ['rl3_policy_backup_' datestr(now, 'ddmmm_HHMM') '.mat'];
    movefile('rl3_policy.mat', bk);
    fprintf('existing rl3_policy.mat renamed to %s\n', bk);
end
R_none = scorePolicy([]);  R_lqr = scorePolicy('lqr');
fprintf('baselines (same 100 random episodes): do nothing %.2f | LQR + I %.2f\n', R_none, R_lqr);
Act = initNet([6 64 64 1]);  C1 = initNet([7 64 64 1]);  C2 = initNet([7 64 64 1]);
ActT = Act;  C1t = C1;  C2t = C2;
MA = initAdam(Act);  M1 = initAdam(C1);  M2 = initAdam(C2);
N = episodes*400;
O = zeros(6, N);  A = zeros(1, N);  R = zeros(1, N);  O2 = zeros(6, N);  D = zeros(1, N);
n = 0;  upd = 0;  best = -Inf;  nchunk = episodes/check;
logE = (1:nchunk)*check;  logTr = nan(1, nchunk);  logSc = nan(1, nchunk);
fig = figure('Name', 'Objective 3 TD3 training (plain MATLAB)');
t0 = tic;
for c = 1:nchunk
    sig = noiseLevels(min(4, 1 + floor(4*(c - 1)/nchunk)));
    tc = tic;  tr = zeros(1, check);
    for ep = 1:check
        [o, S] = gantry3Reset();  tot = 0;
        for k = 1:400
            a = min(max(actorAct(Act, o) + sig*randn, -1), 1);       % act, plus exploration noise
            [o2, r, d, S] = gantry3Step(a, S);  tot = tot + r;
            n = n + 1;  O(:, n) = o;  A(n) = a;  R(n) = r;  O2(:, n) = o2;  D(n) = d;
            o = o2;
            if n >= B                                                % one TD3 learning step
                idx = randi(n, 1, B);                                % 256 random memories
                bo = O(:, idx);  ba = A(idx);  br = R(idx);  bo2 = O2(:, idx);  bd = D(idx);
                % target: y = r + 0.99 (1 - done) min(Q1t, Q2t) at a smoothed next action
                a2 = mlpForward(ActT, bo2, true) + min(max(tsig*randn(1, B), -tclip), tclip);
                a2 = min(max(a2, -1), 1);
                y = br + gamma*(1 - bd).*min(mlpForward(C1t, [bo2; a2], false), mlpForward(C2t, [bo2; a2], false));
                % critics: one Adam step on the mean of (Q - y)^2
                X = [bo; ba];
                [q, K1] = mlpForward(C1, X, false);  g = mlpBackward(C1, K1, 2*(q - y)/B, false);  [C1, M1] = adamStep(C1, g, M1, lrC);
                [q, K2] = mlpForward(C2, X, false);  g = mlpBackward(C2, K2, 2*(q - y)/B, false);  [C2, M2] = adamStep(C2, g, M2, lrC);
                upd = upd + 1;
                if mod(upd, 2) == 0                                  % every 2nd step: actor + slow copies
                    [ap, KA] = mlpForward(Act, bo, true);
                    [~, KQ] = mlpForward(C1, [bo; ap], false);
                    dX = inputGrad(C1, KQ, -ones(1, B)/B);           % d(-mean Q1)/d[obs; action]
                    g = mlpBackward(Act, KA, dX(7, :), true);        % chain rule into the actor
                    [Act, MA] = adamStep(Act, g, MA, lrA);
                    ActT = softUpdate(ActT, Act, tau);  C1t = softUpdate(C1t, C1, tau);  C2t = softUpdate(C2t, C2, tau);
                end
            end
            if d, break; end
        end
        tr(ep) = tot;
    end
    P = Act;  sc = scorePolicy(P);  logTr(c) = mean(tr);  logSc(c) = sc;
    msg = sprintf('episodes %3d: noise %.2f | training reward %6.2f | policy score %6.2f (LQR %.2f) | %.1f min', ...
        c*check, sig, logTr(c), sc, R_lqr, toc(tc)/60);
    if sc > best
        best = sc;  save('rl3_policy.mat', '-struct', 'P', '-v7');
        msg = [msg '  -> new best, saved rl3_policy.mat'];
    end
    disp(msg);
    if c == 1, fprintf('   (about %.0f min in total at this speed)\n', toc(t0)/60*nchunk); end
    save('rl3_fast_log.mat', 'logE', 'logTr', 'logSc', 'R_lqr', 'R_none', '-v7');
    figure(fig);  plot(logE, logTr, 'o-', logE, logSc, 's-', 'LineWidth', 1.2);  hold on;
    yline(R_lqr, 'k--', 'LQR + I');  yline(R_none, 'k:', 'do nothing');  hold off;  grid on;
    xlabel('episodes');  ylabel('average episode reward');
    legend('training (with noise)', 'policy score (no noise)', 'Location', 'southeast');
    title('Objective 3 TD3 training (plain MATLAB)');  drawnow;
end
fprintf('done in %.0f min. Best policy score %.2f (LQR + I %.2f), saved in rl3_policy.mat. Now run evalRL3.m\n', ...
    toc(t0)/60, best, R_lqr);
exportgraphics(fig, 'rl3_training_fast.png');
function net = initNet(s)
f = {'W1', 'b1', 'W2', 'b2', 'W3', 'b3'};
for i = 1:3
    lim = sqrt(6/(s(i) + s(i+1)));
    net.(f{2*i-1}) = (2*rand(s(i+1), s(i)) - 1)*lim;
    net.(f{2*i})   = zeros(s(i+1), 1);
end
end

function M = initAdam(net)
f = fieldnames(net);
for i = 1:numel(f)
    M.m.(f{i}) = zeros(size(net.(f{i})));  M.v.(f{i}) = zeros(size(net.(f{i})));
end
M.t = 0;
end

function a = actorAct(P, o)
a = tanh(P.W3*max(P.W2*max(P.W1*o + P.b1, 0) + P.b2, 0) + P.b3);
end

function [out, K] = mlpForward(net, X, isTanh)
H1 = max(net.W1*X + net.b1, 0);
H2 = max(net.W2*H1 + net.b2, 0);
out = net.W3*H2 + net.b3;
if isTanh, out = tanh(out); end
if nargout > 1, K.X = X;  K.H1 = H1;  K.H2 = H2;  K.out = out; end
end

function g = mlpBackward(net, K, dOut, isTanh)
if isTanh, dZ3 = dOut.*(1 - K.out.^2); else, dZ3 = dOut; end
g.W3 = dZ3*K.H2';  g.b3 = sum(dZ3, 2);
dZ2 = (net.W3'*dZ3).*(K.H2 > 0);
g.W2 = dZ2*K.H1';  g.b2 = sum(dZ2, 2);
dZ1 = (net.W2'*dZ2).*(K.H1 > 0);
g.W1 = dZ1*K.X';   g.b1 = sum(dZ1, 2);
end

function dX = inputGrad(net, K, dOut)
dZ2 = (net.W3'*dOut).*(K.H2 > 0);
dZ1 = (net.W2'*dZ2).*(K.H1 > 0);
dX = net.W1'*dZ1;
end

function [net, M] = adamStep(net, g, M, lr)
M.t = M.t + 1;  b1c = 1 - 0.9^M.t;  b2c = 1 - 0.999^M.t;
f = {'W1', 'b1', 'W2', 'b2', 'W3', 'b3'};
for i = 1:6
    gi = g.(f{i});
    if f{i}(1) == 'W', gi = gi + 1e-4*net.(f{i}); end
    m = 0.9*M.m.(f{i}) + 0.1*gi;
    v = 0.999*M.v.(f{i}) + 0.001*gi.^2;
    w = net.(f{i}) - lr*(m/b1c)./(sqrt(v/b2c) + 1e-8);
    if mod(M.t, 50) == 0                 % numbers below ~1e-308 make the CPU very slow
        m(abs(m) < 1e-30) = 0;  v(v < 1e-30) = 0;  w(abs(w) < 1e-30) = 0;
    end
    M.m.(f{i}) = m;  M.v.(f{i}) = v;  net.(f{i}) = w;
end
end

function T = softUpdate(T, net, tau)
f = {'W1', 'b1', 'W2', 'b2', 'W3', 'b3'};
for i = 1:6
    x = (1 - tau)*T.(f{i}) + tau*net.(f{i});
    x(abs(x) < 1e-30) = 0;
    T.(f{i}) = x;
end
end

function Rm = scorePolicy(P)
K = [875 234.6564 -373.0163 6.9427];  Ki = 1000;
s = rng;  rng(123);  Rm = 0;
for i = 1:100
    [o, S] = gantry3Reset();
    for k = 1:400
        if isempty(P)
            a = 0;
        elseif ischar(P)
            a = max(min((K(1)*0.3*o(1) - K(2)*0.8*o(2) - K(3)*0.35*o(3) - K(4)*3*o(4) + Ki*S.I)/80, 1), -1);
        else
            a = actorAct(P, o);
        end
        [o, r, d, S] = gantry3Step(a, S);  Rm = Rm + r;
        if d, break; end
    end
end
Rm = Rm/100;  rng(s);
end

function gradCheck()
s = rng;  rng(1);
net = initNet([7 5 4 1]);  net.b1 = randn(5, 1);  net.b2 = randn(4, 1);  net.b3 = randn;
X = randn(7, 3);  w = randn(1, 3);  err = 0;  h = 1e-6;
f = {'W1', 'b1', 'W2', 'b2', 'W3', 'b3'};
for isTanh = [true false]
    [~, K] = mlpForward(net, X, isTanh);  g = mlpBackward(net, K, w, isTanh);
    for i = 1:6
        Pp = net;  Pp.(f{i})(1) = Pp.(f{i})(1) + h;  fp = sum(w.*mlpForward(Pp, X, isTanh));
        Pm = net;  Pm.(f{i})(1) = Pm.(f{i})(1) - h;  fm = sum(w.*mlpForward(Pm, X, isTanh));
        err = max(err, abs((fp - fm)/(2*h) - g.(f{i})(1)));
    end
end
[~, K] = mlpForward(net, X, false);  dX = inputGrad(net, K, w);
Xp = X;  Xp(7, 2) = Xp(7, 2) + h;  Xm = X;  Xm(7, 2) = Xm(7, 2) - h;
err = max(err, abs((sum(w.*mlpForward(net, Xp, false)) - sum(w.*mlpForward(net, Xm, false)))/(2*h) - dX(7, 2)));
rng(s);
fprintf('self-check: largest gradient error %.1e (must be below 1e-6)\n', err);
assert(err < 1e-6, 'gradient self-check failed: do not use this trainer');
end

