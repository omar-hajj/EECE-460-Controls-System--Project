G=tf(0.00926,[0.104 1 0]);
Gc=tf(0.2005,[1 27.96 0], 'InputDelay', 0.01);
C=tf(2290*[1 9.615], [1 20]);
stepinfo(feedback(C*G,1), 'SettlingThreshold', 0.01);
margin(C*Gc)
c2d(C,0.01,'tustin')
