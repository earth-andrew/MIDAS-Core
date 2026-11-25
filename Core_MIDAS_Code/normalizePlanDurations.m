function plan = normalizePlanDurations(plan, numPeriodsEvaluate)
%normalizePlanDurations  Keeps a plan's stages inside the horizon: each
%   stage gets a whole number of quarters, at least 0 and no more than the
%   time left, and the last stage takes whatever remains, so the durations
%   sum to numPeriodsEvaluate (I6). Leaves a plan that already fits as it is.
used = 0;
for k = 1:numel(plan)
    if k < numel(plan)
        plan(k).duration = max(0, min(round(plan(k).duration), numPeriodsEvaluate - used));
    else
        plan(k).duration = numPeriodsEvaluate - used;
    end
    used = used + plan(k).duration;
end
end
