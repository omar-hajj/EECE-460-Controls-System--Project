function [obs, S] = gantryReset(r, mode)
if nargin < 2, mode = 'random'; end
switch mode
    case 'nominal'                       
        S.Ku = 0.0086; S.tau = 0.072; S.u0k = 12.2; S.ub = 17; S.d = 1;
    case 'worst'                        
        S.Ku = 0.0086*0.9; S.tau = 0.072*1.4; S.u0k = 13.5; S.ub = 18; S.d = 3;
    otherwise
        S.Ku  = 0.0086*(0.9 + 0.2*rand);    
        S.tau = 0.072*(0.8 + 0.6*rand);     
        S.u0k = 11 + 2.5*rand;               
        S.ub  = 16 + 2*rand;                 
        S.d   = randi([0 3]);                
end
if nargin < 1 || isempty(r)
    r = sign(rand - 0.5)*(0.02 + 0.33*rand);  
end
S.r = r;
S.x = 0; S.v = 0; S.stuck = true;        
S.xm1 = 0; S.vhat = 0; S.aprev = 0; S.ubuf = [0 0 0 0]; S.k = 0;
obs = [max(min(S.r/0.3, 1.5), -1.5); 0; 0];
end
