function world = makeToyWorld(name, seed, overrides)
%makeToyWorld  Builds a toy world (map, livelihoods, agents) without running it.
%   world = makeToyWorld('toyA', 1) returns a struct with every buildWorld output,
%   for unit tests that call single model functions.

if nargin < 2, seed = 1; end
if nargin < 3, overrides = {}; end
rng(seed, 'twister');
inputs = toyConfig(name, overrides);
[world.agentParameters, world.modelParameters, world.networkParameters, world.mapParameters] = readParameters(inputs);
[world.agentList, world.aliveList, world.modelParameters, world.agentParameters, world.mapParameters, ...
    world.utilityVariables, world.mapVariables, world.demographicVariables] = ...
    buildWorld(world.modelParameters, world.mapParameters, world.agentParameters, world.networkParameters);
world.numLayers = size(world.utilityVariables.utilityHistory, 2);
world.numLocations = size(world.utilityVariables.utilityHistory, 1);
end
