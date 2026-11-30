function tests = testStep12
%testStep12  Step 12 (measurement only): the options each agent faced at
%   each decision (optionStatsAdd, optionStatsFinish) and the aspiration log
%   (trackAspirations). Logging must not change the run.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
addpath(fullfile(repo, 'tests'));
addpath(repo);
tc.TestData.oldDir = cd(repo);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

function p = plan(layers, isAsp)
p = struct('layers', logical(layers), 'duration', 4, 'isAspiration', false, 'location', 1);
if isAsp
    p(2) = struct('layers', logical([0 0 1 0]), 'duration', 4, 'isAspiration', true, 'location', 1);
end
end

function testOptionStats(tc)
plans = {plan([1 0 0 0], false); plan([0 1 0 0], true); plan([0 0 0 1], false)};
values = [5 3 -Inf];
blocked = [false false true];
s = optionStatsAdd([], plans, values, blocked, true);
verifyEqual(tc, [s.nConsidered s.nFeasible s.nPlaces], [3 2 1]);
verifyEqual(tc, s.layers, logical([1 1 0 0]));
verifyEqual(tc, s.aspirations, logical([0 0 1 0]));
verifyEqual(tc, s.currentValue, 5);
s = optionStatsAdd(s, {plan([0 0 0 1], false)}, -Inf, false, false);   % a place with nothing feasible
verifyEqual(tc, [s.nConsidered s.nFeasible s.nPlaces], [4 2 1]);
ag = struct('optionLog', zeros(0, 7), 'lastOptions', []);
ag = optionStatsFinish(ag, s, 6, [-Inf 7], 12);
verifyEqual(tc, ag.optionLog, [12 0.5 2 1 1 1 0.2], 'AbsTol', 1e-12);
end

function testLoggingDoesNotChangeTheRun(tc)
base = {'modelParameters.numCycles', 4; 'modelParameters.numAgents', 80; 'modelParameters.listTimeStepYN', 0};
rng(3, 'twister'); o0 = midasMainLoop(toyConfig('toyA', [base; {'modelParameters.logAgentPaths', 0}]), 'log off');
rng(3, 'twister'); o1 = midasMainLoop(toyConfig('toyA', [base; {'modelParameters.logAgentPaths', 1}]), 'log on');
verifyEqual(tc, o1.migrations, o0.migrations);
verifyEqual(tc, o1.averageWealth, o0.averageWealth);
verifyEqual(tc, o1.countAgentsPerLayer, o0.countAgentsPerLayer);
end

function testAspirationLog(tc)
base = {'modelParameters.numCycles', 6; 'modelParameters.numAgents', 80; 'modelParameters.listTimeStepYN', 0; 'modelParameters.logAgentPaths', 1};
rng(5, 'twister'); o = midasMainLoop(toyConfig('toyA', base), 'log on');
L = o.aspirationLog;
verifyTrue(tc, height(L) > 0, 'no aspirations taken up');
verifyTrue(tc, all(ismember(L.outcome, [0 1 2])));
verifyTrue(tc, all(L.tClose >= L.tStart));
logs = o.agentSummary.optionLog;
rows = vertcat(logs{:});
verifyTrue(tc, ~isempty(rows));
share = rows(:, 2);
verifyTrue(tc, all(share(~isnan(share)) >= 0 & share(~isnan(share)) <= 1));
s = summarizeRun(o);
verifyTrue(tc, isfield(s, 'aspirations') && isfield(s, 'agents'));
end
