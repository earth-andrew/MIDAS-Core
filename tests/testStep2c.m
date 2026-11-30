function tests = testStep2c
%testStep2c  Step 2: aspirations valued at the places the agent knows,
%   from the best place (aspirationOptimism 1) to the average (0).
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

function testDreamerAimsAtTheBestKnownPlace(tc)
% Unskilled 1 pays 10 a year here (location 1). The agent knows Skilled
% only at locations 2 (16 a year) and 3 (nothing). Plan A: a year of
% Unskilled 1, then aspire to Skilled; plan B: Unskilled 1 throughout.
% Valued at the best place (16 > 10) A wins, aimed at location 2; valued at
% the average (8 < 10) B wins.
[agent, chosen] = choose(tc, 1);
verifyTrue(tc, chosen(end).isAspiration && chosen(end).layers(3));
verifyEqual(tc, chosen(end).location, 2);
verifyEqual(tc, agent.matrixLocation, 1);   % aspiring isn't moving
[~, chosen] = choose(tc, 0);
verifyFalse(tc, chosen(end).layers(3));
end

function testOptimismDrawStaysInRange(tc)
w = tc.TestData.world;
ap = w.agentParameters;
verifyEqual(tc, initializeAgent(ap, w.utilityVariables, w.modelParameters, 30, 1, 1).aspirationOptimism, 1);
ap.aspirationOptimismMean = 0.5; ap.aspirationOptimismSD = 0.5;
rng(4, 'twister');
v = arrayfun(@(k) initializeAgent(ap, w.utilityVariables, w.modelParameters, 30, 1, 1).aspirationOptimism, 1:300);
verifyGreaterThanOrEqual(tc, min(v), 0);
verifyLessThanOrEqual(tc, max(v), 1);
verifyGreaterThan(tc, std(v), 0.2);
end

function testReachableAspirationOfferedAtItsPlace(tc)
% Aspirations on. Certified in School, aspiring to Skilled at location 2:
% trainingTracker offers the Skilled plan as a candidate at location 2.
w = makeToyWorld('toyA', 1);
uv = w.utilityVariables;
agent = makeAgent(w, 1, [1 0 0 0 0 0], 50, []);
agent.training(6) = true;
agent.currentAspiration = logical([0 0 1 0 0 0]);
n = agent.numPeriodsEvaluate;
agent.currentPlan = makePlan([1 0 0 0 0 0; 0 0 1 0 0 0], [4 n-4], [false true], [1 2]);
rng(2, 'twister');
agent = trainingTracker(agent, uv, w.modelParameters, 0, 20);
verifyNotEmpty(tc, agent.bestPortfolios{2, end});
verifyTrue(tc, agent.bestPortfolios{2, end}(1).layers(3));
verifyEqual(tc, agent.bestPortfolios{2, end}(1).location, 2);
end

% ---------- helpers ----------

function [agent, chosen] = choose(tc, optimism)
w = tc.TestData.world;
uv = w.utilityVariables;
uv.hasOpenSlots(:) = true;
uv.utilityHistory(:) = 0;
uv.utilityHistory(1, 1, :) = 2.5;     % Unskilled 1 here: 10 a year
uv.utilityHistory(2, 3, :) = 4;       % Skilled at 2: 16 a year
agent = makeAgent(w, 1, [1 0 0 0 0 0], 100, []);
agent.knowsIncomeLocation(:, :) = 0;
agent.knowsIncomeLocation(1, 1) = 1;
agent.knowsIncomeLocation([2 3], 3) = 1;
agent.incomeLayersHistory(:) = false;
agent.incomeLayersHistory(1, 1, :) = true;
agent.incomeLayersHistory([2 3], 3, :) = true;
agent.rValue = 0; agent.discountRate = 0.01; agent.network = [];
agent.aspirationOptimism = optimism;
n = agent.numPeriodsEvaluate;
stay = makePlan([1 0 0 0 0 0; 1 0 0 0 0 0], [4 n-4], [false false], 1);
aspire = makePlan([1 0 0 0 0 0; 0 0 1 0 0 0], [4 n-4], [false true], 1);
agent.currentPlan = stay; agent.currentPortfolio = stay(1).layers;
agent.numBestPortfolio = 2; agent.numRandomPortfolio = 1;
agent.bestPortfolios = cell(w.numLocations, 2);
agent.bestPortfolios{1, 1} = aspire;
agent.bestPortfolios{1, 2} = stay;
agent.numBestLocation = 0; agent.numRandomLocation = 0;
agent.bestPortfolioValues(:) = 0;
rng(3, 'twister');
invariantLog('reset', 40, 'log');
agent = choosePortfolio(agent, uv, 33, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
chosen = agent.currentPlan;
end
