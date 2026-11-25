function anchors = anchorLocationsReference(agent, locationList, utilityVariables, modelParameters)
%anchorLocationsReference  The M11 anchor search as it was written inside
%   choosePortfolio until 21 Nov 2026 (a loop), kept to check that the
%   vectorised anchorLocations gives the same result.
anchors = zeros(0, 1);
if isfield(modelParameters, 'keepAnchorLocations') && modelParameters.keepAnchorLocations > 0 && ~isempty(agent.recentLocationsLeft)
    maxAnchors = 1;
    if isfield(modelParameters, 'maxAnchorLocations'), maxAnchors = modelParameters.maxAnchorLocations; end
    a = [];
    for indexR = 1:size(agent.recentLocationsLeft, 1)
        l = agent.recentLocationsLeft(indexR, 1);
        if numel(a) >= maxAnchors, break; end
        if ismember(l, locationList), continue; end
        paidThere = any(squeeze(any(utilityVariables.utilityAccessCodesMat(logical(agent.accessCodesPaid(:)), :, l) > 0, 1)));
        if paidThere || any(agent.effortAccrued(l, :) > 0)
            a(end+1) = l; %#ok<AGROW>
        end
    end
    anchors = a(:);
end
end
