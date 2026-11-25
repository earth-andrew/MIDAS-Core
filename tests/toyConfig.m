function inputs = toyConfig(name, overrides)
%toyConfig  Parameter overrides for the toy test cases (passed to midasMainLoop).
%   inputs = toyConfig('toyA')   aspirations on  (main test case)
%   inputs = toyConfig('toyB')   aspirations off
%   inputs = toyConfig('toyC')   a world meant to move and upskill (toyCoff: aspirations off)
%   inputs = toyConfig(name, {'modelParameters.numCycles', 2; ...})  extra overrides,
%   applied after the toy settings (later entries win).
%
%   The toys build on the benchmark setup in readParameters: a random map, six
%   livelihoods (unskilled 1-2, skilled [needs school], farm 1-2 [farm 2 needs
%   farm 1], school), farm income in Q4 only. Departures from the benchmarks:
%   non-zero moving and school costs, and starting wealth with spread.

if nargin < 2, overrides = {}; end

settings = {
    'modelParameters.numAgents',              200
    'mapParameters.numDivisionMean',          [2 2 2]
    'mapParameters.numDivisionSD',            [0 0 0]
    'modelParameters.spinupTime',             10
    'modelParameters.numCycles',              10
    'modelParameters.smallFarmCost',          10
    'modelParameters.largeFarmCost',          20
    'modelParameters.educationCost',          5
    'mapParameters.movingAdminCosts',         [0; 5; 10; 20]
    'agentParameters.wealthMean',             20
    'agentParameters.wealthSD',               10
    'modelParameters.placeAttachmentFlag',    0
    'modelParameters.shockExperiment',        0
    'modelParameters.visualizeYN',            0
    'modelParameters.listTimeStepYN',         1
    'modelParameters.saveImg',                false
    'modelParameters.debugChecks',            1
    'networkParameters.agentPreAllocation',   600
    'networkParameters.nonZeroPreAllocation', 6000
    };

switch name
    case 'toyA'
        settings(end+1, :) = {'modelParameters.aspirationsFlag', 1};
    case 'toyB'
        settings(end+1, :) = {'modelParameters.aspirationsFlag', 0};
    case {'toyC', 'toyCoff'}
        % Toy C: a world meant to move. Places 1-2 are cities (wages x1.5,
        % skilled x2, no farming), 3-4 towns, 5-8 rural (farming x1.3, wages
        % x0.8, no skilled jobs). Patient agents (risk preferences at the default) with more
        % starting wealth; school takes 2 years. toyCoff = aspirations off.
        scale = toyCScale();
        unavailable = [1 4; 1 5; 2 4; 2 5; 5 3; 6 3; 7 3; 8 3];
        settings = [settings; {
            'modelParameters.aspirationsFlag',      double(strcmp(name, 'toyC'))
            'modelParameters.locationLayerScale',   scale
            'modelParameters.layerUnavailable',     unavailable
            'modelParameters.capacityShare',        toyCCapacity()
            'modelParameters.schoolLength',         8
            'agentParameters.discountRateMean',     0.04
            'agentParameters.wealthMean',           40
            'agentParameters.wealthSD',             20
            }];
    case 'twoLocation'
        % Step 6b: two places. Home (1) has farming only (farm 1 works two
        % quarters and pays once a year; farm 2 stacks on it); the city (2)
        % has wage work only (unskilled 1 and 2). Moving cost m (any move)
        % via overrides of mapParameters.movingAdminCosts = m * [0; 1; 1; 1].
        % Aspirations off.
        settings = [settings; {
            'modelParameters.aspirationsFlag',      0
            'modelParameters.numAgents',            100
            'mapParameters.numDivisionMean',        [1 1 2]
            'mapParameters.movingCostPerMile',      0
            'mapParameters.movingAdminCosts',       2 * [0; 1; 1; 1]
            'modelParameters.layerUnavailable',     [1 1; 1 2; 1 3; 2 3; 2 4; 2 5]
            'modelParameters.earnedSeasonalIncome', 1
            }];
    otherwise
        error('toyConfig:unknown', 'Unknown toy configuration: %s', name);
end
settings(end+1, :) = {'modelParameters.shortName', name};
settings(end+1, :) = {'modelParameters.runID', name};

settings = [settings; overrides];
inputs = table(settings(:, 1), settings(:, 2), 'VariableNames', {'parameterNames', 'parameterValues'});
end
