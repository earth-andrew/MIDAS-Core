function uv = seasonalSetup(uv, modelParameters)
%seasonalSetup  (Step 6b, D11) Which quarters of the cycle each livelihood
%   pays out in, and the effort a payout needs.
%   Quarters here are model quarters, q = mod(t-1, L) + 1.
%   payoffPattern (layers x L, logical): an application may supply it as
%   modelParameters.payoffPattern; otherwise a livelihood pays in a quarter
%   of the cycle if its base income is ever positive in that quarter.
%   A livelihood paying in every quarter (or never) is not seasonal: holding
%   it in a quarter earns that quarter, as before. For a seasonal one, a
%   payout in quarter q needs the effort (time profile, utilityTimeConstraints)
%   of every quarter since the previous payout quarter, up to and including q.
L = modelParameters.cycleLength;
nL = size(uv.utilityHistory, 2);
timeQs = uv.utilityTimeConstraints(:, 2:end);
%The model labels quarter q = mod(t-1, L) + 1. The application's time
%profiles are written in its own quarters, and its base incomes start its
%quarter 1 at t = seasonOffset + 1 (the benchmark and toy createUtilityLayers
%prepend spinupTime quarters), so rotate the profiles onto model quarters
if isfield(modelParameters, 'seasonOffset')
    offset = modelParameters.seasonOffset;
else
    offset = modelParameters.spinupTime;
end
appQ = mod((1:L) - offset - 1, L) + 1;
timeQs = timeQs(:, appQ);
if isfield(modelParameters, 'payoffPattern') && ~isempty(modelParameters.payoffPattern)
    pattern = logical(modelParameters.payoffPattern(:, appQ));   % given in the application's quarters
else
    pattern = false(nL, L);
    T = size(uv.utilityBaseLayers, 3);
    for q = 1:L
        pattern(:, q) = squeeze(any(any(uv.utilityBaseLayers(:, :, q:L:T) > 0, 1), 3))';
    end
end
seasonal = any(pattern, 2) & ~all(pattern, 2);
required = NaN(nL, L);
for l = find(seasonal)'
    for q = find(pattern(l, :))
        % walk back from q to the quarter after the previous payout
        need = timeQs(l, q);
        p = q;
        for k = 1:L - 1
            p = mod(p - 2, L) + 1;
            if pattern(l, p), break; end
            need = need + timeQs(l, p);
        end
        required(l, q) = need;
    end
end
uv.payoffPattern = pattern;
uv.seasonalLayer = seasonal(:)';
uv.effortRequired = required;
uv.timeQs = timeQs;
end
