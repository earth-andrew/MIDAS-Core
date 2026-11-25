function tests = testStep6
%testStep6  Step 6: per-place capacity in incomes (F7), the income function
%   floor (M10), stayers keep what they hold (F11), live counts for capped
%   livelihoods (D7). Skilled (3) and School (6) are capped in the toy.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
tc.TestData.oldDir = cd(repo);
tc.TestData.world = makeToyWorld('toyB', 1);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

function testIncomeFunctionFloor(tc)
w = tc.TestData.world; mp = w.modelParameters;
f = w.utilityVariables.utilityLayerFunctions{1};
k = mp.utility_k; m = mp.utility_m; N = 10; base = 7;
verifyEqual(tc, f(k, m, N, 0, base), base, 'AbsTol', 1e-12);          % uncrowded pays base
verifyEqual(tc, f(k, m, N, m * N, base), base, 'AbsTol', 1e-12);
verifyEqual(tc, f(k, m, N, 2 * m * N, base), base / (k + 1), 'AbsTol', 1e-12);
verifyEqual(tc, f(k, m, 0, 3, base), 0);                              % no capacity: 0, not NaN
end

function testIncomeUsesEachPlacesOwnCapacity(tc)
w = tc.TestData.world; uv = w.utilityVariables; mp = w.modelParameters;
nLoc = size(uv.utilityHistory, 1);
uv.nExpected(:, 1) = 10 * (1:nLoc)';
counts = zeros(nLoc, 6, size(uv.utilityHistory, 3));
counts(:, 1, 20) = 15;
uv = updateHistory(uv, mp, 20, counts);
f = uv.utilityLayerFunctions{1};
for l = 1:nLoc
    verifyEqual(tc, uv.utilityHistory(l, 1, 20), f(mp.utility_k, mp.utility_m, 10 * l, 15, uv.utilityBaseLayers(l, 1, 20)), 'AbsTol', 1e-12);
end
end

function testLiveCountsLetExactlyTheOpenPlacesIn(tc)
% 2 Skilled places open at home; 5 certified agents choose Skilled in
% turn: exactly 2 get it, and the live count rises to the capacity.
[w, uv] = cappedWorld(tc, 2, 0);
got = 0;
for a = 1:5
    agent = skilledChooser(w, a);
    [agent, ~, uv] = choosePortfolio(agent, uv, 33, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
    got = got + agent.currentPortfolio(3);
end
verifyEqual(tc, got, 2);
verifyEqual(tc, uv.liveCount(1, 3), 2);
end

function testStayerKeepsAFullLivelihood(tc)
% Skilled is full at home (2 of 2, one of them this agent). Staying, the
% agent keeps it; a newcomer doesn't get it.
[w, uv] = cappedWorld(tc, 2, 2);
holder = skilledChooser(w, 1);
holder.currentPlan = makePlan([0 0 1 0 0 0], holder.numPeriodsEvaluate, false, 1);
holder.currentPortfolio = holder.currentPlan(1).layers;
[holder, ~, uv] = choosePortfolio(holder, uv, 33, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
verifyTrue(tc, holder.currentPortfolio(3));
newcomer = skilledChooser(w, 2);
newcomer = choosePortfolio(newcomer, uv, 33, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
verifyFalse(tc, newcomer.currentPortfolio(3));
end

function testRunHasNoOverCapacityEntries(tc)
for name = {'toyA', 'toyC'}
    rng(1, 'twister');
    out = midasMainLoop(toyConfig(name{1}, {'modelParameters.numCycles', 3; 'modelParameters.numAgents', 60}), ['I8 ' name{1}]);
    verifyEqual(tc, sum(out.checks.I8, 'omitnan'), 0, name{1});
end
end

% ---------- helpers ----------

function [w, uv] = cappedWorld(tc, capacity, alreadyIn)
w = tc.TestData.world;
uv = w.utilityVariables;
uv.hasOpenSlots(:) = true;
uv.utilityHistory(:) = 0;
uv.utilityHistory(1, 1, :) = 1;        % Unskilled 1: 4 a year
uv.utilityHistory(1, 3, :) = 5;        % Skilled: 20 a year
uv.nExpected(1, 3) = capacity;
uv.liveCount = zeros(size(uv.nExpected));
uv.liveCount(1, 3) = alreadyIn;
invariantLog('reset', 40, 'log');
end

function agent = skilledChooser(w, id)
agent = makeAgent(w, 1, [1 0 0 0 0 0], 100, []);
agent.id = 1e6 + id;
agent.training(6) = true;              % School done, so Skilled is open
agent.rValue = 0; agent.discountRate = 0.01;
n = agent.numPeriodsEvaluate;
agent.numBestPortfolio = 1; agent.numRandomPortfolio = 1;
agent.bestPortfolios = cell(w.numLocations, 1);
agent.bestPortfolios{1, 1} = makePlan([0 0 1 0 0 0], n, false, 1);
agent.numBestLocation = 0; agent.numRandomLocation = 0; agent.bestPortfolioValues(:) = 0;
end
