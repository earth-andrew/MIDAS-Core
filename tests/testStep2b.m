function tests = testStep2b
%testStep2b  Step 2 (#3-#5): the back-cast's cost check uses real entry
%   costs; agents aspire only to livelihoods they know; later stages'
%   access costs count in a plan's value. Toy livelihoods: 1 Unskilled 1,
%   2 Unskilled 2, 3 Skilled, 4 Ag 1 (code 1, cost 10), 5 Ag 2 (code 2,
%   cost 20), 6 School (code 3, cost 5), per location.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
tc.TestData.oldDir = cd(repo);
tc.TestData.worldA = makeToyWorld('toyA', 1);
tc.TestData.worldB = makeToyWorld('toyB', 1);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

function testEntryCostsAreUnpaidCodeCosts(tc)
uv = tc.TestData.worldB.utilityVariables;
paid = false(size(uv.utilityAccessCodesMat, 1), 1);
c = layerEntryCosts(uv, 1, paid);
verifyEqual(tc, c, [0 0 0 10 20 5]);
code2 = find(uv.utilityAccessCodesMat(:, 5, 1));
paid(code2) = true;
c = layerEntryCosts(uv, 1, paid);
verifyEqual(tc, c(5), 0);
end

function testSavingStageWhenAspirationCostsMoreThanSavings(tc)
% Aspirations on, no savings and no income. An untrained agent who draws
% Unskilled 2 back-casts to Unskilled 1 first. If entering Unskilled 2
% costs 50 here, the plan gets a saving stage; if it costs nothing, not.
w = tc.TestData.worldA;
uv = w.utilityVariables;
agent = makeAgent(w, 1, false(1, 6), 0, []);
uv.utilityTimeConstraints([4 5 6], 2:end) = 0.9;   % nothing else fits beside U1
withCost = 0; withoutCost = 0;
for k = 1:100
    rng(k, 'twister');
    p = draw(agent, uv, w.modelParameters, 2, [0 50 0 0 0 0]);
    withCost = withCost + (sum(~[p.isAspiration]) >= 2);
    rng(k, 'twister');
    p = draw(agent, uv, w.modelParameters, 2, zeros(1, 6));
    withoutCost = withoutCost + (sum(~[p.isAspiration]) >= 2);
end
verifyGreaterThan(tc, withCost, 0);
verifyEqual(tc, withoutCost, 0);
end

function testAspireOnlyToKnownLivelihoods(tc)
% Aspirations on. An agent drawing from School only: Skilled (which needs
% School completed) is an aspiration only if the agent knows Skilled here.
w = tc.TestData.worldA;
uv = w.utilityVariables;
agent = makeAgent(w, 1, false(1, 6), 50, []);
unknown = 0; known = 0;
for k = 1:100
    rng(k, 'twister');
    p = draw(agent, uv, w.modelParameters, 6, zeros(1, 6));
    unknown = unknown + any(arrayfun(@(st) st.isAspiration && st.layers(3), p));
    rng(k, 'twister');
    p = draw(agent, uv, w.modelParameters, [3 6], zeros(1, 6));
    known = known + any(arrayfun(@(st) st.isAspiration && st.layers(3), p));
end
verifyEqual(tc, unknown, 0);
verifyGreaterThan(tc, known, 0);
end

function testLaterStageAccessCostsCount(tc)
% At home, risk-neutral, choosing between two plans that start alike
% (Unskilled 1 for a year): then farming (Ag 1 + Ag 2, paying 30 a year in
% the fourth quarter) or more Unskilled 1 (10 a year). Farming wins when
% Ag 2's access code costs nothing, and loses when it costs 1e6, paid when
% that stage starts.
verifyTrue(tc, choosesFarming(tc, 0));
verifyFalse(tc, choosesFarming(tc, 1e6));
end

% ---------- helpers ----------

function p = draw(agent, uv, mp, layers, costs)
selectable = selectableFlag(uv.utilityPrereqs, [], [], agent.training, agent.experience, [], [], uv.utilityDuration(:,2));
p = createPortfolio([], layers, uv.utilityTimeConstraints, uv.utilityPrereqs, 1, ...
    agent.training, agent.experience, uv.utilityAccessCosts, uv.utilityDuration, ...
    agent.numPeriodsEvaluate, selectable, zeros(1, 6, mp.cycleLength), agent.wealth, 0, ...
    uv.utilityAccessCodesMat, mp, costs);
end

function yes = choosesFarming(tc, ag2Cost)
w = tc.TestData.worldB;
uv = w.utilityVariables;
uv.hasOpenSlots(:) = true;
uv.utilityHistory(:) = 0;                        % incomes set by hand, at location 1
uv.utilityHistory(1, 1, :) = 2.5;                % Unskilled 1: 10 a year
uv.utilityHistory(1, 4, 4:4:end) = 10;           % Ag 1: 10 a year, in Q4
uv.utilityHistory(1, 5, 4:4:end) = 20;           % Ag 2: 20 a year, in Q4
code2 = find(uv.utilityAccessCodesMat(:, 5, 1));
uv.utilityAccessCosts(code2, 2) = ag2Cost;
agent = makeAgent(w, 1, [1 0 0 0 0 0], 1e7, []);
agent.rValue = 0;                        % risk-neutral, so only totals matter
agent.discountRate = 0.01;
agent.network = [];
n = agent.numPeriodsEvaluate;
stayU1 = makePlan([1 0 0 0 0 0; 1 0 0 0 0 0], [4 n-4], [false true], 1);
farm = makePlan([1 0 0 0 0 0; 0 0 0 1 1 0], [4 n-4], [false true], 1);
agent.currentPlan = stayU1;
agent.currentPortfolio = stayU1(1).layers;
agent.numBestPortfolio = 2; agent.numRandomPortfolio = 1;
agent.bestPortfolios = cell(w.numLocations, 2);
agent.bestPortfolios{1, 1} = farm;
agent.bestPortfolios{1, 2} = stayU1;
agent.numBestLocation = 0; agent.numRandomLocation = 0;
agent.bestPortfolioValues(:) = 0;
rng(3, 'twister');
invariantLog('reset', 40, 'log');
agent = choosePortfolio(agent, uv, 33, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
yes = numel(agent.currentPlan) > 1 && agent.currentPlan(2).layers(5);
end
