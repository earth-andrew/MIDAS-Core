function tests = testStep7b
%testStep7b  Step 7b: consumption (D10). Wealth changes by income - need -
%   shared out; sharing is a fraction of income above need.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
tc.TestData.oldDir = cd(repo);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

function testWealthUpdate(tc)
[~, dw] = settleIncome(10, 4, 0);
verifyEqual(tc, dw, 6);
end

function testSharingAboveNeed(tc)
share = settleIncome(10, 4, 0.5);
verifyEqual(tc, share, 3);
end

function testSharingBelowNeed(tc)
[share, dw] = settleIncome(3, 4, 0.5);
verifyEqual(tc, share, 0);
verifyEqual(tc, dw, -1);
end

function testDefaultNeedIsZero(tc)
mp = struct();
verifyEqual(tc, subsistenceNeed([], 1, 5:8, mp), zeros(1, 4));
mp.subsistenceCost = 2;
verifyEqual(tc, subsistenceNeed([], 1, (5:8)', mp), 2 * ones(4, 1));
end

function testRunWithSubsistence(tc)
% the same world and seed with and without subsistence: wealth ends lower,
% and the rule checks hold (I3: no NaN wealth)
base = {'modelParameters.numCycles', 3; 'modelParameters.numAgents', 60; 'modelParameters.listTimeStepYN', 0};
rng(4, 'twister'); o0 = midasMainLoop(toyConfig('toyB', [base; {'modelParameters.subsistenceCost', 0}]), 'subsistence 0');
rng(4, 'twister'); o1 = midasMainLoop(toyConfig('toyB', [base; {'modelParameters.subsistenceCost', 1.25}]), 'subsistence 1.25');
verifyLessThan(tc, o1.averageWealth(end), o0.averageWealth(end));
verifyEqual(tc, sum(o1.checks.I3, 'omitnan'), 0);
verifyTrue(tc, all(isfinite(o1.averageWealth)));
end
