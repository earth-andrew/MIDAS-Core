function heldByPeriod = seasonalHoldingReference(focalPlan, seasonalLayer, sz, numPeriodsEvaluate)
%seasonalHoldingReference  The D11 holding loops as they were written inside
%   choosePortfolio until 21 Nov 2026, kept to check that the vectorised
%   seasonalHolding gives the same result ([] when nothing seasonal is held).
holdsSeasonal = false;
for indexK = 1:numel(focalPlan)
    if ~focalPlan(indexK).isAspiration && any(focalPlan(indexK).layers & seasonalLayer)
        holdsSeasonal = true;
        break
    end
end
heldByPeriod = [];
if holdsSeasonal
    heldByPeriod = false(sz);
    stageFrom = 1;
    for indexK = 1:numel(focalPlan)
        if focalPlan(indexK).isAspiration, break; end
        stageTo = min(stageFrom + focalPlan(indexK).duration - 1, numPeriodsEvaluate);
        heldByPeriod(logical(focalPlan(indexK).layers), stageFrom:stageTo) = true;
        stageFrom = stageTo + 1;
    end
end
end
