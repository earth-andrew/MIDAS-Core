function costs = layerEntryCosts(utilityVariables, location, accessCodesPaid)
%layerEntryCosts  What it would cost the agent to enter each livelihood at
%   LOCATION on its own: the access costs of the codes that livelihood
%   needs there and the agent hasn't paid. 1 x numLayers. (Step 2, #5:
%   createPortfolio's back-cast compared savings with utilityCosts(layer),
%   which is a code number from the cost table, not a cost.)
if isempty(location)   % a preallocated agent not yet placed
    costs = zeros(1, size(utilityVariables.utilityAccessCodesMat, 2));
    return
end
needed = squeeze(utilityVariables.utilityAccessCodesMat(:, :, location)) > 0;   % codes x layers
unpaid = ~logical(accessCodesPaid(:));
costs = (utilityVariables.utilityAccessCosts(:, 2) .* unpaid)' * needed;
end
