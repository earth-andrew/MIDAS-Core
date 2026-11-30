function portfolioData = forecastIncome(agent, utilityVariables, location, currentT, modelParameters)
%forecastIncome  The agent's forecast of each livelihood's income at LOCATION
%   over its evaluation horizon: numLayers x N, N = agent.numPeriodsEvaluate.
%   Forecast period k is quarter currentT + k - 1 (D8: period 1 is the
%   quarter being decided, whose income has not been paid yet).
%
%   WHAT THE AGENT MAY USE
%   Only incomes it has seen (agent.incomeLayersHistory) at LOCATION, in its
%   memory window: the numPeriodsMemory quarters before this one,
%       window = max(1, currentT - numPeriodsMemory) : currentT - 1.
%   Everything else is unknown (NaN) and is never copied into the forecast.
%
%   HOW THE FUTURE IS BUILT (piecewise from remembered pieces of the past,
%   so that the sequence of quarters within a year, and between years, is
%   carried into the forecast; this is what lets a preference for smooth
%   income respond to lumpy or cyclical incomes)
%
%   1. Whole years. The horizon is cut into whole years (cycles of L
%      quarters) plus a part-year at the end. Each is filled with a randomly
%      drawn remembered year that starts in the same season as quarter
%      currentT, copied as a block, all livelihoods together. Remembered
%      years are those lying entirely inside the window: start points
%      currentT - k*L >= window start, k = 1, 2, ...
%      (forecastWholeYearsInMemory = 1, the default.) With 0, start points
%      range over the whole history as before; years outside memory are all
%      unknown, so those draws come back empty and step 2 fills them a
%      quarter at a time, losing the year's structure.
%
%   2. Gaps, same season. Livelihoods are visited in random order. For each
%      quarter still unknown, a remembered quarter of the same season in
%      which this livelihood is known is drawn at random, and a block of up
%      to L+1 consecutive quarters starting there is copied into the
%      forecast, filling only holes (here and in livelihoods not yet
%      visited), never overwriting a value already in place.
%
%   3. Gaps, any season (fallback). If no remembered quarter of that season
%      is known for the livelihood, remembered quarters of any season are
%      drawn at random to fill its remaining holes, again only filling holes.
%
%   4. Nothing known. A livelihood with no known quarter in memory is
%      forecast as 0 (it is in a plan only as a prerequisite or an
%      aspiration; its value is then 0 here).
%
%   Steps 2-4 search only the window (precomputed per season), which gives
%   exactly the same result as searching the whole history, since nothing
%   outside the window is known; tests/testForecastIncome.m checks that
%   this file reproduces the earlier version (tests/forecastIncomeReference.m)
%   draw for draw when forecastWholeYearsInMemory = 0.
%
%   History: Step 2/5 (F2, D8) aligned seasons and the memory window;
%   19 Nov the fallback was made to fill holes only; 20 Nov whole years
%   were restricted to memory and the search to the window.

L = modelParameters.cycleLength;
N = agent.numPeriodsEvaluate;
nLayers = size(utilityVariables.utilityHistory, 2);
wholeYearsInMemory = ~isfield(modelParameters, 'forecastWholeYearsInMemory') || modelParameters.forecastWholeYearsInMemory > 0;

%season label of every past quarter and of every forecast period (0..L-1;
%the same labels on both, so period k matches past quarters of its season)
seasonOfPast = mod(1:currentT, L);
seasonOfPeriod = mod(currentT - 1 + (1:N), L);

%what the agent knows: incomes it has seen at this place, in its window
knownHistory = reshape(utilityVariables.utilityHistory(location, :, 1:currentT), nLayers, currentT);
seen = reshape(agent.incomeLayersHistory(location, :, 1:currentT), nLayers, currentT);
knownHistory(~seen) = NaN;
windowStart = max(1, currentT - agent.numPeriodsMemory);
windowEnd = currentT - 1;
knownHistory(:, [1:windowStart - 1, currentT]) = NaN;   % outside memory, and this quarter (not yet paid)
window = windowStart:windowEnd;

portfolioData = NaN(nLayers, N);

%---- step 1: whole years, drawn from remembered years -------------------
completeYears = floor(N / L);
partYear = mod(N, L);
if wholeYearsInMemory
    yearStarts = currentT - L:-L:windowStart;            % years lying wholly inside memory
else
    yearStarts = currentT - L:-L:1;                      % earlier behaviour: any past year
end
if ~isempty(yearStarts)
    drawn = yearStarts(ceil(rand(completeYears, 1) * length(yearStarts)));
    for indexY = 1:length(drawn)
        portfolioData(:, (indexY - 1) * L + 1:indexY * L) = knownHistory(:, drawn(indexY):drawn(indexY) + L - 1);
    end
    if partYear > 0
        lastStart = yearStarts(ceil(rand() * length(yearStarts)));
        portfolioData(:, end - partYear + 1:end) = knownHistory(:, lastStart:lastStart + partYear - 1);
    end
end

%---- steps 2-4: fill the remaining gaps ---------------------------------
%remembered quarters of each season (in time order), searched instead of
%the whole history
rememberedBySeason = cell(1, L);
for s = 0:L - 1
    rememberedBySeason{s + 1} = window(seasonOfPast(window) == s);
end

visitOrder = randperm(nLayers);
for indexV = 1:nLayers
    layer = visitOrder(indexV);
    stillToVisit = visitOrder(indexV:end);               % this livelihood and those not yet visited
    holes = find(isnan(portfolioData(layer, :)));
    while ~isempty(holes)
        if isnan(portfolioData(layer, holes(1)))         % it may have been filled by an earlier block
            candidates = rememberedBySeason{seasonOfPeriod(holes(1)) + 1};
            candidates(isnan(knownHistory(layer, candidates))) = [];
            if ~isempty(candidates)
                %step 2: a block starting at a remembered quarter of the same season
                start = candidates(randperm(length(candidates), 1));
                blockLength = min([L, currentT - start, N - holes(1)]);   % (block covers blockLength + 1 quarters)
                pastBlock = knownHistory(stillToVisit, start:start + blockLength);
                futureBlock = portfolioData(stillToVisit, holes(1):holes(1) + blockLength);
                fill = isnan(futureBlock) & ~isnan(pastBlock);
                futureBlock(fill) = pastBlock(fill);
                portfolioData(stillToVisit, holes(1):holes(1) + blockLength) = futureBlock;
            else
                known = window(~isnan(knownHistory(layer, window)));
                if ~isempty(known)
                    %step 3: remembered quarters of any season, in random order
                    known = known(randperm(length(known)));
                    nFill = min(length(holes), length(known));
                    pastValues = knownHistory(stillToVisit, known(1:nFill));
                    futureValues = portfolioData(stillToVisit, holes(1:nFill));
                    fill = isnan(futureValues) & ~isnan(pastValues);
                    futureValues(fill) = pastValues(fill);
                    portfolioData(stillToVisit, holes(1:nFill)) = futureValues;
                    holes(1:nFill - 1) = [];             % those holes of this livelihood are now filled
                else
                    %step 4: nothing known about this livelihood here
                    portfolioData(layer, holes) = 0;
                    holes = [];
                    continue;
                end
            end
        end
        holes(1) = [];
    end
end
end
