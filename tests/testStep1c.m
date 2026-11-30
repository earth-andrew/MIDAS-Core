function tests = testStep1c
%testStep1c  Step 1c: two kinds of prerequisite (STACK and COMPLETE), the
%   back-cast's income check, the fill-up draw, and random learning.
%   Toy livelihoods: 1 Unskilled 1, 2 Unskilled 2, 3 Skilled, 4 Ag 1,
%   5 Ag 2, 6 School. Links: Ag 2 stacks on Ag 1; Unskilled 2 needs
%   Unskilled 1 completed; Skilled needs School completed.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
tc.TestData.oldDir = cd(repo);
tc.TestData.worldB = makeToyWorld('toyB', 1);
tc.TestData.worldA = makeToyWorld('toyA', 1);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

% ---------- the two kinds of link ----------

function testToyLinkTypes(tc)
[stack, complete] = prereqLinks(tc.TestData.worldB.utilityVariables.utilityPrereqs);
expectedStack = false(6); expectedStack(5, 4) = true;
expectedComplete = false(6); expectedComplete(2, 1) = true; expectedComplete(3, 6) = true;
verifyEqual(tc, stack, expectedStack);
verifyEqual(tc, complete, expectedComplete);
end

function testStackedPrereqsFollowChains(tc)
% Bangladesh-style Q1..Q3 chain: drawing Q3 brings Q2 and Q1; a COMPLETE
% link is never added.
P = eye(4); P(2, 1) = 1; P(3, 2) = 1; P(4, 3) = 2;
verifyEqual(tc, addStackedPrereqs([false false true false], P), [true true true false]);
verifyEqual(tc, addStackedPrereqs([false false false true]', P), [false false false true]');
end

function testEnforceDropsLayerWithoutItsStack(tc)
P = tc.TestData.worldB.utilityVariables.utilityPrereqs;
all6 = true(6, 1);
verifyEqual(tc, enforcePrereqs([0 0 0 0 1 0], P, all6), false(1, 6));            % Ag 2 alone
verifyEqual(tc, enforcePrereqs([0 0 0 1 1 0], P, all6), logical([0 0 0 1 1 0]));   % Ag 1 + Ag 2
noAg1 = all6; noAg1(4) = false;
verifyEqual(tc, enforcePrereqs([1 0 0 1 1 0], P, noAg1), logical([1 0 0 0 0 0])); % Ag 1 blocked, so Ag 2 goes
end

function testSelectableNeedsCompletedPrereqs(tc)
w = tc.TestData.worldB;
uv = w.utilityVariables;
agent = makeAgent(w, 1, false(1, 6), 50, []);
s = selectableFlag(uv.utilityPrereqs, [], [], agent.training, agent.experience, [], [], uv.utilityDuration(:,2));
verifyEqual(tc, s', logical([1 0 0 1 1 1]));      % U2 and Skilled closed; Ag 2 open (stack)
agent.training(1) = true;
s = selectableFlag(uv.utilityPrereqs, [], [], agent.training, agent.experience, [], [], uv.utilityDuration(:,2));
verifyTrue(tc, s(2));                             % U2 open once U1 is completed
agent.experience(6) = uv.utilityDuration(6, 2);
s = selectableFlag(uv.utilityPrereqs, [], [], agent.training, agent.experience, [], [], uv.utilityDuration(:,2));
verifyFalse(tc, s(6));                            % school closes after schoolLength
end

function testCertificationNeedsAQuarterOfDoingIt(tc)
% With a minimum duration of 0, an agent who has never held U1 isn't
% certified in it; one quarter of holding it certifies.
w = tc.TestData.worldB;
uv = w.utilityVariables;
uv.utilityDuration(1, 1) = 0;
idle = makeAgent(w, 1, false(1, 6), 50, []);
idle = gainExperience(idle, uv, w.modelParameters, 20);   %(Step 2: certification moved here)
verifyFalse(tc, idle.training(1));
worker = makeAgent(w, 1, [1 0 0 0 0 0], 50, []);
worker = gainExperience(worker, uv, w.modelParameters, 20);
verifyTrue(tc, worker.training(1));
end

% ---------- draws ----------

function testRandomDrawOfAg2BringsAg1(tc)
w = tc.TestData.worldB;
uv = w.utilityVariables;
agent = makeAgent(w, 1, false(1, 6), 50, []);
rng(3, 'twister');
for k = 1:20
    p = drawRandom(agent, uv, w.modelParameters, 5, 1);
    verifyEqual(tc, p(1).layers, logical([0 0 0 1 1 0]));
end
end

function testAccessCostsOfStackAreBothCounted(tc)
uv = tc.TestData.worldB.utilityVariables;
[codes, cost] = candidateAccessCodes([0 0 0 1 1 0], 1, uv, false(size(uv.utilityAccessCodesMat, 1), 1));
ag1Codes = any(uv.utilityAccessCodesMat(:, 4, 1), 2);
ag2Codes = any(uv.utilityAccessCodesMat(:, 5, 1), 2);
verifyEqual(tc, codes, ag1Codes | ag2Codes);
verifyEqual(tc, cost, sum(uv.utilityAccessCosts(ag1Codes | ag2Codes, 2)));
verifyGreaterThan(tc, cost, sum(uv.utilityAccessCosts(ag2Codes & ~ag1Codes, 2)));
end

function testFillUpDrawsVaryAndFit(tc)
% Aspirations on. An untrained agent who draws U2 back-casts: U1 now,
% then fills spare time. The fill must not always take the lowest-numbered
% layer (Ag 1), and every plan must fit in the time available.
w = tc.TestData.worldA;
uv = w.utilityVariables;
agent = makeAgent(w, 1, false(1, 6), 500, []);
rng(5, 'twister');
filled = false(1, 6);
for k = 1:300
    p = drawRandom(agent, uv, w.modelParameters, 2, 1);
    near = p(1).layers;
    verifyTrue(tc, near(1));                          % U1, the prerequisite
    verifyFalse(tc, near(2));                         % U2 isn't open yet
    verifyLessThanOrEqual(tc, max(timeCalc(uv.utilityTimeConstraints, near, w.modelParameters)), 1 + 1e-12);
    filled = filled | near;
end
verifyTrue(tc, filled(4) && filled(6));               % both Ag 1 and School get drawn
end

function testCertifiedPathOpensLaterInThePlan(tc)
% Aspirations on. Drawing U2 with no savings: if the plan has a medium
% stage after the U1 stage, the agent will be certified in U1 by then, so
% that stage may hold U2 (before Step 1c it was judged by today's
% certifications, so it never could).
w = tc.TestData.worldA;
uv = w.utilityVariables;
uv.utilityTimeConstraints([4 5 6], 2:end) = 0.9;  % nothing else fits beside U1, so U2 has room later
agent = makeAgent(w, 1, false(1, 6), 0, []);
rng(11, 'twister');
sawMedium = false; mediumHasU2 = false;
for k = 1:300
    p = drawRandom(agent, uv, w.modelParameters, 2, 1, [0 50 0 0 0 0]);   % U2 costs more than the agent has, so it saves first
    medium = p(2:end);
    medium = medium(~[medium.isAspiration]);       % firm stages after the first
    if ~isempty(medium)
        sawMedium = true;
        mediumHasU2 = mediumHasU2 || any(arrayfun(@(st) st.layers(2), medium));
    end
end
assumeTrue(tc, sawMedium, 'no medium stage was drawn, so this case was not exercised');
verifyTrue(tc, mediumHasU2);
end

function testReachableAspirationBecomesACandidateNotThePlan(tc)
% Aspirations on. An agent holding Ag 1 whose aspiration is Ag 2 (reachable
% at once, since it stacks): trainingTracker leaves the current plan alone
% and offers an Ag 1 + Ag 2 plan as a candidate at home.
w = tc.TestData.worldA;
uv = w.utilityVariables;
agent = makeAgent(w, 3, [0 0 0 1 0 0], 50, []);
agent.currentAspiration = logical([0 0 0 0 1 0]);
before = agent.currentPortfolio;
rng(2, 'twister');
agent = trainingTracker(agent, uv, w.modelParameters, 0, 20);
verifyEqual(tc, agent.currentPortfolio, before);
candidate = agent.bestPortfolios{3, end};
verifyNotEmpty(tc, candidate);
verifyTrue(tc, all(candidate(1).layers([4 5])));
end

% ---------- back-cast income, start-up, learning ----------

function testKnownRecentIncomeUsesOnlyWhatAgentHasSeen(tc)
w = tc.TestData.worldB;
uv = w.utilityVariables;
uv.utilityHistory = reshape(1:numel(uv.utilityHistory), size(uv.utilityHistory));
agent = makeAgent(w, 1, false(1, 6), 50, []);
agent.incomeLayersHistory(:) = false;
agent.numPeriodsMemory = 8;
T = 30;
agent.incomeLayersHistory(2, 1, T - 1) = true;     % seen last quarter at location 2
agent.incomeLayersHistory(2, 4, T - 5) = true;     % same quarter, a year earlier
agent.incomeLayersHistory(2, 4, T - 13) = true;    % outside the memory window
r = knownRecentIncome(agent, uv, 2, T, w.modelParameters);
verifyEqual(tc, size(r), [1 6 4]);
verifyEqual(tc, r(1, 1, 4), uv.utilityHistory(2, 1, T - 1));
verifyEqual(tc, r(1, 4, 4), uv.utilityHistory(2, 4, T - 5));
r(1, [1 4], 4) = 0;
verifyEqual(tc, nnz(r), 0);                        % nothing else, and not location 1's data
end

function testCountRandomLearnIsAtLeastOne(tc)
w = tc.TestData.worldB;
ap = w.agentParameters;
ap.randomLearnCountSD = 0;
ap.randomLearnCountMean = 5;
a = initializeAgent(ap, w.utilityVariables, w.modelParameters, 30, 1, 1);
verifyEqual(tc, a.countRandomLearn, 5);
ap.randomLearnCountMean = 0;
a = initializeAgent(ap, w.utilityVariables, w.modelParameters, 30, 1, 1);
verifyEqual(tc, a.countRandomLearn, 1);
end

function testStartingPlansRespectPrerequisites(tc)
for name = {'worldA', 'worldB'}
    w = tc.TestData.(name{1});
    agents = w.agentList(w.aliveList);
    [stack, complete] = prereqLinks(w.utilityVariables.utilityPrereqs);
    report = {};
    for a = 1:numel(agents)
        held = logical(agents(a).currentPortfolio(1, 1:6));
        bad = any(stack(held, :) & ~held, 2) | any(complete(held, :) & ~agents(a).training(:)', 2);
        if any(bad)
            report{end+1} = sprintf('held %s  trained %s  aspiration %s  rows %d', ...
                mat2str(double(held)), mat2str(double(agents(a).training(:)')), ...
                mat2str(double(agents(a).currentAspiration(:)')), numel(agents(a).currentPlan)); %#ok<AGROW>
        end
    end
    report = unique(report);
    verifyEmpty(tc, report, sprintf('%s: %s', name{1}, strjoin(report, ' | ')));
end
end

function testI5ReadsBothKindsOfLink(tc)
w = tc.TestData.worldB;
ag2Alone = makeAgent(w, 1, [0 0 0 0 1 0], 50, []);
u2Uncertified = makeAgent(w, 1, [1 1 0 0 0 0], 50, []);
u2Certified = makeAgent(w, 1, [0 1 0 0 0 0], 50, []);
u2Certified.training(1) = true;
ag2Stacked = makeAgent(w, 1, [0 0 0 1 1 0], 50, []);
verifyEqual(tc, i5Count(w, ag2Alone), 1);
verifyEqual(tc, i5Count(w, u2Uncertified), 1);   % holding U1 isn't completing it
verifyEqual(tc, i5Count(w, u2Certified), 0);
verifyEqual(tc, i5Count(w, ag2Stacked), 0);
end

% ---------- helpers ----------

function p = drawRandom(agent, uv, mp, layers, pAdd, costs)
if nargin < 6, costs = layerEntryCosts(uv, 1, agent.accessCodesPaid); end
selectable = selectableFlag(uv.utilityPrereqs, [], [], agent.training, agent.experience, [], [], uv.utilityDuration(:,2));
p = createPortfolio([], layers, uv.utilityTimeConstraints, uv.utilityPrereqs, pAdd, ...
    agent.training, agent.experience, uv.utilityAccessCosts, uv.utilityDuration, ...
    agent.numPeriodsEvaluate, selectable, zeros(1, size(uv.utilityHistory, 2), mp.cycleLength), ...
    agent.wealth, 0, uv.utilityAccessCodesMat, mp, costs);
end

function n = i5Count(w, agent)
agent.id = 1;
invariantLog('reset', 2, 'log');
checkInvariants(agent, w.utilityVariables, w.modelParameters, 1, struct());
invariantLog('flush', 1);
s = invariantLog('get');
n = s.I5(1);
end
