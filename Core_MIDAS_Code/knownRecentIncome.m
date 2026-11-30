function recent = knownRecentIncome(agent, utilityVariables, location, currentT, modelParameters)
%knownRecentIncome  What the agent believes a year of income looks like at
%   LOCATION, for the back-cast's affordability check in createPortfolio.
%   For each quarter of the last year (currentT-4 ... currentT-1 when the
%   cycle is 4), take the most recent same-quarter value the agent has seen
%   within its memory window. Livelihoods with no data count as 0, as in
%   the forecast. Returns 1 x numLayers x cycleLength, as createPortfolio expects.

L = modelParameters.cycleLength;
nL = size(utilityVariables.utilityHistory, 2);
recent = zeros(1, nL, L);
oldest = max(1, currentT - agent.numPeriodsMemory);   %same window as forecastIncome
for q = 1:L
    filled = false(1, nL);
    for t = (currentT - L - 1 + q):-L:oldest
        seen = reshape(agent.incomeLayersHistory(location, :, t), 1, nL) & ~filled;
        recent(1, seen, q) = utilityVariables.utilityHistory(location, seen, t);
        filled = filled | seen;
        if all(filled), break; end
    end
end
end
