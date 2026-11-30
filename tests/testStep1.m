function tests = testStep1
%testStep1  Step 1: payments and the stay option (F1, F3, F3b, F5, F13, F14).
%   Each test hand-builds one agent in a toy world, sets incomes so the best
%   choice is obvious, calls choosePortfolio once and checks the outcome.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
tc.TestData.oldDir = cd(repo);
tc.TestData.worldB = makeToyWorld('toyB', 1);   % aspirations off
tc.TestData.worldA = makeToyWorld('toyA', 1);   % aspirations on
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

% ---------------------------------------------------------------------------

function testCandidateAccessCodes(tc)
% Codes are location-specific: farm 1 / farm 2 / school use codes 3(k-1)+1/2/3.
w = tc.TestData.worldB;
uv = w.utilityVariables;
paid = false(size(uv.utilityAccessCosts, 1), 1);
[codes, cost] = candidateAccessCodes([0 0 0 1 1 0], 2, uv, paid);
verifyEqual(tc, find(codes)', [4 5]);
verifyEqual(tc, cost, uv.utilityAccessCosts(4, 2) + uv.utilityAccessCosts(5, 2));
paid(4) = true;
[codes, cost] = candidateAccessCodes([0 0 0 1 1 0], 2, uv, paid);
verifyEqual(tc, find(codes)', 5);
verifyEqual(tc, cost, uv.utilityAccessCosts(5, 2));
[~, cost] = candidateAccessCodes([1 1 0 0 0 0], 2, uv, paid);
verifyEqual(tc, cost, 0);
end

function testChosenAccessCodesArePaid(tc)
% F3: taking up farm 1 records its code as paid and charges it once.
rng(11, 'twister');
w = tc.TestData.worldB;
uv = decisionWorld(w);
uv.utilityHistory(1, 4, :) = 100;                 % farm 1 pays well at home
agent = decisionAgent(w, 1, [1 0 0 0 0 0], 100, [], 1);
agent.bestPortfolios{1, 1} = makePlan([0 0 0 1 0 0], agent.numPeriodsEvaluate, false, 1);
farmCost = uv.utilityAccessCosts(1, 2);
[agent, moved] = choosePortfolio(agent, uv, 30, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
verifyEmpty(tc, moved);
verifyTrue(tc, logical(agent.currentPortfolio(1, 4)));
verifyTrue(tc, agent.accessCodesPaid(1));
verifyEqual(tc, agent.wealth, 100 - farmCost, 'AbsTol', 1e-9);
% a second decision charges nothing more for the same farm
choosePortfolio(agent, uv, 31, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
verifyEqual(tc, agent.wealth, 100 - farmCost, 'AbsTol', 1e-9);
end

function testFreeChoiceCostsNothing(tc)
% F3b: choosing a livelihood with no access cost charges nothing, even when
% costly candidates were also considered.
rng(12, 'twister');
w = tc.TestData.worldB;
uv = decisionWorld(w);
uv.utilityHistory(1, 1, :) = 100;                 % unskilled 1 pays well, no cost
agent = decisionAgent(w, 1, [0 0 0 0 0 0], 100, [], 1);
agent.bestPortfolios{1, 1} = makePlan([0 0 0 1 1 0], agent.numPeriodsEvaluate, false, 1);
agent.bestPortfolios{1, 2} = makePlan([1 0 0 0 0 0], agent.numPeriodsEvaluate, false, 1);
choosePortfolio(agent, uv, 30, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
verifyTrue(tc, logical(agent.currentPortfolio(1, 1)));
verifyEqual(tc, agent.wealth, 100, 'AbsTol', 1e-9);
verifyFalse(tc, any(agent.accessCodesPaid));
end

function testDebtorStaysPut(tc)
% F5: an agent in debt, with an unpaid code on a livelihood it holds, keeps
% its current plan at home; it is not moved, and it is trapped because a
% better option elsewhere is unaffordable.
for world = {tc.TestData.worldB, tc.TestData.worldA}
    w = world{1};
    for seed = 1:5
        rng(20 + seed, 'twister');
        uv = decisionWorld(w);
        uv.utilityHistory(1, 1, :) = 10;
        uv.utilityHistory(2, 1, :) = 1000;
        verifyGreaterThan(tc, w.mapVariables.movingCosts(1, 2), 0, 'moving must cost something');
        agent = decisionAgent(w, 1, [1 0 0 1 0 0], -50, [], [1 2]);
        agent.bestPortfolios{2, 1} = makePlan([1 0 0 0 0 0], agent.numPeriodsEvaluate, false, 2);
        [agent, moved] = runWithChecks(agent, uv, w);
        verifyEmpty(tc, moved);
        verifyEqual(tc, agent.matrixLocation, 1);
        verifyEqual(tc, agent.trapped, 1);
        s = invariantLog('get');
        verifyEqual(tc, s.I1(1), 0);
    end
end
end

function testTrappedFlagDoesNotDependOnOrder(tc)
% F13: locations are evaluated in index order. The flag must not depend on
% whether home is evaluated first or last.
w = tc.TestData.worldB;
n = w.numLocations;
cases = { ...  % home, other, home income, other income, expected trapped
    1, n, 10, 1000, 1; ...
    n, 1, 10, 1000, 1; ...
    1, n, 1000, 10, 0; ...
    n, 1, 1000, 10, 0};
for k = 1:size(cases, 1)
    [home, other, incHome, incOther, expected] = cases{k, :};
    rng(30 + k, 'twister');
    uv = decisionWorld(w);
    uv.utilityHistory(home, 1, :) = incHome;
    uv.utilityHistory(other, 1, :) = incOther;
    verifyGreaterThan(tc, w.mapVariables.movingCosts(home, other), 0, 'moving must cost something');
    agent = decisionAgent(w, home, [1 0 0 0 0 0], 0, [], [home other]);
    agent.bestPortfolios{other, 1} = makePlan([1 0 0 0 0 0], agent.numPeriodsEvaluate, false, other);
    choosePortfolio(agent, uv, 30, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
    verifyEqual(tc, agent.trapped, expected, sprintf('case %d', k));
end
end

function testMovePaysCodesOfNewLocation(tc)
% F3/F14: after a move, the codes paid are those of the location moved to.
rng(40, 'twister');
w = tc.TestData.worldB;
uv = decisionWorld(w);
uv.utilityHistory(2, 4, :) = 1000;                % farm 1 pays very well in region 2
agent = decisionAgent(w, 1, [1 0 0 0 0 0], 100, [], [1 2]);
agent.bestPortfolios{2, 1} = makePlan([0 0 0 1 0 0], agent.numPeriodsEvaluate, false, 2);
[agent, moved] = choosePortfolio(agent, uv, 30, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
verifyEqual(tc, moved(:)', [1 2]);
verifyTrue(tc, agent.accessCodesPaid(4));         % farm 1 in region 2
verifyFalse(tc, agent.accessCodesPaid(1));        % not farm 1 in region 1
expected = 100 - w.mapVariables.movingCosts(1, 2) - uv.utilityAccessCosts(4, 2);
verifyEqual(tc, agent.wealth, expected, 'AbsTol', 1e-9);
end

function testNoForcedMoveWhenEverythingElseIsUnaffordable(tc)
% F1: a deeply indebted agent with every move unaffordable stays and pays nothing.
for seed = 1:5
    rng(50 + seed, 'twister');
    w = tc.TestData.worldB;
    uv = decisionWorld(w);
    uv.utilityHistory(:, 1, :) = 1000;
    uv.utilityHistory(1, 1, :) = 1;
    agent = decisionAgent(w, 1, [0 0 0 0 0 0], -1000, [], 1:w.numLocations);
    [agent, moved] = runWithChecks(agent, uv, w);
    verifyEmpty(tc, moved);
    verifyEqual(tc, agent.wealth, -1000, 'AbsTol', 1e-9);
    s = invariantLog('get');
    verifyEqual(tc, s.I1(1), 0);
end
end

% --- helpers ---------------------------------------------------------------

function uv = decisionWorld(w)
% Incomes all zero (each test sets the ones it needs); every place open.
uv = w.utilityVariables;
uv.utilityHistory(:) = 0;
uv.hasOpenSlots = true(size(uv.hasOpenSlots));
end

function agent = decisionAgent(w, location, layers, wealth, paidCodes, knownLocations)
% An adult who knows the full income history of the given regions only.
agent = makeAgent(w, location, layers, wealth, paidCodes);
agent.knowsIncomeLocation(:, :) = 0;
agent.knowsIncomeLocation(knownLocations, :) = 1;
agent.numPeriodsMemory = 16;
agent.rValue = 0.85;
agent.lossCurvature = NaN;   % losses on the gain curvature (the pre-20 Nov tie): these tests
                             % check payment mechanics, not how gains and losses are weighed
end

function [agent, moved] = runWithChecks(agent, uv, w)
% One decision with the invariant checks counting; results via invariantLog.
mp = w.modelParameters;
mp.debugChecks = 1;
invariantLog('reset', 1, 'log');
[agent, moved] = choosePortfolio(agent, uv, 30, mp, w.mapParameters, w.demographicVariables, w.mapVariables);
invariantLog('flush', 1);
end
