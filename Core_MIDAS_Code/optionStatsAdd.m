function stats = optionStatsAdd(stats, plans, values, blocked, isHome)
%optionStatsAdd  (Step 12, measurement only; modelParameters.logAgentPaths)
%   Adds one evaluated place to a decision's record of the options the agent
%   faced. plans (cell) and values are the candidate plans at this place and
%   their values; blocked marks those the credit rule rules out. A plan is
%   feasible when it is not blocked and has a finite value. Records: plans
%   considered and feasible, places with at least one feasible plan, the
%   livelihoods held in the first stage of any feasible plan, the
%   livelihoods aspired to by any feasible plan, and (at home) the value of
%   the current plan, which is the first candidate there (F5, D4).
%   Never draws random numbers or changes the agent.
if isempty(stats)
    stats = struct('nConsidered', 0, 'nFeasible', 0, 'nPlaces', 0, ...
        'layers', [], 'aspirations', [], 'currentValue', NaN);
end
n = numel(values);
if n == 0, return; end
feasible = ~blocked(:)' & isfinite(values(:)');
stats.nConsidered = stats.nConsidered + n;
stats.nFeasible = stats.nFeasible + sum(feasible);
if isempty(stats.layers)
    stats.layers = false(size(plans{1}(1).layers));
    stats.aspirations = stats.layers;
end
if any(feasible)
    stats.nPlaces = stats.nPlaces + 1;
    for k = find(feasible)
        stats.layers = stats.layers | logical(plans{k}(1).layers);
        if plans{k}(end).isAspiration
            stats.aspirations = stats.aspirations | logical(plans{k}(end).layers);
        end
    end
end
if isHome
    stats.currentValue = values(1);
end
end
