rng(0);                                                    % WHY: repeatable training
obsInfo = rlNumericSpec([3 1]);  obsInfo.Name = 'obs';
actInfo = rlNumericSpec([1 1],'LowerLimit',-1,'UpperLimit',1);  actInfo.Name = 'a';
env = rlFunctionEnv(obsInfo, actInfo, @gantryStep, @() gantryReset());   % WHY @(): the toolbox requires a reset with no inputs; gantryReset also takes optional inputs for testing
validateEnvironment(env);                                  % WHY: catches size/sign errors before a long training run
lqrPol = @(o) max(min((2333.3*0.3*o(1) - 152.4*0.8*o(2))/85, 1), -1);
R_lqr = evalPolicy(lqrPol, 100);
fprintf('LQR average episode reward (100 random episodes): %.2f\n', R_lqr);
actorNet = dlnetwork([
    featureInputLayer(3,'Name','obs')
    fullyConnectedLayer(64,'Name','fc1')
    reluLayer
    fullyConnectedLayer(64,'Name','fc2')
    reluLayer
    fullyConnectedLayer(1,'Name','fc3')
    tanhLayer]);                                           % tanh keeps the action in [-1,1]
actor = rlContinuousDeterministicActor(actorNet, obsInfo, actInfo);
critic1 = rlQValueFunction(makeCritic(), obsInfo, actInfo, 'ObservationInputNames','obs','ActionInputNames','act');
critic2 = rlQValueFunction(makeCritic(), obsInfo, actInfo, 'ObservationInputNames','obs','ActionInputNames','act');
opt = rlTD3AgentOptions('SampleTime',0.01, 'DiscountFactor',0.99, ...  % WHY 0.99: looks ~1 s ahead, about one move
    'MiniBatchSize',256, 'ExperienceBufferLength',1e6, 'TargetSmoothFactor',5e-3);
opt.ActorOptimizerOptions.LearnRate = 1e-4;
for i = 1:numel(opt.CriticOptimizerOptions), opt.CriticOptimizerOptions(i).LearnRate = 1e-3; end
opt.ExplorationModel.StandardDeviation = 0.3;              % WHY: try commands +-25 % around its choice early on
opt.ExplorationModel.StandardDeviationDecayRate = 1e-5;
agent = rlTD3Agent(actor, [critic1 critic2], opt);
trOpts = rlTrainingOptions('MaxEpisodes',500, 'MaxStepsPerEpisode',300, ...
    'ScoreAveragingWindowLength',50, 'Plots','training-progress', ...
    'StopTrainingCriteria','none', 'Verbose',false);
stats = train(agent, env, trOpts);
save('rl_agent_v2.mat','agent','stats');                      % WHY: never lose a finished training run
agent.UseExplorationPolicy = false;                        % WHY: test the learned policy, not the exploration noise
R_rl = evalPolicy(@(o) rlPolWrap(agent,o), 100);
fprintf('Average episode reward: LQR %.2f | RL %.2f (higher is better)\n', R_lqr, R_rl);
for cart = {'nominal','worst'}
    for rf = [0.3 0.05]
        [m1,x1,t1,f1] = stepTest(lqrPol, rf, cart{1});  [m2,x2,t2,f2] = stepTest(@(o) rlPolWrap(agent,o), rf, cart{1});
        fprintf('%-7s r = %.2f m | LQR: OS %.1f mm ts %.2f s ess %.1f mm flips %d | RL: OS %.1f mm ts %.2f s ess %.1f mm flips %d\n', ...
            cart{1}, rf, m1, f1, m2, f2);
        figure; plot(t1,x1*1e3,'b',t2,x2*1e3,'r','LineWidth',1.2); grid on; yline(rf*1e3,'k:');
        xlabel('t (s)'); ylabel('x (mm)'); legend('LQR','RL','Location','southeast'); title(sprintf('Simulated %.2f m step, %s cart', rf, cart{1}));
    end
end
net = getModel(getActor(agent));
Lv = net.Learnables.Value;                                % fc1 W, fc1 b, fc2 W, fc2 b, fc3 W, fc3 b
P.W1 = double(extractdata(Lv{1})); P.b1 = double(extractdata(Lv{2}));
P.W2 = double(extractdata(Lv{3})); P.b2 = double(extractdata(Lv{4}));
P.W3 = double(extractdata(Lv{5})); P.b3 = double(extractdata(Lv{6}));
save('rl_policy_v2.mat','-struct','P');
o = [0.5; -0.2; 0.1];
a_hand = tanh(P.W3*max(P.W2*max(P.W1*o + P.b1,0) + P.b2,0) + P.b3);
fprintf('export check: agent %.5f | hand-written %.5f (must match)\n', rlPolWrap(agent,o), a_hand);
function net = makeCritic()
lg = layerGraph(featureInputLayer(3,'Name','obs'));
lg = addLayers(lg, featureInputLayer(1,'Name','act'));
lg = addLayers(lg, [
    concatenationLayer(1,2,'Name','cat')
    fullyConnectedLayer(64)
    reluLayer
    fullyConnectedLayer(64)
    reluLayer
    fullyConnectedLayer(1)]);
lg = connectLayers(lg,'obs','cat/in1');  lg = connectLayers(lg,'act','cat/in2');
net = dlnetwork(lg);
end
function a = rlPolWrap(agent, o)
c = getAction(agent, {o});  a = double(c{1});
end
function R = evalPolicy(pol, n)
% average total reward over n random episodes (fixed seed, so LQR and RL see the same episodes)
s = rng;  rng(123);  R = 0;
for i = 1:n
    [o, S] = gantryReset();
    for k = 1:300
        [o, r, d, S] = gantryStep(pol(o), S);  R = R + r;
        if d, break; end
    end
end
R = R/n;  rng(s);
end
function [m, x, t, flips] = stepTest(pol, rf, cart)
[o, S] = gantryReset(rf, cart);  N = 300;  x = zeros(N,1);  a = zeros(N,1);
for k = 1:N, a(k) = pol(o); [o, ~, ~, S] = gantryStep(a(k), S);  x(k) = S.x; end
t = (1:N)'*0.01;
kk = find(abs(x - rf) > 0.003, 1, 'last');
if isempty(kk), ts = 0; elseif kk == N, ts = NaN; else, ts = t(kk+1); end
m = [(max(x) - rf)*1e3, ts, (rf - x(end))*1e3];
an = a(abs(a) > 0.05);  flips = sum(abs(diff(sign(an))) > 0);
end
