function agent = makeAgent(world, location, layers, wealth, paidCodes)
%makeAgent  Hand-builds one adult agent in a toy world, for unit tests.
%   agent = makeAgent(world, location, layers, wealth, paidCodes)
%     location   matrix index of the agent's region
%     layers     1 x numLayers logical, livelihoods held now
%     wealth     starting wealth
%     paidCodes  indices of access codes already paid (may be [])
%   The agent knows every region's full income history and has no network.

if nargin < 5, paidCodes = []; end
cityID = world.mapVariables.locations.cityID(location);
agent = initializeAgent(world.agentParameters, world.utilityVariables, world.modelParameters, 30, 1, cityID);
agent.id = 1e6;
agent.DOB = 0;
agent.matrixLocation = location;
agent.wealth = wealth;
agent.currentPlan = makePlan(logical(layers(:)'), agent.numPeriodsEvaluate, false, location);   % (D9)
agent.currentPortfolio = agent.currentPlan(1).layers;
agent.currentAspiration = false(1, world.numLayers);
agent.accessCodesPaid(paidCodes) = true;
agent.knowsIncomeLocation(:, :) = 1;
agent.incomeLayersHistory(:) = true;
agent.network = [];
agent.bList(:) = 1;                    % unweighted income (M15) unless a test sets otherwise
agent.expectedProbOpening(:) = 1;      % certain to get in
end
