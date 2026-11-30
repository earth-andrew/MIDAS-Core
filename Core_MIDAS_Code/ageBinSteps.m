function [points, values] = ageBinSteps(lowAges, highAges, rates)
%ageBinSteps  Age points and values that make interp1 return each age
%   bin's own rate across the whole bin (a step function), for tables
%   given by bin: bin k covers whole years lowAges(k) to highAges(k), that
%   is ages from lowAges(k) up to (not including) highAges(k) + 1.
%   rates is (anything) x nBins; values is (anything) x 2*nBins, matching
%   points (1 x 2*nBins). Ages outside every bin interpolate to NaN, which
%   the callers treat as no event (fertility) or death (survival beyond
%   the oldest bin), as before.
%   (Demography, 30 Nov 2026) Before, each rate was placed at its bin's
%   upper age and interp1 drew straight lines between them, so a bin's
%   rate leaked into its neighbours: the infant rate raised mortality at
%   ages 1-4 about fivefold, and fertility ramped up from zero across 15-19.
lowAges = lowAges(:)'; highAges = highAges(:)';
edgeOffset = 1e-6;
points = reshape([lowAges; highAges + 1 - edgeOffset], 1, []);
sz = size(rates);
values = reshape(repmat(reshape(rates, [], 1, sz(end)), 1, 2, 1), [], 2 * sz(end));
values = reshape(values, [sz(1:end-1) 2 * sz(end)]);
end
