function [obs, S] = gantryReset(r, nominal)

if nargin < 2, nominal = false; end
if nominal
    S.Ku = 0.0086; S.tau = 0.072; S.u0k = 12.2; S.ub = 17; S.d = 0;
else
    S.Ku  = 0.0086*(0.9 + 0.2*rand);     % gain +-10 %
    S.tau = 0.072*(0.85 + 0.3*rand);     % time constant +-15 %
    S.u0k = 11 + 2.5*rand;               % moving dead zone 11-13.5 %
    S.ub  = 16 + 2*rand;                 % breakaway (stiction) 16-18 %
    S.d   = randi([0 1]);                % extra 0 or 10 ms delay
end
if nargin < 1 || isempty(r)
    r = sign(rand - 0.5)*(0.02 + 0.33*rand);   % target 2-35 cm, either direction
end
S.r = r;
S.x = 0; S.v = 0; S.stuck = true;        % cart at rest at the start
S.xm1 = 0; S.vhat = 0; S.aprev = 0; S.ubuf = [0 0]; S.k = 0;
obs = [max(min(S.r/0.3, 1.5), -1.5); 0; 0];
end
