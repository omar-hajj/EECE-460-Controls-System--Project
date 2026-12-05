function [obs, rew, done, S] = gantry3Step(a, S)
Ts = 0.01;  dt = 0.001;  g = 9.81;
enc = 0.040/(4*11*6.3);  tq = deg2rad(0.0879);
a = max(min(double(a(1)), 1), -1);  vc = 80*a;
if abs(vc) < 3, u = 0; else, u = vc + 20*sign(vc); end
u = max(min(u, 100), -100);
S.ubuf = [u S.ubuf(1:end-1)];  ua = S.ubuf(1 + S.d);   
c = S.W/g;  dd = 2*S.zeta*sqrt(S.W);                   
for j = 1:round(Ts/dt)                                  
    if S.stuck && abs(ua) > S.Fs, S.stuck = false; end  
    if S.stuck
        acc = -S.v/dt;  vn = 0;
    else
        v = S.v;  sv = sign(v);  if sv == 0, sv = sign(ua); end
        F = sv*(S.Fc + (S.Fs - S.Fc)*exp(-(abs(v)/0.03)^2));   % friction, highest near standstill
        acc = (S.Ku*(ua - F) - v)/S.tau;  vn = v + dt*acc;
        if (v ~= 0 && sign(vn) ~= sign(v) && abs(ua) <= S.Fs) || (v == 0 && sign(vn) ~= sign(ua))
            acc = -v/dt;  vn = 0;  S.stuck = true;               % stops and sticks
        end
    end
    al = -S.W*sin(S.th) - dd*S.om - c*cos(S.th)*acc;            % nonlinear pendulum
    S.om = S.om + dt*al;  S.th = S.th + dt*S.om;
    S.v = vn;  S.x = S.x + dt*S.v;
end
xm = round(S.x/enc)*enc;  thm = round(S.th/tq)*tq;              % what the sensors report
vh = (xm - S.xm1)/Ts;  wh = (thm - S.thm1)/Ts;  S.xm1 = xm;  S.thm1 = thm;
e = S.r - xm;  et = S.r - S.x;
if abs(e) >= 0.010, S.I = 0; else, S.I = S.I + 0.01*e; end     % band integrator, as in the LQR
% Reward = -(LQR cost, same Bryson limits) + spec bonuses - chatter penalty
cost = (et/0.08)^2 + (S.v/0.5)^2 + (S.th/0.1745)^2 + (S.om/8)^2 + (vc/70)^2;
inband = abs(et) < 0.003 && abs(S.th) < 0.0524;        % the spec: 3 mm AND 3 deg
tight  = abs(et) < 0.001 && abs(S.th) < 0.0175;        % 1 mm AND 1 deg
rew = -cost*Ts + 0.05*inband + 0.05*tight - 0.02*(~inband) - 0.5*(a - S.aprev)^2;
done = abs(S.x) > 0.45 || abs(S.th) > 0.70;            % off the rail, or swing over 40 deg
if done, rew = rew - 10; end
obs = [max(min(e/0.3, 1.5), -1.5); vh/0.8; max(min(thm/0.35, 1.5), -1.5); wh/3; ...
       max(min(S.I/0.01, 1.5), -1.5); a];
S.aprev = a;  S.k = S.k + 1;
end
