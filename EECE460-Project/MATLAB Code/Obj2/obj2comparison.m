%% EECE 460 - Objective 2: plot Run 3 and compare it with Runs 1 and 2
%  Put this in the same folder as obj2_PD_run1.mat, obj2_PD_run2.mat and
%  obj2_PD_run3.mat (subfolders are fine). Base MATLAB only.
%  ScopeData2 = cart position (m), ScopeData3 = theta (deg), ScopeData4 = command (%)
clear; clc; close all

runs  = {'obj2_PD_run1','obj2_PD_run2','obj2_PD_run3'};
names = {'Run 1 (tight, 30% boost)','Run 2 (tight, PD only)','Run 3 (loose, 11% boost)'};
rest  = [-0.7 -0.09 -0.5];          % resting angle of each run (deg)

%% Figure 1 - Run 3 overview
[t,x,th,u] = loadRun(runs{3});
m = t > 43;
figure('Name','Run 3 overview','Position',[100 100 1100 700]);
ax1 = subplot(3,1,1);
patch([t(find(m,1)) t(end) t(end) t(find(m,1))],[-3 -3 3 3],[0.85 0.95 0.85],'EdgeColor','none'); hold on
plot(t(m),th(m),'LineWidth',1.2); grid on; ylabel('\theta (deg)'); ylim([-185 185])
title('Run 3: loosened belt + 11% boost')
xline([43.6 45.6],'r:'); xline([50.9 51.6],'r:');
text(44.6,165,'excluded: cart blocked','Color','r','HorizontalAlignment','center','FontSize',8)
text(51.25,165,'excluded: over the top','Color','r','HorizontalAlignment','center','FontSize',8)
ax2 = subplot(3,1,2); plot(t(m),x(m)*1000,'LineWidth',1.2); grid on; ylabel('cart x (mm)')
ax3 = subplot(3,1,3); plot(t(m),u(m),'LineWidth',1.2); grid on; ylabel('command u (%)'); xlabel('t (s)')
linkaxes([ax1 ax2 ax3],'x')

%% Figure 2 - aligned taps
% peak times of the taps used in the comparison
small = {1, 25.47, 3;  2, 26.97, 3;  3, 57.55, 3};          % 40-60 deg taps
large = {1, 7.49, 3;   2, 4.51, 3;   3, 48.95, 1.84;  3, 62.11, 3};
figure('Name','Runs compared','Position',[100 100 1300 450]);

subplot(1,2,1); hold on; grid on
for k = 1:size(small,1)
    [tt,y,pk] = tapSegment(runs{small{k,1}}, small{k,2}, small{k,3}, rest(small{k,1}));
    plot(tt,y,'LineWidth',1.4,'DisplayName',sprintf('%s, %.0f° tap',names{small{k,1}},pk));
end
yline([-3 3],'g--','HandleVisibility','off'); xline(1.5,'k--','1.5 s spec','HandleVisibility','off');
xlabel('time after peak (s)'); ylabel('\theta (deg)'); title('40-60° taps, aligned at the peak'); legend

subplot(1,2,2); hold on; grid on
for k = 1:size(large,1)
    [tt,y,pk] = tapSegment(runs{large{k,1}}, large{k,2}, large{k,3}, rest(large{k,1}));
    plot(tt,100*y/pk,'LineWidth',1.4,'DisplayName',sprintf('%s, %.0f° tap',names{large{k,1}},pk));
end
xline(1.5,'k--','1.5 s spec','HandleVisibility','off');
xlabel('time after peak (s)'); ylabel('\theta / peak (%)'); title('Large taps, normalised to the peak'); legend

%% Metrics for every Run 3 tap (same definitions as the doc)
fprintf('Run 3 taps\n%8s %9s %7s %6s %8s %8s %10s\n','peak','overshoot','zeta','2nd','Ts3','rise','travel');
taps3 = [48.95 50.80; 55.04 57.25; 57.55 61.70; 62.11 66.77];   % [peak time, end of window]
for k = 1:size(taps3,1)
    M = tapMetrics(runs{3}, taps3(k,1), taps3(k,2), rest(3));
    fprintf('%7.0f° %8.1f%% %7.2f %5.1f%% %7.2fs %7.2fs %8.0fmm\n', M.peak, M.os, M.zeta, M.os2, M.ts3, M.rise, M.travel);
end

%% ---------- local functions ----------
function [t,x,th,u] = loadRun(name)
    here = fileparts(mfilename('fullpath'));
    hits = [dir(fullfile(pwd,'**',[name '.mat'])); dir(fullfile(here,'**',[name '.mat']))];
    if isempty(hits), error('Could not find %s.mat under %s', name, pwd); end
    S  = load(fullfile(hits(1).folder, hits(1).name));
    t  = double(S.ScopeData2.time(:));
    x  = double(S.ScopeData2.signals.values(:));
    th = double(S.ScopeData3.signals.values(:));
    u  = double(S.ScopeData4.signals.values(:));
    n  = min([numel(t) numel(x) numel(th) numel(u)]);
    t = t(1:n); x = x(1:n); th = th(1:n); u = u(1:n);
end

function [tt,y,pk] = tapSegment(name, tPeak, dur, rest0)
    [t,~,th] = loadRun(name);
    e = th - rest0;
    [~,i] = min(abs(t - tPeak));
    w = max(i-20,1):min(i+20,numel(t));
    [~,j] = max(abs(e(w))); i = w(j);
    idx = i:min(i+round(dur/0.01)-1, numel(t));
    y  = e(idx)*sign(e(i));          % flip so every tap starts positive
    tt = t(idx) - t(i);
    pk = abs(e(i));
end

function M = tapMetrics(name, tPeak, tEnd, rest0)
    [t,x,th] = loadRun(name);
    e = th - rest0;
    [~,i] = min(abs(t - tPeak));
    w = max(i-15,1):i+15; [~,j] = max(abs(e(w))); i = w(j);
    iEnd = find(t >= tEnd, 1); if isempty(iEnd), iEnd = numel(t); end
    y  = e(i:iEnd)*sign(e(i)); tt = t(i:iEnd) - t(i); pk = y(1);
    % first opposite-side extreme, then next same-side extreme (prominence 2 deg)
    [~,locNeg] = findLocalPeaks(-y); [~,locPos] = findLocalPeaks(y);
    reb  = -y(locNeg(1))/pk;
    pos2 = locPos(locPos > locNeg(1));
    M.peak = pk;
    M.os   = 100*reb;
    M.zeta = -log(reb)/sqrt(pi^2 + log(reb)^2);
    if isempty(pos2), M.os2 = NaN; else, M.os2 = 100*y(pos2(1))/pk; end
    o3 = find(abs(y) > 3, 1, 'last'); M.ts3 = tt(o3);
    M.rise = tt(find(y < 0.1*pk,1)) - tt(find(y < 0.9*pk,1));
    xs = x(max(i-40,1):iEnd); M.travel = 1000*(max(xs) - min(xs));
end

function [v,loc] = findLocalPeaks(y)
    % simple peak finder (no toolbox): local maxima at least 2 deg above both neighbours' valleys
    d = diff(y); loc = find(d(1:end-1) > 0 & d(2:end) <= 0) + 1;
    keep = false(size(loc));
    for k = 1:numel(loc)
        left  = y(max(loc(k)-40,1):loc(k));  right = y(loc(k):min(loc(k)+40,numel(y)));
        keep(k) = y(loc(k)) - max(min(left),min(right)) > 2;
    end
    loc = loc(keep); v = y(loc);
end