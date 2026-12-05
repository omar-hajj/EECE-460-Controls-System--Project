function [obs, S] = gantry3Reset(r, mode, th0deg)
if nargin < 2 || isempty(mode), mode = 'random'; end
if nargin < 3, th0deg = []; end
switch mode
    case 'nominal'    
        S.tau = 1/9.642;  S.Ku = 0.08929/9.642;  S.Fc = 13;  S.Fs = 22.5;  S.d = 1;  S.W = 49;     S.zeta = 0.031;
    case 'combined'   
        S.tau = 1/27.96;  S.Ku = 0.2005/27.96;   S.Fc = 13;  S.Fs = 22.5;  S.d = 1;  S.W = 47.44;  S.zeta = 0.0237;
    case 'worst'      
        S.tau = 0.13;     S.Ku = 0.0072;         S.Fc = 15;  S.Fs = 28;    S.d = 2;  S.W = 46.5;   S.zeta = 0.02;
    otherwise
        S.tau  = 0.036 + 0.094*rand;   
        S.Ku   = 0.0072 + 0.0023*rand;  
        S.Fc   = 10 + 5*rand;          
        S.Fs   = 17.7 + 10.3*rand;      
        S.d    = randi([1 3]);          
        S.W    = 46 + 5*rand;          
        S.zeta = 0.015 + 0.03*rand;     
end
if nargin < 1 || isempty(r)
    if rand < 0.7
        r = sign(rand - 0.5)*(0.05 + 0.30*rand);   th0deg = 4*(rand - 0.5);
    else
        r = 0;   th0deg = sign(rand - 0.5)*(5 + 15*rand);
    end
end
if isempty(th0deg), th0deg = 0; end
tq = deg2rad(0.0879);                                   % AS5600: 0.0879 deg per count
S.r = r;  S.x = 0;  S.v = 0;  S.th = deg2rad(th0deg);  S.om = 0;  S.stuck = true;
S.ubuf = [0 0 0 0];  S.aprev = 0;  S.k = 0;
S.xm1 = 0;  S.thm1 = round(S.th/tq)*tq;                 % previous sensor readings
e = r;                                                  % first error (x starts at 0)
if abs(e) >= 0.010, S.I = 0; else, S.I = 0.01*e; end   % band integrator, as in the LQR
obs = [max(min(e/0.3, 1.5), -1.5); 0; max(min(S.thm1/0.35, 1.5), -1.5); 0; ...
       max(min(S.I/0.01, 1.5), -1.5); 0];
end
