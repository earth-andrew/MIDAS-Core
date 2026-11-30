function selectable = selectableFlag(prereqs, accesscodes, utilityCosts, agentTraining, agentExperience, agentPortfolio, agentWealth, maxDuration)
%selectableFlag  Which layers the agent may take now (column of logicals).
%   A layer is selectable unless (i) the agent has already spent its maximum
%   duration in it (e.g. school), or (ii) it has a COMPLETE prerequisite
%   (link type 2, see prereqLinks) the agent isn't certified in yet. STACK
%   prerequisites (type 1) don't limit this; they are added to the portfolio
%   alongside the layer instead (addStackedPrereqs, enforcePrereqs).
%   accesscodes, utilityCosts, agentPortfolio and agentWealth are unused,
%   kept so existing calls don't change.
%   (Before Step 1c every link was treated as 'complete', and one certified
%   prerequisite out of several was enough; now all are needed.)

[~, complete] = prereqLinks(prereqs);
numLayers = size(prereqs, 1);
selectable = true(numLayers, 1);
for indexI = 1:numLayers
    if agentExperience(indexI) >= maxDuration(indexI)
        selectable(indexI) = false;
    elseif any(complete(indexI, :)) && ~all(agentTraining(complete(indexI, :)))
        selectable(indexI) = false;
    end
end
end
