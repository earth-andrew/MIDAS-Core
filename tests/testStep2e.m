function tests = testStep2e
%testStep2e  M15: options weighted by the agent's belief it would get in
%   (expectedProbOpening) and its utility weight (bList), as in Bangladesh.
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

function testLongShotAspirationLosesToASureThing(tc)
% Unskilled 1 here pays 10 a year (sure). Skilled at location 2 pays 16 a
% year. Sure of getting in there, the agent aspires to it; with a 30%
% shot (worth 4.8 a year) it stays with Unskilled 1.
[~, chosen] = choose(tc, 1);
verifyTrue(tc, chosen(end).isAspiration && chosen(end).layers(3));
[~, chosen] = choose(tc, 0.3);
verifyFalse(tc, chosen(end).layers(3));
end

function testWeightIsChanceTimesUtilityWeight(tc)
% Same choice between two firm plans here: Unskilled 1 (10 a year, sure)
% or Unskilled 2 (16 a year) with a 50% shot: 8 < 10, so Unskilled 1.
w = tc.TestData.world;
uv = w.utilityVariables; uv.hasOpenSlots(:) = true;
uv.utilityHistory(:) = 0;
uv.utilityHistory(1, 1, :) = 2.5; uv.utilityHistory(1, 2, :) = 4;
agent = makeAgent(w, 1, [1 0 0 0 0 0], 100, []);
agent.training(1) = true;                       % so Unskilled 2 is open
agent.rValue = 0; agent.discountRate = 0.01;
agent.expectedProbOpening(1, 2) = 0.5;
n = agent.numPeriodsEvaluate;
u1 = makePlan([1 0 0 0 0 0], n, false, 1);
u2 = makePlan([0 1 0 0 0 0], n, false, 1);
agent.currentPlan = u1; agent.currentPortfolio = u1(1).layers;
agent.numBestPortfolio = 1; agent.numRandomPortfolio = 1;
agent.bestPortfolios = cell(w.numLocations, 1); agent.bestPortfolios{1, 1} = u2;
agent.numBestLocation = 0; agent.numRandomLocation = 0; agent.bestPortfolioValues(:) = 0;
rng(3, 'twister'); invariantLog('reset', 40, 'log');
agent = choosePortfolio(agent, uv, 33, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
verifyTrue(tc, agent.currentPortfolio(1));
agent.expectedProbOpening(1, 2) = 1;            % sure of both: Unskilled 2 pays more
agent.currentPlan = u1; agent.currentPortfolio = u1(1).layers; agent.bestPortfolios{1, 1} = u2;
rng(3, 'twister');
agent = choosePortfolio(agent, uv, 33, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
verifyTrue(tc, agent.currentPortfolio(2));
end

function [agent, chosen] = choose(tc, chance)
w = tc.TestData.world;
uv = w.utilityVariables; uv.hasOpenSlots(:) = true;
uv.utilityHistory(:) = 0;
uv.utilityHistory(1, 1, :) = 2.5;
uv.utilityHistory(2, 3, :) = 4;
agent = makeAgent(w, 1, [1 0 0 0 0 0], 100, []);
agent.knowsIncomeLocation(:, :) = 0; agent.knowsIncomeLocation(1, 1) = 1; agent.knowsIncomeLocation(2, 3) = 1;
agent.incomeLayersHistory(:) = false; agent.incomeLayersHistory(1, 1, :) = true; agent.incomeLayersHistory(2, 3, :) = true;
agent.rValue = 0; agent.discountRate = 0.01; agent.aspirationOptimism = 1;
agent.expectedProbOpening(2, 3) = chance;
n = agent.numPeriodsEvaluate;
stay = makePlan([1 0 0 0 0 0; 1 0 0 0 0 0], [4 n-4], [false false], 1);
aspire = makePlan([1 0 0 0 0 0; 0 0 1 0 0 0], [4 n-4], [false true], 1);
agent.currentPlan = stay; agent.currentPortfolio = stay(1).layers;
agent.numBestPortfolio = 2; agent.numRandomPortfolio = 1;
agent.bestPortfolios = cell(w.numLocations, 2);
agent.bestPortfolios{1, 1} = aspire; agent.bestPortfolios{1, 2} = stay;
agent.numBestLocation = 0; agent.numRandomLocation = 0; agent.bestPortfolioValues(:) = 0;
rng(3, 'twister'); invariantLog('reset', 40, 'log');
agent = choosePortfolio(agent, uv, 33, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
chosen = agent.currentPlan;
end

function testStageDurationsStayInsideTheHorizon(tc)
% trainingTracker's bookkeeping, fed a time-to-train longer than the
% horizon or a three-stage plan, still gives whole durations >= 0 summing
% to the horizon (I6).
w = makeToyWorld('toyA', 1);
uv = w.utilityVariables;
agent = makeAgent(w, 1, [0 0 0 0 0 1], 50, []);
n = agent.numPeriodsEvaluate;
agent.currentAspiration = logical([0 0 1 0 0 0]);       % Skilled, needs School
uv.utilityDuration(6, 1) = 3 * n;                        % School takes longer than the horizon
for plan = {makePlan([0 0 0 0 0 1], n, false, 1), ...
            makePlan([0 0 0 0 0 1; 1 0 0 0 0 0; 0 0 1 0 0 0], [2 3 n-5], [false false true], 1), ...
            makePlan([0 0 0 0 0 1; 1 0 0 0 0 0; 0 0 0 0 0 0], [2 3 n-5], [false false true], 1)}
    agent.currentPlan = plan{1};
    agent.currentPortfolio = plan{1}(1).layers;
    a = trainingTracker(agent, uv, w.modelParameters, 0, 20);
    d = [a.currentPlan.duration];
    verifyTrue(tc, all(d >= 0) && all(d == round(d)) && sum(d) == n, mat2str(d));
end
end

function testReachableAspirationPlanFitsTheHorizon(tc)
% The plan trainingTracker builds around a reachable aspiration (the
% specified-portfolio path of createPortfolio) has durations summing to the
% horizon, also when no further aspiration is found.
w = makeToyWorld('toyA', 1);
uv = w.utilityVariables;
bad = 0;
for k = 1:200
    rng(k, 'twister');
    agent = makeAgent(w, 1, [1 0 0 0 0 0], 50, []);
    agent.training(:) = true;
    p = createPortfolio(logical([0 0 1 0 0 0]), 1:6, uv.utilityTimeConstraints, uv.utilityPrereqs, 1, ...
        agent.training, agent.experience, uv.utilityAccessCosts, uv.utilityDuration, agent.numPeriodsEvaluate, ...
        true(6, 1), [], agent.wealth, 0, uv.utilityAccessCodesMat, w.modelParameters, zeros(1, 6));
    d = [p.duration];
    bad = bad + ~(all(d >= 0) && sum(d) == agent.numPeriodsEvaluate);
end
verifyEqual(tc, bad, 0);
end
