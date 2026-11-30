function heldByPeriod = seasonalHolding(plan, seasonalLayer, sz, numPeriodsEvaluate)
%seasonalHolding  (Step 6b, D11) What a plan's firm stages hold in each
%   forecast period, for seasonMultiplier: a logical array of size SZ
%   (layers x periods) with row l true in the periods a firm stage holding
%   livelihood l covers (stages laid end to end from period 1, up to
%   numPeriodsEvaluate, stopping at the aspiration stage). Returns [] when
%   no firm stage holds a seasonal livelihood, so the caller can skip the
%   season multiplier.
%   Vectorised; the loops it replaces, which give the same result, are kept
%   as tests/seasonalHoldingReference.m.
firm = ~[plan.isAspiration];
layers = vertcat(plan.layers);                               % stages x layers
if ~any(any(layers(firm, seasonalLayer)))
    heldByPeriod = [];
    return
end
k = find(~firm, 1) - 1;                                      % firm stages before the aspiration
if isempty(k), k = numel(plan); end
stageOfPeriod = repelem(1:k, [plan(1:k).duration]);
stageOfPeriod = stageOfPeriod(1:min(end, numPeriodsEvaluate));
heldByPeriod = false(sz);
heldByPeriod(:, 1:numel(stageOfPeriod)) = logical(layers(stageOfPeriod, :))';
end
