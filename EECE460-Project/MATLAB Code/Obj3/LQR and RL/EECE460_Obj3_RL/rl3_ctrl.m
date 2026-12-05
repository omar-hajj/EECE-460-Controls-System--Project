function v = rl3_ctrl(e, x, th)
persistent P xm1 thm1 I aprev
if isempty(P)
    P = coder.load('rl3_policy.mat');      % weights read once, at build time
    xm1 = x;  thm1 = th;  I = 0;  aprev = 0;
end
vh = (x - xm1)/0.01;    xm1 = x;            % same as the Discrete Derivative blocks
wh = (th - thm1)/0.01;  thm1 = th;
if abs(e) >= 0.010, I = 0; else, I = I + 0.01*e; end
o  = [max(min(e/0.3, 1.5), -1.5); vh/0.8; max(min(th/0.35, 1.5), -1.5); wh/3; ...
      max(min(I/0.01, 1.5), -1.5); aprev];
h1 = max(P.W1*o  + P.b1, 0);                % layer 1 (ReLU)
h2 = max(P.W2*h1 + P.b2, 0);                % layer 2 (ReLU)
a  = tanh(P.W3*h2 + P.b3);                  % output in [-1, 1]
aprev = a;
v = 80*a;
end
