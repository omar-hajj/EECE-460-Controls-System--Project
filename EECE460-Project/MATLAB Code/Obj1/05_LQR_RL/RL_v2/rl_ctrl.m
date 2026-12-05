function v = rl_ctrl(e, x)
persistent P xm1 vhat aprev
if isempty(P)
    P = coder.load('rl_policy_v2.mat');     % weights read once, at build time
    xm1 = x;  vhat = 0;  aprev = 0;
end
vhat = 0.66667*vhat + 33.333*(x - xm1);  xm1 = x;
o  = [max(min(e/0.3, 1.5), -1.5); vhat/0.8; aprev];
h1 = max(P.W1*o  + P.b1, 0);             % layer 1 (ReLU)
h2 = max(P.W2*h1 + P.b2, 0);             % layer 2 (ReLU)
a  = tanh(P.W3*h2 + P.b3);               % output in [-1, 1]
aprev = a;
v = 85*a;
end
