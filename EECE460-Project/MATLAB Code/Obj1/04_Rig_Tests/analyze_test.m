
ctrl = 'P';                                        
band = 0.003;                                      

if exist('x_log','var')                            % straight after a run: use the logs
    t = x_log.Time;  x = squeeze(x_log.Data);
    r = squeeze(r_log.Data);  u = squeeze(u_log.Data);
    % WHY interp1: if a log ran at a different rate, put everything on the x time base
    if numel(r) ~= numel(t), r = interp1(r_log.Time, r, t, 'previous', 'extrap'); end
    if numel(u) ~= numel(t), u = interp1(u_log.Time, u, t, 'previous', 'extrap'); end
    fn = ['run_' ctrl '_' char(datetime('now','Format','ddMMM_HHmm'))];
    save([fn '.mat'], 't', 'x', 'r', 'u', 'ctrl');
    fprintf('data saved as %s.mat\n', fn);
else                                               % re-analysis: clear, load('run_xxx.mat'), set ctrl, F5
    assert(exist('x','var') && exist('r','var'), 'no logs: run load(''run_xxx.mat'') first');
    fn = ['reanalysis_' ctrl '_' char(datetime('now','Format','ddMMM_HHmm'))];
end

iAll = find(abs(diff(r)) > 0.01) + 1;              % first sample at each new reference
if isempty(iAll), error('no reference jump found in r_log'); end
eAll = [iAll; numel(t) + 1];                       % each move lasts until the next reference change
r0 = r(iAll - 1);  rf = r(iAll);                   % reference before and after each change
moved = false(size(iAll));
for m = 1:numel(iAll), kk = iAll(m):eAll(m+1)-1; moved(m) = max(abs(x(kk) - x(kk(1)))) > 0.005; end
isTest = abs(r0 + rf) < 0.005 & moved;
fprintf('%d test moves, %d positioning moves, %d reference changes without motion\n', ...
        sum(isTest), sum(~isTest & moved), sum(~moved));
idx = find(isTest);  n = numel(idx);
if n == 0, error('no symmetric (-a -> +a) moves found: check the reference values'); end

Controller = strings(n,1); Move = strings(n,1); Dist_mm = zeros(n,1); From_mm = zeros(n,1); To_mm = zeros(n,1);
Wait_s = zeros(n,1); Rise_s = nan(n,1); Settle_s = nan(n,1); Overshoot_mm = zeros(n,1); Overshoot_pct = zeros(n,1);
FinalErr_mm = zeros(n,1); EndCmd_pct = zeros(n,1); Saturated_s = zeros(n,1); Flips = zeros(n,1); Pass = false(n,1);
seg = cell(n,1);
for m = 1:n
    a  = idx(m);
    k  = iAll(a):eAll(a+1)-1;                      % samples of this move
    xk = x(k);  uk = u(k);
    % WHY motion start: if the motor is enabled after the reference jump, the wait is not the controller's time
    im = find(abs(xk - xk(1)) > 0.002, 1);  if isempty(im), im = 1; end
    Wait_s(m) = t(k(im)) - t(k(1));
    tk = t(k) - t(k(im));                          % time from the moment the cart starts moving
    d  = sign(rf(a) - r0(a));  L = abs(rf(a) - r0(a));
    prog = d*(xk - r0(a))/L;                       % 0 at the start, 1 at the target
    i10 = find(prog >= 0.1, 1);  i90 = find(prog >= 0.9, 1);
    if ~isempty(i10) && ~isempty(i90), Rise_s(m) = tk(i90) - tk(i10); end
    j = find(abs(xk - rf(a)) > band, 1, 'last');   % last time outside the band
    if isempty(j), Settle_s(m) = 0; elseif j < numel(k), Settle_s(m) = tk(j+1); end   % NaN = never settled
    Overshoot_mm(m)  = max(0, max(d*(xk - rf(a))))*1000;  % past the target, in the direction of travel
    Overshoot_pct(m) = Overshoot_mm(m)/(L*1000)*100;
    FinalErr_mm(m)   = d*(rf(a) - xk(end))*1000;          % + = stopped short, - = stopped past
    Saturated_s(m)   = sum(abs(uk(im:end)) >= 99.5)*(t(2) - t(1));
    EndCmd_pct(m)    = uk(end);                           % not 0 = still pushing at the end, i.e. stuck
    un = uk(uk ~= 0);  Flips(m) = sum(abs(diff(sign(un))) > 0);
    Pass(m) = Settle_s(m) < 2 && Overshoot_pct(m) < 10 && abs(FinalErr_mm(m)) <= band*1000;
    Dist_mm(m) = round(L*1000);
    if d > 0, sgn = '+'; else, sgn = '-'; end
    Move(m) = sprintf('%d mm %s', Dist_mm(m), sgn);  Controller(m) = ctrl;
    From_mm(m) = r0(a)*1000;  To_mm(m) = rf(a)*1000;
    seg{m} = struct('tk', tk, 'e', d*(rf(a) - xk)*1000, 'u', uk, 'name', char(Move(m)));
end
T = table(Controller, Move, From_mm, To_mm, Wait_s, Rise_s, Settle_s, Overshoot_mm, Overshoot_pct, ...
          FinalErr_mm, EndCmd_pct, Saturated_s, Flips, Pass);
disp(T);  writetable(T, [fn '_metrics.csv']);
fprintf('%s: %d of %d moves pass (settle < 2 s, overshoot < 10 %%, final error within +-3 mm)\n', ctrl, sum(Pass), n);
disp('Times run from when the cart starts moving. Settle_s NaN = never within +-3 mm. FinalErr + = short, - = past.');

f1 = figure('Name',['Whole run - ' ctrl]); tiledlayout(2,1);
nexttile; plot(t, x*1000, 'b', t, r*1000, 'k:', 'LineWidth', 1.1); grid on; ylabel('x (mm)');
for m = 1:n, xline(t(iAll(idx(m))), ':', char(Move(m)), 'LabelVerticalAlignment', 'bottom'); end
legend('cart','reference','Location','best'); title([ctrl ': whole run']);
nexttile; plot(t, u); grid on; ylabel('u (%)'); xlabel('t (s)');
for m = 1:n, xline(t(iAll(idx(m))), ':'); end
exportgraphics(f1, [fn '_whole.png']);
Ls = unique(Dist_mm)';  nc = numel(Ls);
f2 = figure('Name',['Moves by distance - ' ctrl]); tiledlayout(2, nc);
for c = 1:nc
    ms = find(Dist_mm' == Ls(c));
    ax = nexttile(c); hold(ax, 'on');
    for m = ms, plot(ax, seg{m}.tk, seg{m}.e, 'LineWidth', 1.2, 'DisplayName', seg{m}.name); end
    grid(ax, 'on'); xlim(ax, [0 5]); title(ax, sprintf('%s, %d mm', ctrl, Ls(c))); ylabel(ax, 'to go (mm)');
    legend(ax, 'Location', 'northeast');
    ax = nexttile(nc + c); hold(ax, 'on');
    for m = ms, plot(ax, seg{m}.tk, seg{m}.e, 'LineWidth', 1.2); end
    yline(ax, [-3 3], 'k--'); grid(ax, 'on'); xlim(ax, [0 5]); ylim(ax, [-10 10]);
    ylabel(ax, 'mm (+ short, - past)'); xlabel(ax, 's since motion start');
end
exportgraphics(f2, [fn '_compare.png']);
f3 = figure('Name',['Commands - ' ctrl]); tiledlayout(1, nc);
for c = 1:nc
    ax = nexttile; hold(ax, 'on');
    for m = find(Dist_mm' == Ls(c)), plot(ax, seg{m}.tk, seg{m}.u, 'LineWidth', 1, 'DisplayName', seg{m}.name); end
    grid(ax, 'on'); xlim(ax, [0 5]); title(ax, sprintf('%s, %d mm', ctrl, Ls(c)));
    ylabel(ax, 'u (%)'); xlabel(ax, 's since motion start'); legend(ax, 'Location', 'best');
end
exportgraphics(f3, [fn '_commands.png']);
fprintf('saved %s_metrics.csv and three figures (%s_whole/_compare/_commands.png)\n', fn, fn);
