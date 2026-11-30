function tests = testStep1b
%testStep1b  Step 1b: rValue bounded to [0, 1 - epsilon] (M13), and the I10
%   check (no option valued as NaN) catches the old failure.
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

function testDrawsStayInBounds(tc)
% 10,000 draws with the toy's mean 0.85 and SD 0.2: all in [0, 0.99], and
% not piled up at the upper bound (truncated, not clamped).
w = tc.TestData.world;
rng(1, 'twister');
r = zeros(10000, 1);
for k = 1:numel(r)
    a = initializeAgent(w.agentParameters, w.utilityVariables, w.modelParameters, 30, 1, 1);
    r(k) = a.rValue;
end
verifyGreaterThanOrEqual(tc, min(r), 0);
verifyLessThanOrEqual(tc, max(r), 1 - w.agentParameters.rValueEpsilon);
verifyLessThan(tc, mean(r == 1 - w.agentParameters.rValueEpsilon), 0.001);
end

function testZeroSDUsesTheMeanWithinBounds(tc)
w = tc.TestData.world;
ap = w.agentParameters;
ap.rValueSD = 0;
ap.rValueMean = 1.2;
a = initializeAgent(ap, w.utilityVariables, w.modelParameters, 30, 1, 1);
verifyEqual(tc, a.rValue, 1 - ap.rValueEpsilon);
end

function testUpperBoundGivesFiniteValues(tc)
% An agent at the upper bound, choosing among plans with zero-income
% quarters (farm 1 pays in Q4 only), values every option as a finite number.
verifyEqual(tc, nanOptionCount(tc, 0.99), 0);
end

function testCheckCatchesOldFailure(tc)
% Why rValue must stay below 1: the gain exponent 1 - rValue turns
% negative and a zero-income quarter is valued as non-finite (with the old
% sign(x)*|x|^a form this was 0 * Inf = NaN, which I10 caught; with the
% Kahneman-Tversky form, prospectValue, it is Inf). rValue is now drawn
% below 1 - rValueEpsilon, so this can't happen in a run.
verifyFalse(tc, isfinite(prospectValue(0, 1 - 1.05, 1 - 1.05, 2.418)));
verifyEqual(tc, prospectValue(0, 1 - 0.85, 1 - 0.85, 2.418), 0);
end

function n = nanOptionCount(tc, rValue)
w = tc.TestData.world;
rng(7, 'twister');
uv = w.utilityVariables;
uv.utilityHistory(:) = 0;
uv.utilityHistory(1, 4, 4:4:end) = 50;      % farm 1 pays in Q4 only
uv.utilityHistory(1, 1, :) = 5;             % unskilled 1 every quarter
uv.hasOpenSlots = true(size(uv.hasOpenSlots));
agent = makeAgent(w, 1, [0 0 0 1 0 0], 100, 1);
agent.knowsIncomeLocation(:, :) = 0;
agent.knowsIncomeLocation(1, :) = 1;
agent.numPeriodsMemory = 16;
agent.rValue = rValue;
agent.bestPortfolios{1, 1} = makePlan([0 0 0 1 0 0], agent.numPeriodsEvaluate, false, 1);
mp = w.modelParameters;
mp.debugChecks = 1;
invariantLog('reset', 1, 'log');
choosePortfolio(agent, uv, 30, mp, w.mapParameters, w.demographicVariables, w.mapVariables);
invariantLog('flush', 1);
s = invariantLog('get');
n = s.I10(1);
end
