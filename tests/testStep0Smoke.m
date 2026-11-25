function tests = testStep0Smoke
%testStep0Smoke  Step 0: the toy cases run, and the checks don't change behaviour.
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

function testToyARunsToTheEnd(tc)
rng(1, 'twister');
out = midasMainLoop(toyConfig('toyA', {'modelParameters.numCycles', 2; 'modelParameters.numAgents', 50}), 'smoke toyA');
verifyTrue(tc, isfield(out, 'checks'));
verifyEqual(tc, numel(out.migrations), 18);
end

function testToyBRunsToTheEnd(tc)
rng(1, 'twister');
out = midasMainLoop(toyConfig('toyB', {'modelParameters.numCycles', 2; 'modelParameters.numAgents', 50}), 'smoke toyB');
verifyTrue(tc, isfield(out, 'checks'));
verifyEqual(tc, numel(out.migrations), 18);
end

function testChecksDoNotChangeBehaviour(tc)
% Same seed with checks off and on: identical model outputs.
rng(3, 'twister');
off = midasMainLoop(toyConfig('toyB', {'modelParameters.numCycles', 2; 'modelParameters.numAgents', 50; 'modelParameters.debugChecks', 0}), 'checks off');
rng(3, 'twister');
on = midasMainLoop(toyConfig('toyB', {'modelParameters.numCycles', 2; 'modelParameters.numAgents', 50}), 'checks on');
verifyFalse(tc, isfield(off, 'checks'));
verifyEqual(tc, off.migrations, on.migrations);
verifyEqual(tc, off.averageWealth, on.averageWealth);
verifyEqual(tc, off.countAgentsPerLayer, on.countAgentsPerLayer);
end

function testToyWorldAndAgentFixtures(tc)
world = makeToyWorld('toyA', 1);
verifyEqual(tc, world.numLayers, 6);
verifyEqual(tc, world.numLocations, 8);
agent = makeAgent(world, 1, [1 0 0 0 0 0], 50, []);
verifyEqual(tc, agent.wealth, 50);
verifyEqual(tc, size(agent.currentPortfolio), [1 6]);   % (D9) a logical row
verifyEqual(tc, [agent.currentPlan.duration], agent.numPeriodsEvaluate);
end

function testChecksHandleNewbornAtYearEnd(tc)
% A newborn has no income history yet; the checks must not fail at year-end.
world = makeToyWorld('toyB', 1);
older = makeAgent(world, 1, [1 0 0 0 0 0], 10, []);
older.incomeHistory = [1 2 3 4];
newborn = makeAgent(world, 1, [1 0 0 0 0 0], 0, []);
newborn.id = older.id + 1;
newborn.incomeHistory = 0;
invariantLog('reset', 8, 'log');
checkInvariants([older newborn], world.utilityVariables, world.modelParameters, 4, struct());
invariantLog('flush', 4);
s = invariantLog('get');
verifyEqual(tc, s.incomeMeanAnnual(4), 5, 'AbsTol', 1e-9);   % (10 + 0) / 2
end
