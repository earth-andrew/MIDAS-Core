function tests = testStep2
%testStep2  Step 2: experience every quarter (M2), and sharing never makes
%   wealth NaN (M14). Toy livelihoods: 1 Unskilled 1 (4 quarters to
%   certify), ..., 6 School.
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

function testCertifiedAfterMinimumQuartersHeld(tc)
w = tc.TestData.world;
agent = makeAgent(w, 1, [1 0 0 0 0 0], 50, []);
minQ = w.utilityVariables.utilityDuration(1, 1);
for q = 1:minQ - 1
    agent = gainExperience(agent, w.utilityVariables, w.modelParameters, q);
end
verifyEqual(tc, agent.experience(1), minQ - 1);
verifyFalse(tc, agent.training(1));
agent = gainExperience(agent, w.utilityVariables, w.modelParameters, minQ);
verifyTrue(tc, agent.training(1));
verifyEqual(tc, agent.experience(2:6)', zeros(1, 5));   % nothing held, nothing gained
end

function testDiplomaRecordedOnceWhenSchoolCompletes(tc)
w = tc.TestData.world;
agent = makeAgent(w, 1, [0 0 0 0 0 1], 50, []);
L = w.utilityVariables.utilityDuration(6, 1);
for q = 1:L + 3
    agent = gainExperience(agent, w.utilityVariables, w.modelParameters, q);
end
verifyEqual(tc, agent.diploma, L);
end

function testExperienceEveryQuarterInARun(tc)
% With experience gained in the main loop, I9 holds in every quarter,
% whether or not the agent made a decision that quarter.
for name = {'toyA', 'toyB'}
    rng(1, 'twister');
    out = midasMainLoop(toyConfig(name{1}, {'modelParameters.numCycles', 2; 'modelParameters.numAgents', 50}), ['I9 ' name{1}]);
    i9 = out.checks.I9;
    verifyEqual(tc, sum(i9(2:end), 'omitnan'), 0, name{1});
end
end

function testNoNaNWealthInARun(tc)
rng(2, 'twister');
out = midasMainLoop(toyConfig('toyB', {'modelParameters.numCycles', 4; 'modelParameters.numAgents', 50}), 'I3 toyB');
verifyEqual(tc, sum(out.checks.I3, 'omitnan'), 0);
end

% ---------- seasons in the forecast (F2, D8) ----------

function testForecastSeasonsLineUpInEveryQuarter(tc)
% Ag 1 pays 50 in the fourth quarter of each year (t = 4, 8, ...) and 0
% otherwise. Whatever quarter the agent decides in, the forecast has 50
% exactly in the periods that fall in a fourth quarter (period k is
% quarter currentT + k - 1).
[w, agent] = seasonalWorld(tc);
for currentT = 33:36
    rng(currentT, 'twister');
    f = forecastIncome(agent, w.utilityVariables, 1, currentT, w.modelParameters);
    k = 1:agent.numPeriodsEvaluate;
    expected = 50 * (mod(currentT + k - 1, 4) == 0);
    verifyEqual(tc, f(4, :), expected, sprintf('currentT = %d', currentT));
end
end

function testForecastSeasonsLineUpWhenFillingGaps(tc)
% Same, when the agent has seen only some past quarters (every season at
% least once), so the forecast is mostly built by filling gaps.
[w, agent] = seasonalWorld(tc);
rng(4, 'twister');
seen = false(1, 40);
seen([17 21 22 27 32]) = true;       % each season at least once in every window used
seen(30) = true;
agent.incomeLayersHistory(:) = false;
agent.incomeLayersHistory(1, 4, seen) = true;
for currentT = 33:36
    f = forecastIncome(agent, w.utilityVariables, 1, currentT, w.modelParameters);
    k = 1:agent.numPeriodsEvaluate;
    expected = 50 * (mod(currentT + k - 1, 4) == 0);
    verifyEqual(tc, f(4, :), expected, sprintf('currentT = %d', currentT));
end
end

function testForecastIgnoresThisQuartersIncome(tc)
% Income for the quarter being decided hasn't been paid, so it can't be
% in the forecast even if the agent has 'seen' that cell.
[w, agent] = seasonalWorld(tc);
w.utilityVariables.utilityHistory(1, 4, 36) = 999;
f = forecastIncome(agent, w.utilityVariables, 1, 36, w.modelParameters);
verifyFalse(tc, any(f(:) == 999));
end

function [w, agent] = seasonalWorld(tc)
w = tc.TestData.world;
w.utilityVariables.utilityHistory(:) = 0;
w.utilityVariables.utilityHistory(1, 4, 4:4:end) = 50;
agent = makeAgent(w, 1, [0 0 0 1 0 0], 50, []);
agent.numPeriodsMemory = 16;
end

% ---------- duplicates on the whole plan (M3), runners (M6) ----------

function testDuplicatesJudgedOnTheWholePlan(tc)
% At home. Two plans share a first stage but aim at different later
% stages, and a third is an exact copy of the current plan: the two
% different plans are both weighed, the copy only once. (Aspirations off,
% so trainingTracker leaves the plans as they are.)
w = makeToyWorld('toyB', 1);
uv = w.utilityVariables;
agent = makeAgent(w, 1, [1 0 0 0 0 0], 100, []);
n = agent.numPeriodsEvaluate;
agent.currentPlan = makePlan([1 0 0 0 0 0; 0 1 0 0 0 0], [4 n-4], [false true], 1);
agent.currentPortfolio = agent.currentPlan(1).layers;
agent.numBestPortfolio = 2; agent.numRandomPortfolio = 1;   % 3 candidates: current + 2 best
agent.bestPortfolios = cell(w.numLocations, 2);
agent.bestPortfolios{1, 1} = makePlan([1 0 0 0 0 0; 0 0 1 0 0 0], [4 n-4], [false true], 1);
agent.bestPortfolios{1, 2} = agent.currentPlan;
agent.numBestLocation = 0; agent.numRandomLocation = 0;    % home only
agent.bestPortfolioValues(:) = 0;
rng(1, 'twister');
invariantLog('reset', 40, 'log');
choosePortfolio(agent, uv, 30, w.modelParameters, w.mapParameters, w.demographicVariables, w.mapVariables);
invariantLog('flush', 30);
s = invariantLog('get');
verifyEqual(tc, s.nCandidatesHome(30), 2);
end

function testRunnersDoNotLoadOverrideFolder(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
runners = dir(fullfile(repo, 'run*.m'));
for k = 1:numel(runners)
    txt = fileread(fullfile(repo, runners(k).name));
    verifyEmpty(tc, strfind(txt, 'Override_Core_MIDAS_Code'), runners(k).name);
end
end

% ---------- plans are structs (D9) ----------

function testDrawnPlansAreValid(tc)
% 1,000 draws each with aspirations on and off: every plan is a struct of
% stages with logical 1 x 6 layers and whole durations summing to the
% horizon, its first stage firm; with aspirations off, one stage lasting the
% whole horizon.
for name = {'toyA', 'toyB'}
    w = makeToyWorld(name{1}, 1);
    uv = w.utilityVariables;
    agent = makeAgent(w, 1, false(1, 6), 30, []);
    selectable = selectableFlag(uv.utilityPrereqs, [], [], agent.training, agent.experience, [], [], uv.utilityDuration(:,2));
    rng(12, 'twister');
    bad = 0;
    for k = 1:1000
        p = createPortfolio([], 1:6, uv.utilityTimeConstraints, uv.utilityPrereqs, agent.pAddFitElement, ...
            agent.training, agent.experience, uv.utilityAccessCosts, uv.utilityDuration, agent.numPeriodsEvaluate, ...
            selectable, zeros(1, 6, 4), agent.wealth, 0, uv.utilityAccessCodesMat, w.modelParameters, zeros(1, 6));
        d = [p.duration];
        ok = isstruct(p) && all(arrayfun(@(st) islogical(st.layers) && isequal(size(st.layers), [1 6]), p)) && ...
            all(d >= 0) && all(d == round(d)) && sum(d) == agent.numPeriodsEvaluate && ~p(1).isAspiration;
        if strcmp(name{1}, 'toyB')
            ok = ok && numel(p) == 1 && d == agent.numPeriodsEvaluate;
        end
        bad = bad + ~ok;
    end
    verifyEqual(tc, bad, 0, name{1});
end
end
