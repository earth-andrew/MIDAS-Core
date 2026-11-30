function [g, d] = attachmentRates(modelParameters)
%attachmentRates  (Step 10) Quarterly growth and decay rates of place
%   attachment from half-lives in years (see updateAttachment):
%       g = 1 - 0.5^(1 / (attachHalfLifeYears * cycleLength))
%       d = 1 - 0.5^(1 / (forgetHalfLifeYears * cycleLength))
%   A forget half-life of Inf gives d = 0 (no forgetting).
L = modelParameters.cycleLength;
g = 1 - 0.5^(1 / (modelParameters.attachHalfLifeYears * L));
d = 1 - 0.5^(1 / (modelParameters.forgetHalfLifeYears * L));
end
