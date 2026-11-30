function out = interpInTime(years, values, stepYears)
%interpInTime  Values given at time points, at every model step: linear
%   interpolation between points, held constant before the first and after
%   the last (the rule for every time-varying input; see ODD+D, III.iii).
%   years is 1 x k; values has the k time points along its last dimension;
%   out has numel(stepYears) there instead. With a single time point the
%   value is constant and out keeps one step (callers index min(t, end)).
k = numel(years);
sz = size(values);
if k <= 1
    out = values;
    return
end
[years, order] = sort(years(:)');
V = reshape(values, [], k);
V = V(:, order);
t = min(max(stepYears(:)', years(1)), years(end));
out = interp1(years', V', t')';
out = reshape(out, [sz(1:end-1) numel(stepYears)]);
end
