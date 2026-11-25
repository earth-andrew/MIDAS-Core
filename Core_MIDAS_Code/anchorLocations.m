function anchors = anchorLocations(agent, locationList, uv, modelParameters)
%anchorLocations  (Step 6b, M11) Anchor places to add to the places an agent
%   evaluates: the places it left most recently (agent.recentLocationsLeft,
%   most recent first, one row per place) that are not already in
%   locationList and where it has paid access costs or put in effort this
%   season; at most maxAnchorLocations of them (default 1). Returns a column
%   of place indices (empty when keepAnchorLocations is off).
%   Vectorised; the loop it replaces, which gives the same result, is kept
%   as tests/anchorLocationsReference.m. (Moving this out of choosePortfolio
%   also stopped it slowing the whole of choosePortfolio, 21 Nov 2026.)
anchors = zeros(0, 1);
if ~(isfield(modelParameters, 'keepAnchorLocations') && modelParameters.keepAnchorLocations > 0) || isempty(agent.recentLocationsLeft)
    return
end
maxAnchors = 1;
if isfield(modelParameters, 'maxAnchorLocations'), maxAnchors = modelParameters.maxAnchorLocations; end
candidates = agent.recentLocationsLeft(:, 1);
candidates = candidates(~ismember(candidates, locationList));
if isempty(candidates) || maxAnchors < 1, return; end
paidCodes = uv.utilityAccessCodesMat(logical(agent.accessCodesPaid(:)), :, candidates) > 0;   % codes x layers x candidates
paidThere = reshape(any(any(paidCodes, 1), 2), [], 1);
effortThere = any(agent.effortAccrued(candidates, :) > 0, 2);
anchors = candidates(paidThere | effortThere);
anchors = anchors(1:min(end, maxAnchors));
end
