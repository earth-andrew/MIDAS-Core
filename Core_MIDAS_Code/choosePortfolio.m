function [ agent, moved, utilityVariables ] = choosePortfolio( agent, utilityVariables, currentT, modelParameters, mapParameters, demographicVariables, mapVariables )
%To-DO: Figure out AspirationSet and also why if-else statement around line
%434 doesn't prevent empty portfolio Sets

%choosePortfolio.m is the main engine for agents to select an income
%portfolio (and possibly, to move)

%function takes an agent, as well as the current timestep and a number of
%model environment variables.  The only one of these that is written to
%(and thus copied) is the agent itself

%this is a goal-seeking algorithm, but is not an optimization algorithm.
%finding the *best* portfolio of income options in a particular place,
%subject to an overall time constraint and evaluated via a non-linear
%utility function, can be handled by a quadratic knapsack problem in
%polynomial time.  however, this is impractical for an engine that will be
%run millions of times within a single simulation.

%instead of this, the algorithm captures some aspects of goal-seeking
%behavior in a way that is computationally affordable.  

%agents hold on to m 'best portfolios' in each location that they evaluate,
%and use the highest of these as the marker for the potential income
%achievable in that location.  these markers are then used to identify
%which are the 'best locations'

%with these values held in memory, the algorithm is structured as follows:

%1) choose z different locations to compare, where z includes the current
%location, x 'best locations', and y random locations

%2) within each location, choose p different portfolios to compare, where p
%includes m 'best portfolios' and n random portfolios.  if this location is
%the current location, then one of the m best portfolios is the current
%portfolio

%3) for each portfolio, construct an estimated time path of income, based
%on known history for those income layers in that location.  where
%possible, use full cycles of data (i.e., a full year at a time), and when
%filling in gaps, use the same time period for as many layers as possible.
%This is to maximize impacts of patterns over time and correlations across
%layers in the decision (as would matter in seasonal migration, or income
%diversification, respectively).

%4) add in the expected costs to the agent of accessing this layer, as well
%as moving, and build in the expected sharing in of resources from across
%their network (based on most recent intended share in, and expected
%network distances)

%5) compare all portfolios using a net-present value (with discounting) of
%the expected utility (using agent-specific risk coefficient), and choose
%the best one

%6) adopt the best portfolio, moving to new location if appropriate

%algorithm begins below

%as of now, the agent has not decided to move
moved = [];

%Set backCasted and Total Portfolios Created to 0 for this agent
backCastCount = 0; %Number of portfolios that are evaluated via backCast mechanism (i.e. first identify an aspiration, then build towards it)
totalPortfoliosCreated = 0; %Number of sample portfolios created through createPortfolio for consideration

%choose a set of locations to evaluate - the current location, some other
%good locations from past searches, and a few random new ones.  note that
%matrixLocation is the identifier for the location's index in the location
%vector, so that it can be used directly to index selected locations
currentLocation = agent.matrixLocation;
earnedSeasonal = isfield(modelParameters, 'earnedSeasonalIncome') && modelParameters.earnedSeasonalIncome > 0;   %(Step 6b, D11)
logPaths = isfield(modelParameters, 'logAgentPaths') && modelParameters.logAgentPaths > 0;   %(Step 12, measurement only)
optStats = [];
logDecisions = isfield(modelParameters, 'logDecisions') && modelParameters.logDecisions > 0;   %(measurement only) classify each decision (logDecision)
logMoves = isfield(modelParameters, 'logMoves') && modelParameters.logMoves > 0;   %(measurement only) what each move was expected to pay (moveLog)
[sortedLocations,sortedIndex] = sortrows(agent.bestPortfolioValues,-1);
sortedIndex = sortedIndex(sortedLocations > 0);
bestLocations = sortedIndex(1:min(length(sortedIndex),agent.numBestLocation));
otherRandomLocations = find(any(agent.knowsIncomeLocation,2));
randomLocations = otherRandomLocations(randperm(length(otherRandomLocations),min(length(otherRandomLocations),agent.numRandomLocation)));
locationList = [currentLocation; bestLocations; randomLocations];
%(Step 6b, M11) anchor locations: keep in view the places the agent left
%most recently where it has paid access costs or put in effort this
%season, so it can come back for the work quarters (bestPortfolioValues
%only keeps places valued above zero, which home often isn't); see
%anchorLocations
locationList = [locationList; anchorLocations(agent, locationList, utilityVariables, modelParameters)];
%(Step 2) keep the place the agent's aspiration points to in view, so a
%reachable aspiration is tried there for real (trainingTracker offers it)
if agent.currentPlan(end).isAspiration && isfinite(agent.currentPlan(end).location)
    locationList = [locationList; agent.currentPlan(end).location];
end

%remove duplicates
[bSort,iSort] = sort(locationList);
locationList = locationList(iSort([true; diff(bSort)>0]),:);

%make note of the total number of portfolios we expect to evaluate in each
%location
totalNumPortfolios = agent.numBestPortfolio + agent.numRandomPortfolio;


%set up the discount and risk factors

%this next line builds in a scaling (in practice) of the discount rate
%based on age.  note that this doesn't modify the underlying discount rate,
%but instead scales it based on any input data.  possibly change
discountAgeScaling = interp1(demographicVariables.agePointsPref, demographicVariables.ageDiscountRateFactor, agent.age);

discountFactor = 1./((1+agent.discountRate * discountAgeScaling).^(0:agent.numPeriodsEvaluate-1)');

%initialize vectors to hold the best-case portfolios and values for each
%location
locationValue = NaN*ones(length(locationList),1);
locationPortfolio = cell(length(locationList),1);
locationAspiration = cell(length(locationList),1);
locationFidelity = cell(length(locationList),1);
locationAccessCodes = cell(length(locationList),1);
locationMovingCosts = zeros(length(locationList),1);
bestBlockedValue = -Inf(length(locationList),1);  %best unaffordable option in each location (F13)
%(confirmCappedEntry) apply before moving: keep every affordable plan at each
%place, best first, so the choice can fall back when a capped place is full
confirmEntry = isfield(modelParameters, 'confirmCappedEntry') && modelParameters.confirmCappedEntry > 0;
rankedValues = cell(length(locationList),1); rankedPlans = cell(length(locationList),1); rankedCodes = cell(length(locationList),1);
bestValueNoHome = -Inf(length(locationList),1);   %(measurement only; logDecisions) best affordable option at each place valued without the home value
consideredPortfolioSet = []; %List of portfolios considered by agent across all locations in this time step

%Update agent pre-requisites, with special function for education (to
%account for minimum number of years needed)
heldAtStart = logical(agent.currentPortfolio(1, 1:size(utilityVariables.utilityHistory,2)));   %(D7) what the agent held coming in
[agent, backCastCount] = trainingTracker(agent, utilityVariables, modelParameters, backCastCount, currentT);

%Check which layers are "selectable" based on agent prereqs
selectable = selectableFlag(utilityVariables.utilityPrereqs, utilityVariables.utilityAccessCodesMat, utilityVariables.utilityAccessCosts, agent.training, agent.experience, agent.currentPortfolio, agent.wealth, utilityVariables.utilityDuration(:,2));

%for each location, find a good income portfolio - the current portfolio
%(if this is home city), some other good portfolios from past searches, and
%a few random new ones
%the sharing in the agent expects from its network each quarter: what each
%partner last intended to send, less remittance costs from the partner's
%place to the agent's current place, counting only transfers whose cost
%share is below the partner's threshold. It depends only on the agent, so
%it is worked out once per decision (20 Nov: it was recomputed for every
%candidate plan at every place, the costliest lines in choosePortfolio
%after forecasting in large networks; same arithmetic, same result)
expectedShareIn = 0;
if ~isempty(agent.network)
    potentialAmounts = agent.lastIntendedShareIn;
    potentialAmounts(isnan(potentialAmounts)) = 0;
    partnerPlaces = [agent.network(:).matrixLocation];
    remittanceFee = mapVariables.remittanceFee(agent.matrixLocation, partnerPlaces);
    remittanceRate = mapVariables.remittanceRate(agent.matrixLocation, partnerPlaces);
    remittanceCost = remittanceFee + remittanceRate / 100 .* potentialAmounts;
    feasibleTransfers = remittanceCost ./ potentialAmounts < [agent.network(:).shareCostThreshold];
    expectedShareIn = sum((potentialAmounts - remittanceCost) .* feasibleTransfers);
end
forecastCache = cell(size(utilityVariables.utilityHistory,1), 1);   %(Step 2) one forecast per place per decision
%aspirations are valued with a low-fidelity seasonal mean over all places
%at once ('seasonalMean', the default; see aspirationForecast), built at
%most once per decision, or with forecastIncome at each place ('full')
seasonalMeanAspirations = isfield(modelParameters, 'aspirationForecastMethod') && strcmpi(modelParameters.aspirationForecastMethod, 'seasonalMean');
aspirationMeans = [];

%(Step 2, M15) as in the Bangladesh design, each livelihood's income counts
%weighted by the agent's utility weight for its form (bList) and by its
%belief that it would get in there (expectedProbOpening, updated each
%quarter in the main loop from what it has heard about openings). The
%dev-benchmarks code kept the comment saying so but had dropped the
%weighting. places x livelihoods
accessWeight = agent.bList(utilityVariables.utilityForms)' .* agent.expectedProbOpening;
for indexL = 1:length(locationList)
    
    %initialize a few things - a blank logical matrix to hold the layers
    %active in each portfolio, and the moving cost that will apply to every
    %portfolio in this location
    portfolioSet = cell(totalNumPortfolios,1);
    currentPortfolio = 1;
    currentMovingCost = mapVariables.movingCosts(currentLocation, locationList(indexL));
    locationMovingCosts(indexL) = currentMovingCost;
    
    %first portfolio is the current portfolio if this is the home city
    if(locationList(indexL) == agent.matrixLocation) %currentLocation
        
        portfolioSet{currentPortfolio} = agent.currentPlan;   %(D9)
        currentPortfolio = currentPortfolio + 1;
    end
    
    
    %next add any previous 'best' portfolios
    for indexP = 1:agent.numBestPortfolio %other best portfolios in this location  
        nextBest = agent.bestPortfolios{locationList(indexL), indexP};
        
        if(~isempty(nextBest))
            portfolioSet{currentPortfolio} = nextBest;   %(D9) plans, no size patches
            currentPortfolio = currentPortfolio + 1;
        end
        
    end
    

    %last, come up with a few random portfolios to finish. the back-cast
    %in createPortfolio checks affordability against what the agent has
    %seen of incomes at THIS location (Step 1c: was the true incomes at
    %the location numbered indexL)
    recentIncome = knownRecentIncome(agent, utilityVariables, locationList(indexL), currentT, modelParameters);
    entryCosts = layerEntryCosts(utilityVariables, locationList(indexL), agent.accessCodesPaid);
    entryCosts = ownEntryCosts(entryCosts, agent, utilityVariables, locationList(indexL), modelParameters);   %(7 Dec 2026) school paid by parents costs the agent nothing
    %(D5) only livelihoods that exist here can be taken here
    availableHere = utilityVariables.layerAvailable(locationList(indexL), :)';
    selectableHere = selectable & availableHere;
    for indexP = (currentPortfolio):totalNumPortfolios

        %(Step 2) draw from livelihoods known here, plus those not yet open
        %to the agent that it knows anywhere: those can only be aspirations
        drawPool = find((any(agent.knowsIncomeLocation(locationList(indexL),:),1) & availableHere') | (any(agent.knowsIncomeLocation,1) & ~selectable'));
        [nextRandom, backCastCount] = createPortfolio([], drawPool,utilityVariables.utilityTimeConstraints, utilityVariables.utilityPrereqs, agent.pAddFitElement, agent.training, agent.experience, utilityVariables.utilityAccessCosts, utilityVariables.utilityDuration, agent.numPeriodsEvaluate, selectableHere, recentIncome, agent.wealth, backCastCount, utilityVariables.utilityAccessCodesMat, modelParameters, entryCosts);
        totalPortfoliosCreated = totalPortfoliosCreated + 1;
        if(~isempty(nextRandom))
            [nextRandom.location] = deal(locationList(indexL));
            portfolioSet{indexP} = nextRandom;   
        end
    end

    %Identify near-term portfolios in each set and weed out those that are
    %non-selectable. Make sure to replace first layer in portfolioSet with
    %these
    
    nearTermPortfolios = false(totalNumPortfolios,size(utilityVariables.utilityHistory,2));
    rawFirstStages = nearTermPortfolios;   %(diagnostic) first stages as drawn, before prerequisites
    for indexP = 1:totalNumPortfolios
        rawFirstStages(indexP,:) = portfolioSet{indexP}(1).layers;
        nearTermPortfolios(indexP,:) = enforcePrereqs(portfolioSet{indexP}(1).layers, utilityVariables.utilityPrereqs, selectableHere); %(Step 1c: also drops a layer held without its stacked prerequisite; D5: and what doesn't exist here)
        portfolioSet{indexP}(1).layers = nearTermPortfolios(indexP,:);
        for indexK = 2:numel(portfolioSet{indexP})   %(D5) later firm stages too
            if ~portfolioSet{indexP}(indexK).isAspiration
                portfolioSet{indexP}(indexK).layers = enforcePrereqs(portfolioSet{indexP}(indexK).layers, utilityVariables.utilityPrereqs, availableHere);
            end
        end
    end


    %keep one of each distinct plan (Step 2, M3/D3: the whole plan, every
    %stage with its duration and fidelity; before, plans with the same first
    %stage counted as duplicates whatever came after). the first copy is
    %kept, so at home the current plan, portfolioSet{1}, always survives
    %and the agent can keep what it is doing (F5, D4)
    planKeys = cell(totalNumPortfolios,1);
    for indexP = 1:totalNumPortfolios
        planKeys{indexP} = planKey(portfolioSet{indexP});
    end
    [~, iKeptPortfolios] = unique(planKeys, 'stable');
    isHome = locationList(indexL) == agent.matrixLocation;
    nearTermPortfolioSet = nearTermPortfolios(iKeptPortfolios,:);

    %identify which layers are used across any of the portfolios being
    %evaluated (so we can ignore the rest)
    usedIncomeLayers = any(nearTermPortfolioSet,1);
    
    %forecast each layer's income over the evaluation period from what the
    %agent has seen here (Step 2: moved to forecastIncome, with the seasons
    %aligned so that period 1 is this quarter, F2/D8)
    if isempty(forecastCache{locationList(indexL)})
        forecastCache{locationList(indexL)} = forecastIncome(agent, utilityVariables, locationList(indexL), currentT, modelParameters);
    end
    portfolioData = forecastCache{locationList(indexL)};

    %now evaluate the different portfolios.  first initialize a few arrays
    %to store important things - the portfolio values as well as the lists
    %of access codes that would need to be paid (so we don't have to look
    %them up again)
    numPortfolios = size(nearTermPortfolioSet,1);
    portfolioValues = zeros(numPortfolios,1);
    portfolioValuesNoHome = zeros(numPortfolios,1);   %(measurement only; logDecisions)
    portfolioAccessCodes = cell(numPortfolios,1);
    
    %for efficient matrix calculation of npv we need an array that includes
    %only layers in use; portfolioSet is sized to include ALL layers, so we
    %make a subset, and then apply any weightings, including UTILITY
    %WEIGHTS and EXPECTATIONS OF GETTING ACCESS
    portfolioSubSet = portfolioSet(iKeptPortfolios);
  
    
    exceedsCreditLimit = false(size(portfolioSubSet,1),1);
    needHere = reshape(subsistenceNeed(agent, locationList(indexL), currentT + (0:agent.numPeriodsEvaluate - 1), modelParameters), [], 1);   %(Step 7b)
    homeHere = homeValue(agent, locationList(indexL), agent.numPeriodsEvaluate, modelParameters);   %(Step 10) value of being home, per quarter (0 unless the exposure model is on)
    
    
    for indexP = 1:size(portfolioSubSet,1)

        %dump all layers into a single time series with each element being
        %the sum of expected layer income in each period. 
        
        %Cycle through near-term, mid-term, and aspirational "chunks" in portfolio
        currentPortfolioValue = zeros(agent.numPeriodsEvaluate,1);%Get full portfolio set based on sorted portfolioSubSets that are retained
        focalPlan = portfolioSubSet{indexP};
        %(Step 6b, D11) the share of each seasonal payout this plan would
        %earn here: effort already put in at this place, plus the work
        %quarters its firm stages hold before each payout
        seasonShare = ones(size(portfolioData));
        if earnedSeasonal
            heldByPeriod = seasonalHolding(focalPlan, utilityVariables.seasonalLayer, size(portfolioData), agent.numPeriodsEvaluate);
            if ~isempty(heldByPeriod)
                seasonShare = seasonMultiplier(utilityVariables, heldByPeriod, currentT, agent.effortAccrued(locationList(indexL), :), modelParameters.cycleLength);
            end
        end
        startDuration = 1;
        stageStarts = zeros(1, numel(focalPlan));
        aspirationStage = 0;
        for indexK = 1:numel(focalPlan)
            stageStarts(indexK) = startDuration;
            %(D9) a firm stage is valued from the forecast here for its own
            %quarters. An aspiration runs to the end and is valued below,
            %at the places the agent knows (Step 2)
            if ~focalPlan(indexK).isAspiration
                endDuration = min((startDuration + focalPlan(indexK).duration - 1), agent.numPeriodsEvaluate);
                currentPortfolioValue(startDuration:endDuration) = (double(focalPlan(indexK).layers) .* accessWeight(locationList(indexL),:)) * (portfolioData(:,startDuration:endDuration) .* seasonShare(:,startDuration:endDuration));
                startDuration = endDuration + 1;
            elseif startDuration <= agent.numPeriodsEvaluate && any(focalPlan(indexK).layers)
                aspirationStage = indexK;
            end
        end

        %(Step 2, #4) later firm stages' access costs, paid in the quarter
        %each stage starts (so the discounting below applies to them), for
        %codes not already paid or paid by an earlier stage
        paidByThen = logical(agent.accessCodesPaid(:));
        for indexK = 1:numel(focalPlan)
            if focalPlan(indexK).isAspiration, continue; end
            [stageCodes, stageCost] = candidateAccessCodes(focalPlan(indexK).layers, locationList(indexL), utilityVariables, paidByThen);
            if indexK > 1 && stageCost > 0 && stageStarts(indexK) <= agent.numPeriodsEvaluate
                currentPortfolioValue(stageStarts(indexK)) = currentPortfolioValue(stageStarts(indexK)) - stageCost;
            end
            paidByThen = paidByThen | stageCodes;
        end

        %add the sharing in the agent expects from its network (worked out
        %once per decision, below: it depends on the agent, not the plan)
        currentPortfolioValue = currentPortfolioValue + expectedShareIn;
        
        %add access costs that would need to be paid in order to access the
        %layers in this portfolio.  first identify those necessary and then
        %cancel out those that are already paid. NOTE - Only focus on costs
        %for first near-term "chunk" of portfolio

        %(F3b: use this candidate, portfolioSubSet{indexP}, not portfolioSet{indexP})
        [accessCostCodes, newCosts] = candidateAccessCodes(portfolioSubSet{indexP}(1).layers, locationList(indexL), utilityVariables, agent.accessCodesPaid);
        newCosts = schoolCostSplit(agent, accessCostCodes, utilityVariables, modelParameters);   %(7 Dec 2026) the agent's own share: parents may pay for school
        

        %add these costs to the first element in the time series, and store
        %the list for later (in case we choose this portfolio and need to
        %actually pay them)
        %(Step 7b, D10) each quarter's subsistence need at this place, so a
        %place where income falls short of needs looks like a loss
        %(Step 10) and the value of being at home there (place attachment,
        %exposure model): a non-monetary amount per quarter, valued like income
        currentPortfolioValue = currentPortfolioValue - needHere + homeHere;
        currentPortfolioValue(1) = currentPortfolioValue(1) - newCosts;
        portfolioAccessCodes{indexP} = accessCostCodes;
        
        %add moving costs appropriate to this location
        currentPortfolioValue(1) = currentPortfolioValue(1) - currentMovingCost;
        
        %identify whether this portfolio is out of reach, due to credit
        %constraint.  Agent has access to credit proportional to its 'human
        %capital' - that is, the sum of access costs already paid as a
        %proxy for self-investment
        
        %this should not preclude keeping the current portfolio even if
        %agent is deeply in debt
        if exceedsCredit(agent.wealth, currentMovingCost, newCosts, sum(utilityVariables.utilityAccessCosts(agent.accessCodesPaid,2)), modelParameters.creditMultiplier)   %(Step 7, F4)
            exceedsCreditLimit(indexP) = true;
        end

        %the agent can always keep its current plan at home: it is never
        %blocked by the credit test (F5)
        if isHome && iKeptPortfolios(indexP) == 1
            exceedsCreditLimit(indexP) = false;
        end
        %value the plan: currentPortfolioValue is one net amount per quarter
        %(income - subsistence need - costs paid that quarter, + sharing in),
        %so every flow is discounted the same way; each quarter goes through
        %the agent's prospect-theory value function measured from "covering
        %needs", then the quarters are discounted and summed (planUtility,
        %prospectValue)
        if aspirationStage == 0
            portfolioValues(indexP) = planUtility(currentPortfolioValue, agent, discountFactor);
            if logDecisions, portfolioValuesNoHome(indexP) = planUtility(currentPortfolioValue - homeHere, agent, discountFactor); end
        else
            %(Step 2) the aspiration is valued the way any plan is, at each
            %place where the agent knows its livelihoods: the agent's
            %forecast there and that place's unpaid access costs, but no
            %moving cost (a far-off goal). The plan's value combines those,
            %from the best place (aspirationOptimism 1) to the average over
            %places (0); the stage remembers the best place
            aspLayers = focalPlan(aspirationStage).layers;
            aspStart = stageStarts(aspirationStage);
            places = find(any(agent.knowsIncomeLocation(:, aspLayers), 2))';
            if isempty(places)
                portfolioValues(indexP) = planUtility(currentPortfolioValue, agent, discountFactor);
                if logDecisions, portfolioValuesNoHome(indexP) = planUtility(currentPortfolioValue - homeHere, agent, discountFactor); end
            else
                placeValues = zeros(1, numel(places));
                placeValuesNoHome = zeros(1, numel(places));   %(measurement only; logDecisions)
                for indexQ = 1:numel(places)
                    q = places(indexQ);
                    if seasonalMeanAspirations
                        if isempty(aspirationMeans)
                            aspirationMeans = aspirationForecast(agent, utilityVariables, currentT, modelParameters);
                        end
                        placeForecast = reshape(aspirationMeans(q, :, :), size(aspirationMeans, 2), size(aspirationMeans, 3));
                    else
                        if isempty(forecastCache{q})
                            forecastCache{q} = forecastIncome(agent, utilityVariables, q, currentT, modelParameters);
                        end
                        placeForecast = forecastCache{q};
                    end
                    series = currentPortfolioValue;
                    aspForecast = placeForecast(:, aspStart:end);
                    if earnedSeasonal && any(aspLayers(:)' & utilityVariables.seasonalLayer)   %(Step 6b) the first harvest of an aspired livelihood is scaled by the effort it can reach
                        heldAsp = false(size(placeForecast));
                        heldAsp(aspLayers, aspStart:end) = true;
                        aspShare = seasonMultiplier(utilityVariables, heldAsp, currentT, agent.effortAccrued(q, :), modelParameters.cycleLength);
                        aspForecast = aspForecast .* aspShare(:, aspStart:end);
                    end
                    series(aspStart:end) = series(aspStart:end) + ((double(aspLayers) .* accessWeight(q,:)) * aspForecast)';
                    [~, aspCost] = candidateAccessCodes(aspLayers, q, utilityVariables, paidByThen);
                    series(aspStart) = series(aspStart) - aspCost;
                    placeValues(indexQ) = planUtility(series, agent, discountFactor);
                    if logDecisions, placeValuesNoHome(indexQ) = planUtility(series - homeHere, agent, discountFactor); end
                end
                [bestValue, bestQ] = max(placeValues);
                portfolioValues(indexP) = agent.aspirationOptimism * bestValue + (1 - agent.aspirationOptimism) * mean(placeValues);
                if logDecisions, portfolioValuesNoHome(indexP) = agent.aspirationOptimism * max(placeValuesNoHome) + (1 - agent.aspirationOptimism) * mean(placeValuesNoHome); end
                portfolioSubSet{indexP}(aspirationStage).location = places(bestQ);
            end
        end
    end
    
    %optional check I1: at home, the agent's current portfolio is a
    %candidate and passes the credit test (testing only; no effect on behaviour)
    %(the stay option is portfolioSet{1}, the current plan with livelihoods
    %the agent may no longer hold removed; it is kept as index 1)
    if isfield(modelParameters,'debugChecks') && modelParameters.debugChecks > 0 && locationList(indexL) == agent.matrixLocation
        invariantLog('add', 'decisions', 1);
        invariantLog('add', 'nCandidatesHome', numel(iKeptPortfolios));
        invariantLog('add', 'I1', ~any(iKeptPortfolios(:) == 1 & ~exceedsCreditLimit(:)));
    end
    %optional check I10: no option is valued as NaN
    if isfield(modelParameters,'debugChecks') && modelParameters.debugChecks > 0
        invariantLog('add', 'I10', sum(isnan(portfolioValues)));
    end

    %remember the best option here that the agent could not afford (F13)
    if any(exceedsCreditLimit)
        bestBlockedValue(indexL) = max(portfolioValues(exceedsCreditLimit));
    end

    %(diagnostic, measurement only) at home: for each livelihood, was it
    %selectable, drawn into a candidate, still in one after prerequisites,
    %in an affordable one, in the best one here; and how far the best
    %affordable plan containing it fell short of the best plan here
    if isHome && isfield(modelParameters,'debugChecks') && modelParameters.debugChecks > 0
        nLd = size(nearTermPortfolioSet, 2);
        invariantLog('add', 'dgDecisions', 1);
        invariantLog('add', 'dgSelectable', double(selectableHere(:)'));
        invariantLog('add', 'dgDrawn', double(any(rawFirstStages, 1)));
        invariantLog('add', 'dgCandidate', double(any(nearTermPortfolioSet, 1)));
        okP = ~exceedsCreditLimit;
        firstOK = nearTermPortfolioSet(okP, :);
        invariantLog('add', 'dgAffordable', double(any(firstOK, 1)));
        if any(okP)
            valuesOK = portfolioValues(okP);
            [bestOK, iBestOK] = max(valuesOK);
            hasL = any(firstOK, 1);
            gapRel = zeros(1, nLd);
            for indexD = find(hasL)
                gapRel(indexD) = (bestOK - max(valuesOK(firstOK(:, indexD)))) / max(abs(bestOK), eps);
            end
            invariantLog('add', 'dgGapRelSum', gapRel);
            invariantLog('add', 'dgBestHere', double(firstOK(iBestOK, :)));
        end
    end

    %(Step 12, measurement only) the options faced at this place
    if logPaths
        optStats = optionStatsAdd(optStats, portfolioSubSet, portfolioValues, exceedsCreditLimit, isHome);
    end

    %exclude new portfolios that are out of reach due to credit limit

    if logDecisions && any(~exceedsCreditLimit)   %(measurement only)
        bestValueNoHome(indexL) = max(portfolioValuesNoHome(~exceedsCreditLimit));
    end
    portfolioValues(exceedsCreditLimit) = [];
    portfolioSubSet(exceedsCreditLimit,:) = [];
    portfolioAccessCodes(exceedsCreditLimit) = [];


    if(~isempty(portfolioValues))

        %sort them
        [sortedValues,indexSorted] = sort(portfolioValues,'descend');
        
        
        %save the top few to the 'best portfolio' list
        for indexB = 1:min(agent.numBestPortfolio,length(indexSorted))
            agent.bestPortfolios{locationList(indexL), indexB} = portfolioSubSet{indexSorted(indexB)};
        end
        
        if confirmEntry
            rankedValues{indexL} = sortedValues;
            rankedPlans{indexL} = portfolioSubSet(indexSorted);
            rankedCodes{indexL} = portfolioAccessCodes(indexSorted);
        end

        %save the best for current evaluation
        locationValue(indexL) = sortedValues(1);
        locationPortfolio{indexL} = portfolioSubSet{indexSorted(1)};
        %(F3: the access codes are a column with no footer, so no trim)
        locationAccessCodes{indexL} = portfolioAccessCodes{indexSorted(1)};
    else
        locationValue(indexL) = -Inf;

        locationPortfolio{indexL} = agent.currentPlan;   %(D9)
    
    end

    agent.bestPortfolioValues(locationList(indexL)) = locationValue(indexL);

    %scale this value by place attachment.  this affects ONLY the current
    %comparison of different places; the unscaled value is stored above.
    %thus the effect of place attachment will always be relative and matter
    %at the point of decision-making

    %(Step 10) only in the legacy model; the exposure model adds homeValue
    %to each quarter of the plan instead
    if attachmentModelIs(modelParameters, 'legacy')
        locationValue(indexL) = scaleByAttachment(locationValue(indexL), agent.currentPAScaler(locationList(indexL)), modelParameters);
        bestBlockedValue(indexL) = scaleByAttachment(bestBlockedValue(indexL), agent.currentPAScaler(locationList(indexL)), modelParameters);
        if confirmEntry
            rankedValues{indexL} = arrayfun(@(v) scaleByAttachment(v, agent.currentPAScaler(locationList(indexL)), modelParameters), rankedValues{indexL});
        end
    end
end
agent.consideredPortfolios = consideredPortfolioSet;


%now identify the best one. 
[~,indexSorted] = sort(locationValue,'descend');


%choose the best location, breaking ties at random among finite values
%only. if no location has a finite value, stay (F1)
finiteLocations = find(isfinite(locationValue));
if confirmEntry   %(confirmCappedEntry) the best plan whose capped places are free now
    [choice, locationValue, locationPortfolio, locationAccessCodes] = confirmedChoice(locationList, currentLocation, ...
        rankedValues, rankedPlans, rankedCodes, locationValue, locationPortfolio, locationAccessCodes, heldAtStart, utilityVariables, agent.currentPlan);
elseif isempty(finiteLocations)
    choice = find(locationList == currentLocation, 1);
else
    tied = finiteLocations(locationValue(finiteLocations) == max(locationValue(finiteLocations)));
    choice = tied(1);
    if length(tied) > 1
        choice = tied(randperm(length(tied),1));
    end
end

%the agent is trapped if an option it could not afford, anywhere, was
%better than the one it chose (F13)
agent.trapped = double(any(bestBlockedValue > locationValue(choice)));
if logPaths   %(Step 12, measurement only)
    agent = optionStatsFinish(agent, optStats, locationValue(choice), bestBlockedValue, currentT);
end

bestLocation = locationList(choice);
bestPortfolio = locationPortfolio{choice};

%optional check I7: a move goes only to a location with a finite value at
%least as good as home's (testing only; no effect on behaviour)
if isfield(modelParameters,'debugChecks') && modelParameters.debugChecks > 0 && currentLocation ~= bestLocation
    homeIndexCheck = find(locationList == currentLocation, 1);
    invariantLog('add', 'moves', 1);
    invariantLog('add', 'I7', ~(isfinite(locationValue(choice)) && locationValue(choice) >= locationValue(homeIndexCheck)));
end

%if the best portfolio isn't where we currently are, we have to move
if(currentLocation ~= bestLocation) 
    
    moved = agent.matrixLocation;
    %(Step 6b, M11) remember where the agent left and when (most recent
    %first, one row per place); a return within a cycle is a round trip
    if ~isempty(agent.recentLocationsLeft)
        back = agent.recentLocationsLeft(:, 1) == bestLocation & agent.recentLocationsLeft(:, 2) >= currentT - modelParameters.cycleLength;
        if any(back) && isfield(modelParameters,'debugChecks') && modelParameters.debugChecks > 0
            invariantLog('add', 'roundTrips', 1);
        end
        agent.recentLocationsLeft(agent.recentLocationsLeft(:, 1) == currentLocation, :) = [];
    end
    agent.recentLocationsLeft = [currentLocation currentT; agent.recentLocationsLeft(1:min(end, 4), :)];
    %pay moving costs
    agent.wealth = agent.wealth - locationMovingCosts(choice);
    
    %update location - this includes i) the matrixLocation (which is the
    %location's index in the location vector, ii) the cityID, which is the
    %unique identifier for the city (used in mapping and in distinguishing
    %from other administrative scales), and iii) the visX and visY markers
    %used to place the agent uniquely somewhere in the appropriate
    %lowest-level unit for visualization purposes
    agent.matrixLocation = locationList(choice);

    agent.location = mapVariables.locations(agent.matrixLocation,:).cityID;


    locationMapIndex = find(mapVariables.map(:,:,end) == agent.location);
    if(isempty(locationMapIndex))
        %this particular city is either sub-pixel size or shares all pixels with other cities and lost each one
        %SO, just set visLocation to the established location of the city
        %centroid
        visLocation = mapVariables.locations.LocationIndex(agent.matrixLocation);
    else
        visLocation = locationMapIndex(randperm(length(locationMapIndex),1));
    end
    [locationX, locationY] = ind2sub([mapParameters.sizeX mapParameters.sizeY],visLocation);
    agent.visX = locationX + rand() - 0.5;
    agent.visY = locationY + rand() - 0.5;
    
    %mark the agent as having moved
    moved = [moved; agent.matrixLocation];

end

%pay any access costs necessary to make use of this layer
codesToPay = locationAccessCodes{choice};  %(F14: the location chosen)
[newCosts, parentPay] = schoolCostSplit(agent, codesToPay, utilityVariables, modelParameters);   %(7 Dec 2026) parents may pay for school
agent.wealth = agent.wealth - newCosts;
agent.schoolPaidByParents = agent.schoolPaidByParents + sum(parentPay);
parents = {agent.mother, agent.father};
for indexK = find(parentPay > 0)
    parents{indexK}.wealth = parents{indexK}.wealth - parentPay(indexK);
    parents{indexK}.paidForChildren = parents{indexK}.paidForChildren + parentPay(indexK);
end
agent.accessCodesPaid(codesToPay) = true;

%now that we've paid everything, give the new portfolio to the agent, but
%only give layers that actually have open slots ... this could be an
%unlucky agent that shows up and doesn't get what they dreamed of.
%(Step 2, F12: no try/catch here, so a failure stops the run)
%(Step 6, F11) only livelihoods newly entered are checked: an agent that
%stays where it is keeps what it holds. (D7) for capped livelihoods the
%check uses live occupancy, so places fill as agents decide this quarter;
%those who arrive to find one full go without it
newLayers = bestPortfolio(1).layers;
kept = newLayers & heldAtStart & (agent.matrixLocation == currentLocation);
capped = utilityVariables.hardSlotCountYN(agent.matrixLocation,:);
if isfield(utilityVariables, 'liveCount')
    live = utilityVariables.liveCount;
    live(currentLocation,:) = live(currentLocation,:) - heldAtStart;
    full = live(agent.matrixLocation,:) >= utilityVariables.nExpected(agent.matrixLocation,:);
else
    full = ~utilityVariables.hasOpenSlots(agent.matrixLocation,:);
end
blocked = newLayers & ~kept & capped & full;
if isfield(modelParameters,'debugChecks') && modelParameters.debugChecks > 0
    invariantLog('add', 'dgCapBlocked', double(blocked(:)'));   %(diagnostic)
end
if any(blocked)
    newLayers(blocked) = false;
    newLayers = enforcePrereqs(newLayers, utilityVariables.utilityPrereqs, true(size(newLayers)));
    if isfield(modelParameters,'debugChecks') && modelParameters.debugChecks > 0
        invariantLog('add', 'entryRefused', 1);
        invariantLog('add', 'arrivedToFull', double(agent.matrixLocation ~= currentLocation));
    end
end
bestPortfolio(1).layers = newLayers;
if isfield(utilityVariables, 'liveCount')
    live(agent.matrixLocation,:) = live(agent.matrixLocation,:) + newLayers;
    utilityVariables.liveCount = live;
end
for indexK = 1:numel(bestPortfolio)   % firm stages are here; an aspiration keeps its place
    if ~bestPortfolio(indexK).isAspiration
        bestPortfolio(indexK).location = agent.matrixLocation;
    end
end
%(D9) the plan, and the livelihoods held now as a logical row
agent.currentPlan = bestPortfolio;
agent.currentPortfolio = bestPortfolio(1).layers;

if bestPortfolio(end).isAspiration
    agent.currentAspiration = bestPortfolio(end).layers;
else
    agent.currentAspiration = false(1,size(utilityVariables.utilityHistory,2));
end



%(measurement only) what the agent expected a move to pay, and whether it
%arrived to find a capped livelihood full (moveLog row: quarter, from, to,
%expected income at the destination, expected income at home, entry refused
%on arrival; incomes per quarter over the next four, from the agent's own
%forecasts, weighted by its expected chance of getting in)
if logMoves && agent.matrixLocation ~= currentLocation
    homeIndex = find(locationList == currentLocation, 1);
    expDest = expectedNextYear(forecastCache{agent.matrixLocation}, locationPortfolio{choice}(1).layers, accessWeight(agent.matrixLocation, :));
    expHome = NaN;
    if ~isempty(homeIndex) && isfinite(locationValue(homeIndex))
        expHome = expectedNextYear(forecastCache{currentLocation}, locationPortfolio{homeIndex}(1).layers, accessWeight(currentLocation, :));
    end
    agent.moveLog = [agent.moveLog; currentT, currentLocation, agent.matrixLocation, expDest, expHome, any(blocked)];
end

%(measurement only) classify this decision (logDecision)
if logDecisions
    trainingLayers = isfinite(utilityVariables.utilityDuration(:, 2))';   % school
    [~, complete] = prereqLinks(utilityVariables.utilityPrereqs);
    advancedLayers = any(complete, 2)';                                   % need a completed prerequisite
    agent = logDecision(agent, currentT, locationList, currentLocation, locationValue(choice), ...
        bestBlockedValue, bestValueNoHome, heldAtStart, newLayers, trainingLayers, advancedLayers);
end

%Calculate proportion of portfolios generated that were backCasted
agent.backCastProportion(currentT) = backCastCount / max(1, totalPortfoliosCreated);   %(Step 4, M7) 0, not 0/0, when no random plans were made

end

function v = planUtility(series, agent, discountFactor)
%planUtility  A plan's value to AGENT: the discounted sum over quarters of
%   the prospect-theory value of each quarter's net amount,
%       sum_t  discountFactor(t) * v(x_t),
%   x_t = income - subsistence need - costs paid (+ sharing in), all from
%   the one series built in choosePortfolio, so every flow is discounted the
%   same way. v is prospectValue with the agent's gain curvature
%   (1 - rValue), loss curvature and loss aversion.
%   (Before: (1/alpha) * sign(x) * |x|^alpha with losses times lambda, i.e.
%   one exponent for gains and losses. With lossCurvature = gain curvature
%   this is the same up to the constant 1/alpha, so plans rank the same.)
gainCurvature = 1 - agent.rValue;
lossCurvature = agent.lossCurvature;
if isempty(lossCurvature) || isnan(lossCurvature), lossCurvature = gainCurvature; end
v = prospectValue(series(:)', gainCurvature, lossCurvature, -agent.prospectLoss) * discountFactor;
end

function e = expectedNextYear(forecast, layers, weight)
%expectedNextYear  (measurement only; logMoves) Mean expected income per
%   quarter over the next four from the agent's forecast at a place, for the
%   livelihoods of a plan's first stage; unknown incomes count as 0
if isempty(forecast), e = NaN; return, end
f = forecast(:, 1:min(4, size(forecast, 2)));
f(~isfinite(f)) = 0;
e = mean((double(layers(:)') .* weight) * f);
end

function [choice, locationValue, locationPortfolio, locationAccessCodes] = confirmedChoice(locationList, currentLocation, ...
    rankedValues, rankedPlans, rankedCodes, locationValue, locationPortfolio, locationAccessCodes, heldAtStart, uv, currentPlan)
%confirmedChoice  (modelParameters.confirmCappedEntry) Applying before moving.
%   Each place is valued by its best affordable plan whose newly entered
%   hard-capped livelihoods (school, Skilled) all have a free place now, by
%   live occupancy; plans needing a full place are passed over before any
%   move or payment, instead of the agent moving and finding the place taken
%   (D7). The agent then takes the place worth most, ties broken at random
%   among finite values; if none is finite it stays with its current plan
%   (F1). Plans are still ranked on the agent's beliefs about openings; only
%   whether a place is free now is checked.
useLive = isfield(uv, 'liveCount');
if useLive
    live = uv.liveCount;
    live(currentLocation, :) = live(currentLocation, :) - heldAtStart;
end
for i = 1:numel(locationList)
    dest = locationList(i);
    if useLive
        full = live(dest, :) >= uv.nExpected(dest, :);
    else
        full = ~uv.hasOpenSlots(dest, :);
    end
    locationValue(i) = -Inf;
    for r = 1:numel(rankedValues{i})
        layers = logical(rankedPlans{i}{r}(1).layers);
        kept = layers & heldAtStart & (dest == currentLocation);
        if ~any(layers & ~kept & logical(uv.hardSlotCountYN(dest, :)) & full)
            locationValue(i) = rankedValues{i}(r);
            locationPortfolio{i} = rankedPlans{i}{r};
            locationAccessCodes{i} = rankedCodes{i}{r};
            break
        end
    end
end
home = find(locationList == currentLocation, 1);
finiteLocations = find(isfinite(locationValue));
if isempty(finiteLocations)
    choice = home;
    locationPortfolio{home} = currentPlan;     % nothing could be confirmed: stay as before
    locationAccessCodes{home} = [];
else
    tied = finiteLocations(locationValue(finiteLocations) == max(locationValue(finiteLocations)));
    choice = tied(1);
    if length(tied) > 1
        choice = tied(randperm(length(tied), 1));
    end
end
end

function entryCosts = ownEntryCosts(entryCosts, agent, uv, location, modelParameters)
% (7 Dec 2026) what entering each livelihood at location would cost the agent
% itself, when its parents would pay for school (schoolCostSplit); used by
% the back-cast that decides whether a plan must save first
if ~(isfield(modelParameters, 'parentSchoolSupport') && modelParameters.parentSchoolSupport > 0), return, end
for layer = find(isfinite(uv.utilityDuration(:, 2)))'
    if entryCosts(layer) > 0
        codes = uv.utilityAccessCodesMat(:, layer, location) > 0 & ~logical(agent.accessCodesPaid(:));
        entryCosts(layer) = schoolCostSplit(agent, codes, uv, modelParameters);
    end
end
end
