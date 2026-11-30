function agent = optionStatsFinish(agent, stats, chosenValue, bestBlockedValue, currentT)
%optionStatsFinish  (Step 12, measurement only) Closes a decision's record of
%   options (optionStatsAdd) and appends one row to agent.optionLog:
%     1 quarter
%     2 share of considered plans that were feasible
%     3 livelihoods held in some feasible plan (count)
%     4 places with a feasible plan (count)
%     5 livelihoods aspired to by some feasible plan (count)
%     6 places where a blocked plan beat the chosen one (count)
%     7 relative gain of the choice over keeping the current plan,
%       (chosen - current) / |current| (NaN if either is not finite)
%   Counts depend on how many plans and places the agent samples, so
%   compare agents with the same sampling settings, or use the share.
row = NaN(1, 7);
row(1) = currentT;
if ~isempty(stats) && stats.nConsidered > 0
    row(2) = stats.nFeasible / stats.nConsidered;
    row(3) = sum(stats.layers);
    row(4) = stats.nPlaces;
    row(5) = sum(stats.aspirations);
end
row(6) = sum(bestBlockedValue > chosenValue);
if ~isempty(stats) && isfinite(chosenValue) && isfinite(stats.currentValue)
    row(7) = (chosenValue - stats.currentValue) / max(abs(stats.currentValue), eps);
end
agent.lastOptions = row;
agent.optionLog = [agent.optionLog; row];
end
