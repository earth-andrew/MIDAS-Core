function [codes, newCosts] = candidateAccessCodes(layers, location, utilityVariables, accessCodesPaid)
%candidateAccessCodes  Access codes a candidate's livelihoods need in a location,
%   leaving out those the agent has already paid, and their total cost.
%   layers is a 1 x numLayers logical (the candidate's first stage).
codes = reshape(any(utilityVariables.utilityAccessCodesMat(:, logical(layers), location), 2), [], 1);
codes(accessCodesPaid) = false;
newCosts = sum(utilityVariables.utilityAccessCosts(codes, 2));
end
