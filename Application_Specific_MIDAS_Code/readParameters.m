function [agentParameters, modelParameters, networkParameters, mapParameters] = readParameters(inputs)

%All model parameters go here
modelParameters.spinupTime = 10;
modelParameters.numAgents = 500;
mapParameters.sizeX = 600;
mapParameters.sizeY = 600;
mapParameters.levelID = '_PCODE';
mapParameters.levelName = '_EN';
modelParameters.cycleLength = 4;
modelParameters.numCycles = 20;
modelParameters.incomeInterval = 1;
modelParameters.visualizeYN = 0;
modelParameters.listTimeStepYN = 1;
modelParameters.visualizeInterval = 2;
modelParameters.showMovesOrNetwork = 1; %1 for recent moves, 0 for network
modelParameters.movesFadeSteps = 12; 
modelParameters.edgeAlpha = 0.2; 
modelParameters.ageDecision = 15;
modelParameters.ageLearn = 10;
modelParameters.randomLearnMaxLength = 6;   %random learning reveals runs of 1..this many consecutive quarters (6 = 1.5 cycles)
modelParameters.earnedSeasonalIncome = 1;   %(Step 6b, D11) 1 (default from 20 Nov 2026): a seasonal payout pays the share of its season's effort put in at that place; 0: whoever holds it at payout is paid in full, as before
modelParameters.keepAnchorLocations = 1;    %(Step 6b, M11) 1 (default from 20 Nov 2026): places recently left with paid access or effort stay in view; 0: as before
modelParameters.maxAnchorLocations = 1;     %(Step 6b, M11) at most this many anchors per decision
modelParameters.subsistenceCost = 0;        %(Step 7b, D10) consumption per agent per quarter (see subsistenceNeed); 0 = none
modelParameters.childrenInert = 1;          %(Step 9, F9) 1 (default from 20 Nov 2026): agents under ageDecision hold no livelihood and only observe (learning from ageLearn); 0: children are given livelihoods at birth, as before
modelParameters.placeAttachmentAdditive = 0; %(Step 9, M5) 1: attachment always raises a place's value (value + |value|*(scaler-1)); 0: value*scaler as before
modelParameters.forecastWholeYearsInMemory = 1;  %forecasts draw whole past years only from the agent's memory (see forecastIncome); 0 = any past year, as before 20 Nov
modelParameters.aspirationForecastMethod = 'seasonalMean'; %'seasonalMean' (default from 20 Nov 2026): aspirations valued with low-fidelity seasonal means (aspirationForecast); 'full': forecastIncome at each place, as before
modelParameters.utility_k = 4; 
modelParameters.utility_m = 1; 
modelParameters.utility_noise = 0.05;
modelParameters.utility_iReturn = 0.05;
modelParameters.utility_iDiscount = 0.05;
modelParameters.utility_iYears = floor(0.5 * modelParameters.numCycles); %Check that this should be 1/2 of number of cycles

%Utility-Related Parameters
modelParameters.educationCost = 0;
modelParameters.largeFarmCost = 20;
modelParameters.smallFarmCost = 10;
modelParameters.schoolLength = 16;
modelParameters.educationLayer = 6; %Need to denote which layer is education, as this is used in trainingTracker as a flag for when someone completes education


%Aspirations Flag
modelParameters.aspirationsFlag = 1; %0 for no aspirations, 1 to enable aspirations

%Invariant checks (testing only): 0 off, 1 count breaches, 2 stop at first breach
modelParameters.debugChecks = 0;

%Place attachment Flag 
modelParameters.placeAttachmentFlag = 0; %0 for no PA; 1 for PA
modelParameters.placeAttachmentModel = 'exposure';  %(Step 10) 'exposure' (default from 21 Nov 2026): one attachment stock per place, grown by time lived there (and optionally by network ties), valued as a per-quarter home value (updateAttachment, homeValue); 'legacy': the original multiplier (updatePlaceAttachment, scaleByAttachment)
modelParameters.attachHalfLifeYears = 5;    %(Step 10) years of living in a place to reach half attachment from none
modelParameters.forgetHalfLifeYears = 20;   %(Step 10) years for attachment to a place to halve; Inf = never forget
modelParameters.socialAttachmentWeight = 0; %(Step 10) w_s: having all one's network ties at a place counts as w_s of a quarter lived there; 0 = no social attachment

%Shock experiment Flag
modelParameters.shockExperiment = 0; %0 for no shock; 1 for shock
modelParameters.shockNation = 1;       %(Step 13) AdminUnit1 id of the nation the shock hits
modelParameters.shockSteps = 41:52;    %(Step 13) model time steps of the shock
modelParameters.shockFactor = 0.1;     %(Step 13) earnings in the shock are multiplied by this

modelParameters.remitRate = 0;
modelParameters.creditMultiplier = 0.3;
modelParameters.normalFloodMultiplier = 1;
modelParameters.ruralUrbanTime = 0; %Round 1: 0.15; %Proportion of time needed for transit between rural and urban layers of portfolio
modelParameters.randDeath = 250;  %1 / randDeath is probability of death by age bracket
modelParameters.randBirth = 8;
mapParameters.movingCostPerMile = 0; %Round 1: 5725
mapParameters.minDistForCost = 50;
mapParameters.maxDistForCost = 400;
mapParameters.movingAdminCosts = [0; 0; 0; 0]; %m x 1 array for costs moving across (m - 1) admin scales
mapParameters.remitAdminCosts = [100 0; 200 0; 400 0; 800 0]; %m x 1 array for costs moving across (m - 1) admin scales
networkParameters.networkDistanceSD = 7;
networkParameters.connectionsMean = 2; 
networkParameters.connectionsSD = 2;
networkParameters.agentPreAllocation = modelParameters.numAgents * 3;
networkParameters.nonZeroPreAllocation = networkParameters.agentPreAllocation * 10;
networkParameters.weightLocation = 3;
networkParameters.weightNetworkLink = 5;
networkParameters.weightSameLayer = 3;
networkParameters.distancePolynomial = 0.0002;
networkParameters.decayPerStep = 0.002;
networkParameters.interactBump = 0.01;
networkParameters.shareBump = 0.001;
mapParameters.degToRad = 0.0174533;
mapParameters.milesPerDeg = 69; %use for estimating actual distances in distance Matrix
mapParameters.density = 60; %pixels per degree Lat/Long, if using .shp input
mapParameters.colorSpacing = 20;
mapParameters.numDivisionMean = [2 3 3];
mapParameters.numDivisionSD = [0 1 1];
mapParameters.position = [300 100 600 600];
mapParameters.r1 = []; %this will be the spatial reference if we are pulling from a shape file
mapParameters.saveDirectory = './Outputs/';

mapParameters.filePath = []; 
modelParameters.popFile = [];
modelParameters.survivalFile = [];
modelParameters.fertilityFile = [];
modelParameters.farmPayoutQuarters = 1;    %(2 Dec 2026) farm income paid in 1 (Q4), 2 (Q2, Q4) or 4 quarters of the year, same annual total
modelParameters.parentSchoolSupport = 1;   %(7 Dec 2026, default from then) 1: a child's mother and named father pay for its schooling when they can (assignParents, schoolCostSplit); 0: children pay their own, as before
modelParameters.parentSupportAge = 25;     %(7 Dec 2026) parents pay school costs for children younger than this (years)
modelParameters.confirmCappedEntry = 1;    %(3 Dec 2026, default from then) 1: a plan entering school or Skilled work is acted on only if a place is free now (apply before moving; confirmedChoice); 0: places checked on arrival, as before (D7)
modelParameters.logMoves = 0;              %(measurement only) 1: log what each move was expected to pay (agentSummary.moveLog)
modelParameters.logDecisions = 0;          %(measurement only) 1: classify every decision by regime (logDecision) into agentSummary.decisionLog
modelParameters.simulationStartYear = 0;   %(30 Nov 2026) the year of model step 1, for tables with a Year column (0: years count from the start of the run)
modelParameters.regionIDColumn = 'ADM2_PCODE';   %(30 Nov 2026) column naming regions in the population file and in region-specific tables
modelParameters.capacityFile = [];          %(30 Nov 2026) capacity by livelihood as a share of working-age residents, optionally by Year and Region (readCapacityTable); [] = capacity as set in createUtilityLayers
modelParameters.capacityFollowsPopulation = 0;   %(30 Nov 2026) 1: capacity follows each place's working-age population each step; 0: the expected starting population, as before
modelParameters.layoffRule = 'random';      %(30 Nov 2026) when a capped livelihood shrinks below its holders: 'random' or 'seniority' (least experience in it goes first)
modelParameters.agePreferencesFile = './Data/age_specific_params.xls';
modelParameters.utilityDataPath = './Data';
modelParameters.saveImg = true;
modelParameters.shortName = 'Random_map_test';
modelParameters.runID = 'Random_test';
agentParameters.currentID = 1;
agentParameters.incomeShareFractionMean = 0.303;
agentParameters.fatherCostShareMean = 0.5;      %(7 Dec 2026) the father's share of a child's school costs (drawn per child, kept within 0-1)
agentParameters.fatherCostShareSD = 0.25;
agentParameters.parentSupportWillingness = 1;  %(7 Dec 2026) probability that a child's parents will pay for schooling at all
agentParameters.incomeShareFractionSD = 0;
agentParameters.shareCostThresholdMean = 0.3;
agentParameters.shareCostThresholdSD = 0;
agentParameters.wealthMean = 0;
agentParameters.wealthSD = 0;
agentParameters.interactMean = 0.8;
agentParameters.interactSD = 0;
agentParameters.meetNewMean = 0.1;
agentParameters.meetNewSD = 0;
agentParameters.probAddFitElementMean = 1.0;
agentParameters.probAddFitElementSD = 0;
agentParameters.randomLearnMean = 1;
agentParameters.randomLearnSD = 0;
agentParameters.randomLearnCountMean = 5;
agentParameters.randomLearnCountSD = 0;
agentParameters.chooseMean = 1.0;
agentParameters.chooseSD = 0;
agentParameters.knowledgeShareFracMean = 0.3;
agentParameters.knowledgeShareFracSD = 0;
agentParameters.bestLocationMean = 2;
agentParameters.bestLocationSD = 0;
agentParameters.bestPortfolioMean = 2;
agentParameters.bestPortfolioSD = 0;
agentParameters.randomLocationMean = 3;
agentParameters.randomLocationSD = 0;
agentParameters.randomPortfolioMean = 3;
agentParameters.randomPortfolioSD = 0;
agentParameters.bestPortfolioAspirationsMean = 2;
agentParameters.bestPortfolioAspirationsSD = 0;
agentParameters.numPeriodsEvaluateMean = 20;
agentParameters.numPeriodsEvaluateSD = 0;
agentParameters.numPeriodsMemoryMean = 16;
agentParameters.numPeriodsMemorySD = 2;
agentParameters.discountRateMean = 0.24;
agentParameters.discountRateSD = 0;
agentParameters.rValueMean = 0.12;   %gain curvature alpha = 1 - rValue ~ 0.88, as the loss curvature (Tversky & Kahneman 1992); chosen 21 Nov 2026 (was 0.85, alpha 0.15)
agentParameters.rValueSD = 0.1;      %spread across agents (was 0.2)
agentParameters.aspirationOptimismMean = 1; %value aspirations at the best known place (1) or the average over known places (0); see initializeAgent
agentParameters.aspirationOptimismSD = 0;
agentParameters.rValueEpsilon = 0.01; %rValue is drawn from [0, 1 - epsilon]: the value function needs 1 - rValue > 0
agentParameters.bListMean = 0.5;
agentParameters.bListSD = 0.2;
agentParameters.prospectLossMean = 2.418;
agentParameters.prospectLossSD = 0;
agentParameters.lossCurvatureMean = 0.88;  %prospect-theory exponent on losses (beta), Tversky & Kahneman (1992). NaN = same as on gains (1 - rValue), the behaviour before 20 Nov 2026
agentParameters.lossCurvatureSD = 0;
agentParameters.informedExpectedProbJoinLayerMean = 1;
agentParameters.informedExpectedProbJoinLayerSD = 0;
agentParameters.uninformedMaxExpectedProbJoinLayerMean = 0.4;
agentParameters.uninformedMaxExpectedProbJoinLayerSD = 0;
agentParameters.expectationDecayMean = 0.1;
agentParameters.expectationDecaySD = 0;

%agent parameters for place attachment
agentParameters.placeAttachmentMean = 0.3;
agentParameters.placeAttachmentSD = 0.2;
agentParameters.placeAttachmentGrowMean = 0.01;
agentParameters.placeAttachmentGrowSD = 0;
agentParameters.placeAttachmentDecayMean = 0.001;
agentParameters.placeAttachmentDecaySD = 0;
agentParameters.initialPlaceAttachmentMean = 0.5;
agentParameters.initialPlaceAttachmentSD = 0;
agentParameters.homeValueMean = 0.5;   %(Step 10) worth of being fully at home, per quarter, in income units (exposure model; used only when placeAttachmentFlag = 1)
agentParameters.homeValueSD = 0;


%override any input variables. 'inputs' should be a dataset with two columns,
%one with the parameter name and one with the value
if(~isempty(inputs))
    for indexI = 1:size(inputs,1)
        currentValue = inputs.parameterValues{indexI};
        eval([inputs.parameterNames{indexI} ' = currentValue;']);
    end
end

modelParameters.timeSteps = modelParameters.spinupTime + modelParameters.numCycles * modelParameters.cycleLength;  %in this particular experiment only, there are 204 time steps with data


end

