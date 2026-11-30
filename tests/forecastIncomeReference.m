function portfolioData = forecastIncomeReference(agent, utilityVariables, location, currentT, modelParameters)
%forecastIncomeReference  (TEST REFERENCE: forecastIncome as of commit 299417f, before
%   the memory-window rewrite; used only to check the rewrite is exact.)
%   The agent's forecast of each layer's income at LOCATION
%   over its evaluation period (numLayers x numPeriodsEvaluate), built from
%   the past incomes it has seen there within its memory window. Period 1
%   is quarter currentT, period k is quarter currentT + k - 1 (D8). Whole
%   past cycles that start in the same season are copied first; gaps are
%   then filled from same-season quarters, and failing that from any
%   quarter seen; a layer the agent knows nothing about is forecast as 0.
%   (Step 2: moved here from choosePortfolio, with the seasons aligned, F2.
%   Before, gap-filling labelled period k as season k, right only when
%   currentT was a multiple of the cycle length, and whole cycles were
%   aligned to the next quarter.)

%season labels for the history and for the evaluation period
periodInCycleData = mod(1:currentT, modelParameters.cycleLength);
periodInCycleEvaluation = mod(currentT - 1 + (1:agent.numPeriodsEvaluate), modelParameters.cycleLength);

%also identify how many complete cycles and partial cycles we are
%needing to fill
completeCycles = floor(agent.numPeriodsEvaluate / modelParameters.cycleLength);
extraPeriods = mod(agent.numPeriodsEvaluate, modelParameters.cycleLength);

%mark out what information our agent has - use the global stored array
%of income  history to access all data for the layers in use, and blank out elements not known to our agent as
%NaN
fullHistory = utilityVariables.utilityHistory(location,:,1:currentT);
availableHistory = agent.incomeLayersHistory(location,:,1:currentT);
fullHistory(~availableHistory) = NaN;
%(F2/D8) this quarter's income isn't paid yet, so it isn't known; the
%memory window is the numPeriodsMemory quarters before this one
fullHistory(:,:,currentT) = NaN;
fullHistory(:,:,1:max(0, (currentT - agent.numPeriodsMemory - 1))) = NaN;

%make a blank array to hold the estimated time paths for each layer,
%and reshape our fullHistory array to be the same 2D shape
numUniqueLayers = size(utilityVariables.utilityHistory,2);
portfolioData = NaN * ones(numUniqueLayers,agent.numPeriodsEvaluate); %Need to adjust to portfolios of different lengths?
fullHistory = reshape(fullHistory,numUniqueLayers,currentT);

%(F2/D8) evaluation period 1 is this quarter (the plan chosen now earns
%this quarter), so a first pass copies whole past cycles that start in the
%same season as this quarter and end before it
startingPoints = currentT - modelParameters.cycleLength:-modelParameters.cycleLength:1;
%first pass at filling in evaluation period, drawing cycles randomly
if(~isempty(startingPoints))
    startSamples = startingPoints(ceil(rand(completeCycles,1) * length(startingPoints)));
    for indexI = 1:length(startSamples)
        
        portfolioData(:,(indexI-1)*modelParameters.cycleLength+1:indexI*modelParameters.cycleLength) = fullHistory(:, startSamples(indexI):startSamples(indexI)+modelParameters.cycleLength-1);
        
    end

    if(extraPeriods > 0)
        endSample = startingPoints(ceil(rand() * length(startingPoints)));
        portfolioData(:,(end-extraPeriods+1):end) = fullHistory(:, endSample:endSample+extraPeriods-1); %(F2: was endSample+1, a season late)
    end

end
%now go through and fill in the blanks, trying to preserve sequence if
%possible; and capturing as many layers per sample as possible.  we do
%this by choosing a layer at random to look for blanks, filling in as
%much in other layers as possible as we move through this layer, and
%then continuing on to the next layer
priorityList = randperm(numUniqueLayers);
for indexB = 1:length(priorityList)
    
    %pick the layer randomly and identify blank spots
    currentLayer = priorityList(indexB);
    blankElements = find(isnan(portfolioData(currentLayer,:)));
    %while that layer isn't completely filled in, walk through the
    %blank spots and fill in
    while(~isempty(blankElements))
        
        %if the current spot is still blank (might have been filled by
        %a previous action
        if(isnan(portfolioData(currentLayer,blankElements(1))))
            
            %see if there are complete cycles that can be accessed to
            %fill this spot (and others in sequence after, as well as
            %for other layers)
            availableSamples = find(periodInCycleData == periodInCycleEvaluation(blankElements(1)));
            availableSamples(isnan(fullHistory(currentLayer,availableSamples))) = [];
            if(~isempty(availableSamples))
                %pick one of the full cycles randomly, and use only the
                %necessary/available amount of it
                sampleIndex = availableSamples(randperm(length(availableSamples),1));
                sampleSize = min([modelParameters.cycleLength, currentT - sampleIndex, agent.numPeriodsEvaluate - blankElements(1)]);
                
                %identify the overlap of i) available data in sample
                %and ii) missing data in the evaluation period
                currentSample = fullHistory(priorityList(indexB:end),sampleIndex:sampleIndex+sampleSize);
                currentPeriod = portfolioData(priorityList(indexB:end),blankElements(1):blankElements(1)+sampleSize);
                filledHoles = logical(isnan(currentPeriod) .* ~isnan(currentSample));
                
                %fill the holes and then replace the current block in
                %the evaluation period with this more complete set
                currentPeriod(filledHoles) = currentSample(filledHoles);
                portfolioData(priorityList(indexB:end),blankElements(1):blankElements(1)+sampleSize) = currentPeriod;
            else
                %we don't have full cycles so just work with individual
                %periods.  pick from available data at random
                sampleIndex = find(~isnan(fullHistory(currentLayer,:)));
                
                sampleIndex = sampleIndex(randperm(length(sampleIndex)));
                currentNumPeriods = min(length(blankElements),length(sampleIndex));
                
                if(~isempty(sampleIndex))
                    %identify any additional layers that can be filled in
                    %with this sample
                    currentSample = fullHistory(priorityList(indexB:end),sampleIndex(1:currentNumPeriods));
                    currentPeriod = portfolioData(priorityList(indexB:end),blankElements(1:currentNumPeriods));
                    %fill only the holes: values already forecast stay, and
                    %an unknown value in the sample doesn't blank one out
                    %(it overwrote both before)
                    filledHoles = isnan(currentPeriod) & ~isnan(currentSample);
                    currentPeriod(filledHoles) = currentSample(filledHoles);
                    portfolioData(priorityList(indexB:end),blankElements(1:currentNumPeriods)) = currentPeriod;
                    %those blanks of this layer are now filled; skip past them
                    blankElements(1:currentNumPeriods-1) = [];

                else
                    %we don't know ANYTHING about this layer.  it's only here because it's a prerequisite to a layer we knew something about.
                    %in the absence of any better information, set
                    %values to 0 and move on
                    portfolioData(currentLayer, blankElements) = 0;
                    blankElements = [];
                    continue;
                end
            end
        end
        %remove the element we just addressed from the list
        blankElements(1) = [];
    end
end
end
