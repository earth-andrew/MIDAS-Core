function tests = testSpeedHelpers
%testSpeedHelpers  The vectorised M11 and D11 helpers (anchorLocations,
%   seasonalHolding) give exactly what the loops they replaced gave, over
%   many random cases.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
addpath(fullfile(repo, 'tests'));
tc.TestData.oldDir = cd(repo);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

function testAnchorLocationsMatchesLoop(tc)
rng(11, 'twister');
nPlaces = 8; nLayers = 6; nCodes = 5;
for trial = 1:2000
    uv.utilityAccessCodesMat = double(rand(nCodes, nLayers, nPlaces) < 0.15);
    nRecent = randi([0 5]);
    places = randperm(nPlaces, nRecent)';
    agent = struct('recentLocationsLeft', [places, randi(40, nRecent, 1)], ...
        'accessCodesPaid', rand(nCodes, 1) < 0.4, ...
        'effortAccrued', (rand(nPlaces, nLayers) < 0.1) .* rand(nPlaces, nLayers));
    locationList = randperm(nPlaces, randi([1 4]))';
    mp = struct('keepAnchorLocations', double(rand < 0.9), 'maxAnchorLocations', randi([0 3]));
    expected = anchorLocationsReference(agent, locationList, uv, mp);
    got = anchorLocations(agent, locationList, uv, mp);
    verifyEqual(tc, got(:), expected(:), sprintf('trial %d', trial));
end
end

function testAnchorLocationsDefaultsToOne(tc)
uv.utilityAccessCodesMat = ones(1, 2, 4);
agent = struct('recentLocationsLeft', [3 10; 2 8; 4 5], 'accessCodesPaid', true, 'effortAccrued', zeros(4, 2));
got = anchorLocations(agent, 1, uv, struct('keepAnchorLocations', 1));
verifyEqual(tc, got, 3);
verifyEmpty(tc, anchorLocations(agent, 1, uv, struct('keepAnchorLocations', 0)));
end

function testSeasonalHoldingMatchesLoop(tc)
rng(12, 'twister');
nLayers = 6;
for trial = 1:3000
    seasonalLayer = rand(1, nLayers) < 0.4;
    N = randi([1 16]);
    nStages = randi([1 4]);
    plan = struct('layers', {}, 'duration', {}, 'isAspiration', {}, 'location', {});
    for k = 1:nStages
        plan(k).layers = rand(1, nLayers) < 0.3;
        plan(k).duration = randi([0 8]);
        plan(k).isAspiration = (k == nStages) && rand < 0.4;
        plan(k).location = 1;
    end
    nEval = randi([1 N]);
    expected = seasonalHoldingReference(plan, seasonalLayer, [nLayers N], nEval);
    got = seasonalHolding(plan, seasonalLayer, [nLayers N], nEval);
    verifyEqual(tc, got, expected, sprintf('trial %d', trial));
end
end
