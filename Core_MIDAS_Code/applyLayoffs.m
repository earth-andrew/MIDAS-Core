function [layoffs, laidOff] = applyLayoffs(agents, utilityVariables, numLayers, rule)
%applyLayoffs  When a capped livelihood's capacity at a place has fallen
%   below the number holding it, the excess holders lose it. rule
%   'random' (default): chosen at random among the holders; 'seniority':
%   the holders with the least experience in that livelihood go first
%   (ties at random). A laid-off agent keeps the rest of its plan, its
%   access codes, experience and certifications, and stays where it is.
%   layoffs: places x livelihoods, how many lost each; laidOff: [agent id,
%   livelihood] per layoff. (30 Nov 2026)
nLoc = size(utilityVariables.nExpected, 1);
layoffs = zeros(nLoc, numLayers);
laidOff = zeros(0, 2);
capped = find(any(utilityVariables.hardSlotCountYN, 1));
if isempty(agents) || isempty(capped), return, end
loc = [agents.matrixLocation]';
for l = capped
    holds = arrayfun(@(a) logical(a.currentPortfolio(l)), agents(:));
    for i = unique(loc(holds))'
        if ~utilityVariables.hardSlotCountYN(i, l), continue, end
        idx = find(holds & loc == i);
        excess = numel(idx) - utilityVariables.nExpected(i, l);
        if excess <= 0, continue, end
        switch rule
            case 'seniority'
                exper = arrayfun(@(a) a.experience(l), agents(idx));
                [~, order] = sortrows([exper(:), rand(numel(idx), 1)], [-1 -2]);
                out = idx(order(end - excess + 1:end));
            otherwise
                out = idx(randperm(numel(idx), excess));
        end
        for k = out(:)'
            a = agents(k);
            a.currentPortfolio(l) = false;
            if ~isempty(a.currentPlan), a.currentPlan(1).layers(l) = false; end
            laidOff(end + 1, :) = [a.id, l]; %#ok<AGROW>
        end
        layoffs(i, l) = excess;
    end
end
end
