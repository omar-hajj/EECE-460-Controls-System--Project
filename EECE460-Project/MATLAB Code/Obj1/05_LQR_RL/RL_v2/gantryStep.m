function [obs, rew, done, S] = gantryStep(a, S)
Ts = 0.01; dt = 0.001;
enc = 0.040/(4*11*6.3);                 
a = max(min(double(a(1)), 1), -1);
vcmd = 85*a;
xm = round(S.x/enc)*enc;  e = S.r - xm;
if abs(e) < 0.001, u = 0; else, u = vcmd + 15*sign(vcmd); end
u = max(min(u, 100), -100);
S.ubuf = [u S.ubuf(1:end-1)];  uapp = S.ubuf(1 + S.d);     
for j = 1:round(Ts/dt)
    w = S.Ku*sign(uapp)*max(abs(uapp) - S.u0k, 0);
    if S.stuck
        if abs(uapp) > S.ub, S.stuck = false; else, continue; end
    end
    vn = S.v + dt*(w - S.v)/S.tau;
    if abs(uapp) < S.ub && ((S.v ~= 0 && sign(vn) ~= sign(S.v)) || abs(vn) < 1e-4)
        vn = 0; S.stuck = true;          
    end
    S.v = vn;  S.x = S.x + dt*S.v;
end
xm = round(S.x/enc)*enc;
S.vhat = 0.66667*S.vhat + 33.333*(xm - S.xm1);  S.xm1 = xm;
e = S.r - xm;
rew = -((e/0.03)^2 + (S.v/0.5)^2 + (u/70)^2)*Ts ...
      + 0.05*(abs(e) < 0.003) + 0.05*(abs(e) < 0.001) ...
      - 0.02*(abs(e) >= 0.003) ...
      - 0.5*(a - S.aprev)^2;
done = abs(S.x) > 0.45;                 
if done, rew = rew - 10; end
obs = [max(min(e/0.3, 1.5), -1.5); S.vhat/0.8; a];
S.aprev = a;  S.k = S.k + 1;
end
