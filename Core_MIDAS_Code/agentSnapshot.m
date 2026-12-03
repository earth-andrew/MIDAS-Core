function snap = agentSnapshot(agents, indexT)
%agentSnapshot  (measurement only; modelParameters.snapshotSteps) The state
%   of each living agent at step indexT: id, place, age, wealth, the
%   livelihoods it holds, its attachment to the place where it lives and
%   its home value (NaN when place attachment is off). Changes nothing.
n = numel(agents);
snap.t = indexT;
snap.id = [agents.id];
snap.location = [agents.matrixLocation];
snap.age = [agents.age];
snap.wealth = [agents.wealth];
snap.portfolio = zeros(n, numel(agents(1).currentPortfolio));
snap.attachHere = NaN(1, n);
snap.homeValue = NaN(1, n);
for k = 1:n
    a = agents(k);
    snap.portfolio(k, :) = a.currentPortfolio(:)';
    if ~isempty(a.currentPlaceAttachment) && numel(a.currentPlaceAttachment) >= a.matrixLocation
        snap.attachHere(k) = a.currentPlaceAttachment(a.matrixLocation);
    end
    if ~isempty(a.homeValue), snap.homeValue(k) = a.homeValue; end
end
end
