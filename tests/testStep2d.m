function tests = testStep2d
%testStep2d  D5 (which livelihoods exist where) and the Toy C world.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
tc.TestData.oldDir = cd(repo);
tc.TestData.world = makeToyWorld('toyC', 1);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

function testAvailabilityAndScaleAsConfigured(tc)
uv = tc.TestData.world.utilityVariables;
verifyFalse(tc, any(uv.layerAvailable(1:2, 4:5), 'all'));     % no farming in cities
verifyFalse(tc, any(uv.layerAvailable(5:8, 3)));               % no skilled jobs in rural places
verifyTrue(tc, all(uv.layerAvailable(3:4, :), 'all'));
verifyEqual(tc, max(uv.utilityBaseLayers(1, 4, :)), 0);         % pays nothing where it doesn't exist
r = uv.utilityBaseLayers(1, 3, :) ./ uv.utilityBaseLayers(3, 3, :);
verifyEqual(tc, unique(round(r(isfinite(r)), 9)), round(2.0 / 1.4, 9));
end

function testStartingPlansUseOnlyWhatExists(tc)
w = tc.TestData.world;
agents = w.agentList(w.aliveList);
bad = 0;
for a = 1:numel(agents)
    bad = bad + any(agents(a).currentPortfolio & ~w.utilityVariables.layerAvailable(agents(a).matrixLocation, :));
end
verifyEqual(tc, bad, 0);
end

function testToyCRunsWithI4Holding(tc)
for name = {'toyC', 'toyCoff'}
    rng(1, 'twister');
    out = midasMainLoop(toyConfig(name{1}, {'modelParameters.numCycles', 3; 'modelParameters.numAgents', 60}), ['smoke ' name{1}]);
    verifyEqual(tc, sum(out.checks.I4, 'omitnan'), 0, name{1});
    verifyEqual(tc, sum(out.checks.I3, 'omitnan'), 0, name{1});
    verifyEqual(tc, sum(out.checks.I5, 'omitnan'), 0, name{1});
end
end

function testCapacityShareSetsEachPlacesCapacity(tc)
% Toy C: cities have the most room for skilled work and school, rural
% places none for skilled work; Toy B keeps the old shares everywhere.
uv = tc.TestData.world.utilityVariables;
verifyEqual(tc, uv.nExpected(5:8, 3), zeros(4, 1));
verifyGreaterThan(tc, uv.nExpected(1, 3) / max(1, uv.nExpected(1, 1)), uv.nExpected(3, 3) / max(1, uv.nExpected(3, 1)));
wB = makeToyWorld('toyB', 1);
r = wB.utilityVariables.nExpected(:, 3) ./ max(1, wB.utilityVariables.nExpected(:, 1));
verifyLessThan(tc, max(r), 0.2);   % about 5% / 40%
end
