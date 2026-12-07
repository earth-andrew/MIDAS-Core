function [ownCost, parentPay] = schoolCostSplit(agent, codes, utilityVariables, modelParameters)
%schoolCostSplit  (7 Dec 2026; modelParameters.parentSchoolSupport) Who pays
%   the access costs a plan needs (codes: logical, one entry per access
%   code): the agent, or its parents for the codes that open a training
%   livelihood (school, any livelihood with a finite maximum duration).
%   Parents pay for a child younger than parentSupportAge whose family
%   supports schooling (agent.parentsWilling, drawn when its parents were
%   assigned; assignParents). The father pays agent.fatherCostShare of the
%   school costs and the mother the rest, each only if the credit rule lets
%   them (exceedsCredit, on their own wealth and the access costs they have
%   paid). If one parent cannot pay or is not alive, the other pays all of
%   it if they can. If neither can, the child pays, as without this option.
%   Parents pay all or nothing of the school costs; other costs (a farm,
%   moving) are always the agent's own.
%   ownCost: what the agent pays; parentPay: [mother father].
costs = utilityVariables.utilityAccessCosts(:, 2);
codes = logical(codes(:));
if isempty(codes), codes = false(size(costs)); end
ownCost = sum(costs(codes));
parentPay = [0 0];
if ~(isfield(modelParameters, 'parentSchoolSupport') && modelParameters.parentSchoolSupport > 0) || ownCost == 0
    return
end
if isempty(agent.parentsWilling) || ~agent.parentsWilling || agent.age >= modelParameters.parentSupportAge
    return
end
training = isfinite(utilityVariables.utilityDuration(:, 2));
schoolCodes = any(any(utilityVariables.utilityAccessCodesMat(:, training, :) > 0, 3), 2);
schoolCost = sum(costs(codes & schoolCodes));
if schoolCost == 0
    return
end
parents = {agent.mother, agent.father};
alive = cellfun(@(p) ~isempty(p) && p.TOD < 0, parents);
if ~any(alive)
    return
end
share = [1 - agent.fatherCostShare, agent.fatherCostShare] .* alive;
share = share / sum(share);
canPay = @(k, amount) alive(k) && ~exceedsCredit(parents{k}.wealth, 0, amount, ...
    sum(costs(parents{k}.accessCodesPaid)), modelParameters.creditMultiplier);
if canPay(1, share(1) * schoolCost) && canPay(2, share(2) * schoolCost)
    parentPay = share * schoolCost;
else
    % one parent pays it all: the wealthier of those who can
    able = [canPay(1, schoolCost), canPay(2, schoolCost)];
    if ~any(able), return, end
    w = [-Inf -Inf];
    for k = find(able), w(k) = parents{k}.wealth; end
    [~, k] = max(w);
    parentPay(k) = schoolCost;
end
ownCost = ownCost - schoolCost;
end
