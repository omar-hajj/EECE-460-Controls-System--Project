
labels = {'P','Lead B','PI','LQR','RL'};           
firstIsPositioning = true;                         
band   = 0.003;                                    

if exist('x_log','var')                            % straight after a run: use the logs
    t = x_log.Time;  x = squeeze(x_log.Data);
    r = squeeze(r_log.Data);  u = squeeze(u_log.Data);
    % WHY interp1: if a log ran at a different rate, put everything on the x time base
    if numel(r) ~= numel(t), r = interp1(r_log.Time, r, t, 'previous', 'extrap'); end
    if numel(u) ~= numel(t), u = interp1(u_log.Time, u, t, 'previous', 'extrap'); end
    fn = ['run_' char(datetime('now','Format','ddMMM_HHmm'))];
    save([fn '.mat'], 't', 'x', 'r', 'u', 'labels');
    fprintf('data saved as %s.mat\n', fn);
else                                               % re-analysis: first load('run_xxx.mat','t','x','r','u')
    assert(exist('x','var') && exist('r','var'), 'no logs: run load(''run_xxx.mat'',''t'',''x'',''r'',''u'') first');
    fn = ['reanalysis_' char(datetime('now','Format','ddMMM_HHmm'))];
end

iStep = find(abs(diff(r)) > 0.01) + 1;             % first sample at the new reference
if isempty(iStep), error('no reference jump found in r_log'); end
% WHY: a value typed while the motor was off (cart never moved) is not a move -> drop it
e2 = [iStep; numel(t) + 1];  keep = false(size(iStep));
for m = 1:numel(iStep), kk = iStep(m):e2(m+1)-1; keep(m) = max(abs(x(kk) - x(kk(1)))) > 0.005; end
if any(~keep), fprintf('%d reference change(s) with no cart motion ignored\n', sum(~keep)); end
iStep = iStep(keep);  n = numel(iStep);
if firstIsPositioning, labels = [{'Positioning'}, labels]; end
if n ~= numel(labels)
    warning('%d moves found but %d labels given: extra moves are named "move k"', n, numel(labels));
    labels(end+1:n) = arrayfun(@(k) sprintf('move %d', k), numel(labels)+1:n, 'UniformOutput', false);
end
edges = [iStep; numel(t) + 1];

Controller = strings(n,1); From_mm = zeros(n,1); To_mm = zeros(n,1);
Wait_s = zeros(n,1); Rise_s = nan(n,1); Settle_s = nan(n,1); EndCmd_pct = zeros(n,1); Overshoot_mm = zeros(n,1); Overshoot_pct = zeros(n,1);
FinalErr_mm = zeros(n,1); Saturated_s = zeros(n,1); Flips = zeros(n,1); Pass = false(n,1);
seg = cell(n,1);
for m = 1:n
    k  = iStep(m):edges(m+1)-1;                    % samples of this move
    xk = x(k);  uk = u(k);
    im = find(abs(xk - xk(1)) > 0.002, 1);  if isempty(im), im = 1; end
    Wait_s(m) = t(k(im)) - t(k(1));
    tk = t(k) - t(k(im));                          % time from the moment the cart starts moving
    r0 = r(iStep(m)-1);  rf = r(iStep(m));  d = sign(rf - r0);  L = abs(rf - r0);
    prog = d*(xk - r0)/L;                          % 0 at the start, 1 at the target
    i10 = find(prog >= 0.1, 1);  i90 = find(prog >= 0.9, 1);
    if ~isempty(i10) && ~isempty(i90), Rise_s(m) = tk(i90) - tk(i10); end
    j = find(abs(xk - rf) > band, 1, 'last');      % last time outside the band
    if isempty(j), Settle_s(m) = 0; elseif j < numel(k), Settle_s(m) = tk(j+1); end   % NaN = never settled
    Overshoot_mm(m)  = max(0, max(d*(xk - rf)))*1000;      % past the target, in the direction of travel
    Overshoot_pct(m) = Overshoot_mm(m)/(L*1000)*100;
    FinalErr_mm(m)   = d*(rf - xk(end))*1000;              % + = stopped short, - = stopped past
    Saturated_s(m)   = sum(abs(uk(im:end)) >= 99.5)*(t(2) - t(1));   % after motion start
    EndCmd_pct(m)    = uk(end);                                       % command still applied at the end (stuck if not 0)
    un = uk(uk ~= 0);  Flips(m) = sum(abs(diff(sign(un))) > 0);
    Pass(m) = Settle_s(m) < 2 && Overshoot_pct(m) < 10 && abs(FinalErr_mm(m)) <= band*1000;
    Controller(m) = labels{m};  From_mm(m) = r0*1000;  To_mm(m) = rf*1000;
    seg{m} = struct('tk', tk, 'e', d*(rf - xk)*1000, 'u', uk, 'name', labels{m});
end
T = table(Controller, From_mm, To_mm, Wait_s, Rise_s, Settle_s, Overshoot_mm, Overshoot_pct, FinalErr_mm, EndCmd_pct, Saturated_s, Flips, Pass);
disp(T);  writetable(T, [fn '_metrics.csv']);
disp('Times run from when the cart starts moving (Wait_s = delay after the jump). Settle_s NaN = never within +-3 mm.');
disp('FinalErr + = short, - = past. EndCmd_pct not 0 = still pushing at the end, i.e. stuck.');

f1 = figure('Name','Whole run'); tiledlayout(2,1);
nexttile; plot(t, x*1000, 'b', t, r*1000, 'k:', 'LineWidth', 1.1); grid on; ylabel('x (mm)');
for m = 1:n, xline(t(iStep(m)), ':', labels{m}, 'LabelVerticalAlignment', 'bottom'); end
legend('cart','reference','Location','best'); title('Objective 1: one move per controller');
nexttile; plot(t, u); grid on; ylabel('u (%)'); xlabel('t (s)');
for m = 1:n, xline(t(iStep(m)), ':'); end
exportgraphics(f1, [fn '_whole.png']);
f2 = figure('Name','Moves compared'); tiledlayout(2,1);
ax1 = nexttile; hold on; ax2 = nexttile; hold on;
for m = 1:n
    plot(ax1, seg{m}.tk, seg{m}.e, 'LineWidth', 1.2, 'DisplayName', seg{m}.name);
    plot(ax2, seg{m}.tk, seg{m}.e, 'LineWidth', 1.2, 'DisplayName', seg{m}.name);
end
grid(ax1,'on'); ylabel(ax1,'distance to target (mm)'); title(ax1,'All moves from motion start (direction removed)');
legend(ax1,'Location','northeast'); xlim(ax1,[0 4]);
yline(ax2, [-3 3], 'k--', 'HandleVisibility', 'off'); grid(ax2,'on'); ylim(ax2,[-15 15]); xlim(ax2,[0 4]);
ylabel(ax2,'mm (+ short, - past)'); xlabel(ax2,'time since the cart started moving (s)'); title(ax2,'Zoom on the +-3 mm band');
exportgraphics(f2, [fn '_compare.png']);
f3 = figure('Name','Commands'); hold on;
for m = 1:n, plot(seg{m}.tk, seg{m}.u, 'LineWidth', 1, 'DisplayName', seg{m}.name); end
grid on; xlim([0 4]); ylabel('u (%)'); xlabel('time since the cart started moving (s)'); legend('Location','best');
title('Motor command per controller');
exportgraphics(f3, [fn '_commands.png']);
fprintf('saved %s_metrics.csv and three figures (%s_whole/_compare/_commands.png)\n', fn, fn);
