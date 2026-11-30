function plan = makePlan(layers, durations, isAspiration, location)
%makePlan  Builds a plan (D9): a 1 x S struct array, one element per stage,
%   with fields
%     layers        1 x numLayers logical, the livelihoods held in that stage
%     duration      quarters the stage lasts (the stages sum to the agent's
%                   numPeriodsEvaluate; an aspiration runs to the end)
%     isAspiration  true for an aspiration (valued as a goal, not a forecast)
%     location      the location the stage is planned in (the current one
%                   for now; reserved for cross-location plans, D12)
%   makePlan(layers, durations, isAspiration, location): LAYERS is S x
%   numLayers, DURATIONS and ISASPIRATION have S elements, LOCATION is a
%   scalar (or S elements).

S = size(layers, 1);
if isempty(location), location = NaN; end   % e.g. a preallocated agent not yet placed
if isscalar(location), location = repmat(location, S, 1); end
plan = struct('layers', cell(1, S), 'duration', cell(1, S), ...
    'isAspiration', cell(1, S), 'location', cell(1, S));
for k = 1:S
    plan(k).layers = logical(layers(k, :));
    plan(k).duration = durations(k);
    plan(k).isAspiration = logical(isAspiration(k));
    plan(k).location = location(k);
end
end
