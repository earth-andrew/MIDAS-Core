function tests = testStep6b
%testStep6b  Step 6b: seasonal income has to be earned (D11), and anchor
%   locations (M11). Toy farm 1 (layer 4): work in two quarters (0.5 each),
%   pays once a year. Quarters are model quarters, q = mod(t-1, 4) + 1.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
tc.TestData.oldDir = cd(repo);
w = makeToyWorld('toyB', 1, {'modelParameters.earnedSeasonalIncome', 1});
tc.TestData.world = w;
uv = w.utilityVariables;
tc.TestData.qp = find(uv.payoffPattern(4, :));          % farm 1's payout quarter
tc.TestData.q = @(k) mod(tc.TestData.qp - 1 + k, 4) + 1; % quarter k after the payout (k < 0: before)
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

function testSetupFarmPaysOnceNeedingTwoWorkQuarters(tc)
uv = tc.TestData.world.utilityVariables; q = tc.TestData.q;
verifyEqual(tc, numel(tc.TestData.qp), 1);
verifyTrue(tc, uv.seasonalLayer(4) && uv.seasonalLayer(5));
verifyFalse(tc, any(uv.seasonalLayer([1 2 3 6])));      % wages pay every quarter; school never pays
verifyEqual(tc, uv.timeQs(4, [q(-2) q(-1)]), [0.5 0.5]);  % the work quarters come just before the payout
verifyEqual(tc, uv.timeQs(4, [q(0) q(1)]), [0 0]);
verifyEqual(tc, uv.effortRequired(4, tc.TestData.qp), 1, 'AbsTol', 1e-12);
end

function testFullSeasonPaysInFull(tc)
[share, agent] = season(tc, [true true true]);
verifyEqual(tc, share(4), 1);
verifyEqual(tc, agent.effortAccrued(1, 4), 0);          % the season starts again
end

function testHarvestOnlyPaysNothing(tc)
share = season(tc, [false false true]);
verifyEqual(tc, share(4), 0);
end

function testHalfSeasonPaysHalf(tc)
share = season(tc, [true false true]);
verifyEqual(tc, share(4), 0.5, 'AbsTol', 1e-12);
end

function testSlackQuarterAbsenceCostsNothing(tc)
% away (holding nothing at home) in the slack quarter after the last payout
w = tc.TestData.world; q = tc.TestData.q;
agent = makeAgent(w, 1, [0 0 0 1 0 0], 50, []);
farm = logical([0 0 0 1 0 0]); none = false(1, 6);
accrueSeason(agent, w.utilityVariables, none, 1, q(1));
accrueSeason(agent, w.utilityVariables, farm, 1, q(2));
accrueSeason(agent, w.utilityVariables, farm, 1, q(3));
share = accrueSeason(agent, w.utilityVariables, farm, 1, q(4));
verifyEqual(tc, share(4), 1);
end

function testEffortIsPerPlace(tc)
% work quarters at place 2, harvest at place 1: nothing earned at place 1
w = tc.TestData.world; q = tc.TestData.q;
agent = makeAgent(w, 1, [0 0 0 1 0 0], 50, []);
farm = logical([0 0 0 1 0 0]);
accrueSeason(agent, w.utilityVariables, farm, 2, q(-2));
accrueSeason(agent, w.utilityVariables, farm, 2, q(-1));
share = accrueSeason(agent, w.utilityVariables, farm, 1, q(0));
verifyEqual(tc, share(4), 0);
end

function testForecastDecidingAtHarvestWithNothingAccrued(tc)
% period 1 is the payout quarter: this year's harvest can't be earned, next year's can
w = tc.TestData.world; uv = w.utilityVariables;
held = false(6, 8); held(4, :) = true;
t = tc.TestData.qp + 40;                                % any t in the payout quarter
m = seasonMultiplier(uv, held, t, zeros(1, 6), 4);
verifyEqual(tc, m(4, 1), 0);
verifyEqual(tc, m(4, 5), 1);
verifyEqual(tc, m([1 2 3 6], :), ones(4, 8));            % not seasonal: always 1 (unheld seasonal layers may be 0; they carry no weight)
end

function testForecastDecidingBeforeTheWorkQuarters(tc)
w = tc.TestData.world; uv = w.utilityVariables;
held = false(6, 8); held(4, :) = true;
t = tc.TestData.qp + 40 - 2;                            % first work quarter
m = seasonMultiplier(uv, held, t, zeros(1, 6), 4);
verifyEqual(tc, m(4, 3), 1);                            % this year's harvest is fully reachable
end

function testForecastCountsEffortAlreadyPutIn(tc)
w = tc.TestData.world; uv = w.utilityVariables;
held = false(6, 4); held(4, :) = true;
t = tc.TestData.qp + 40;
accrued = zeros(1, 6); accrued(4) = 1;
m = seasonMultiplier(uv, held, t, accrued, 4);
verifyEqual(tc, m(4, 1), 1);
end

function testRunsWithBothFlags(tc)
rng(3, 'twister');
out = midasMainLoop(toyConfig('toyB', {'modelParameters.numCycles', 3; 'modelParameters.numAgents', 60; ...
    'modelParameters.earnedSeasonalIncome', 1; 'modelParameters.keepAnchorLocations', 1; ...
    'modelParameters.listTimeStepYN', 0}), 'step6b flags');
for k = {'I1', 'I2', 'I3', 'I5', 'I6', 'I7', 'I8', 'I9', 'I10'}
    if isfield(out.checks, k{1})
        verifyEqual(tc, sum(out.checks.(k{1}), 'omitnan'), 0, k{1});
    end
end
verifyGreaterThan(tc, sum(out.checks.seasonPayouts, 'omitnan'), 0);
end

function [share, agent] = season(tc, heldInWorkWorkPayout)
w = tc.TestData.world; q = tc.TestData.q;
agent = makeAgent(w, 1, [0 0 0 1 0 0], 50, []);
farm = logical([0 0 0 1 0 0]); none = false(1, 6);
quarters = [q(-2) q(-1) q(0)];
for k = 1:3
    h = none; if heldInWorkWorkPayout(k), h = farm; end
    share = accrueSeason(agent, w.utilityVariables, h, 1, quarters(k));
end
end

function testTwoLocationWorld(tc)
w = makeToyWorld('twoLocation', 1);
verifyEqual(tc, w.numLocations, 2);
verifyEqual(tc, w.utilityVariables.layerAvailable, logical([0 0 0 1 1 1; 1 1 0 0 0 1]));
end

function testAnchorKeepsHomeInView(tc)
% an agent in the city that left home last quarter after putting in farm
% effort; home's stored value is negative, so only the anchor rule can
% bring home into the decision. Evaluating a place overwrites its stored
% value, so home's -1 changes only if home was considered.
for flag = [1 0]
    w = makeToyWorld('twoLocation', 1, {'modelParameters.keepAnchorLocations', flag});
    agent = makeAgent(w, 2, [1 0 0 0 0 0], 50, []);
    agent.recentLocationsLeft = [1 39];
    agent.effortAccrued(1, 4) = 0.5;
    agent.bestPortfolioValues(:) = -1;
    agent.numRandomLocation = 0;
    w.utilityVariables.liveCount = zeros(size(w.utilityVariables.nExpected));
    agent = choosePortfolio(agent, w.utilityVariables, 40, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
    if flag
        verifyNotEqual(tc, agent.bestPortfolioValues(1), -1, 'flag on: home should be considered');
    else
        verifyEqual(tc, agent.bestPortfolioValues(1), -1, 'flag off: home should not be considered');
    end
end
end

function testVectorisedMultiplierMatchesReference(tc)
w = tc.TestData.world; uv = w.utilityVariables;
rng(11, 'twister');
for k = 1:300
    N = randi([1 30]);
    held = rand(6, N) < 0.6;
    t = randi([1 200]);
    accrued = zeros(1, 6); accrued([4 5]) = rand(1, 2) * 1.2;
    verifyEqual(tc, seasonMultiplier(uv, held, t, accrued, 4), seasonMultiplierReference(uv, held, t, accrued, 4), 'AbsTol', 1e-12, sprintf('case %d', k));
end
end
