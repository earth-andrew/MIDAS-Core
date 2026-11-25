function forecast = aspirationForecast(agent, utilityVariables, currentT, modelParameters)
%aspirationForecast  A low-fidelity forecast for valuing aspirations, at
%   every place at once: numLocations x numLayers x N (N = the agent's
%   horizon; period k is quarter currentT + k - 1, as in forecastIncome).
%   Used when modelParameters.aspirationForecastMethod is 'seasonalMean'
%   (the default from 20 Nov 2026); 'full' values aspirations with
%   forecastIncome, place by place, as before.
%
%   WHY A DIFFERENT FORECAST FOR ASPIRATIONS
%   An aspiration is a far-off goal, valued at every place where the agent
%   knows its livelihoods and then blended between the best place and the
%   average (aspirationOptimism). Year-to-year structure, drawn from memory,
%   adds little but noise to such a goal and is the costliest part of
%   forecastIncome. The pattern within the year is kept, though: an aspired
%   farm must look as lumpy as the same farm will once it is reachable, or
%   the plan's value would drop when the aspiration became real.
%
%   WHAT IT IS
%   For each place, livelihood and season (quarter of the cycle), the mean
%   of the incomes the agent has seen there in that season within its memory
%   window (max(1, currentT - numPeriodsMemory) .. currentT - 1), the same
%   knowledge forecastIncome may use. Each forecast period takes the mean of
%   its season. Where nothing is known for a season, the mean over the
%   seasons that are known for that place and livelihood is used (as
%   forecastIncome falls back to any season); where nothing is known at
%   all, 0. One masked mean over the window, for all places together.

L = modelParameters.cycleLength;
N = agent.numPeriodsEvaluate;
[nLocations, nLayers, ~] = size(utilityVariables.utilityHistory);

windowStart = max(1, currentT - agent.numPeriodsMemory);
window = windowStart:currentT - 1;
if isempty(window)
    forecast = zeros(nLocations, nLayers, N);
    return
end
incomes = utilityVariables.utilityHistory(:, :, window);          % places x layers x window
seen = agent.incomeLayersHistory(:, :, window);                    % what the agent has seen
incomes(~seen) = 0;
seasonOfPast = mod(window, L);                                     % same labels as forecastIncome
seasonOfPeriod = mod(currentT - 1 + (1:N), L);

%mean per place, livelihood and season, and over all known seasons
seasonalMean = zeros(nLocations, nLayers, L);
seasonKnown = false(nLocations, nLayers, L);
for s = 0:L - 1
    inSeason = seasonOfPast == s;
    total = sum(incomes(:, :, inSeason), 3);
    count = sum(seen(:, :, inSeason), 3);
    seasonKnown(:, :, s + 1) = count > 0;
    seasonalMean(:, :, s + 1) = total ./ max(count, 1);
end
allTotal = sum(incomes, 3);
allCount = sum(seen, 3);
anySeasonMean = allTotal ./ max(allCount, 1);                      % 0 where nothing is known
fallback = repmat(anySeasonMean, [1 1 L]);
seasonalMean(~seasonKnown) = fallback(~seasonKnown);

forecast = seasonalMean(:, :, seasonOfPeriod + 1);
end
