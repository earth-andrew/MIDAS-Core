function newAgent = initializeAgent(agentParameters, utilityVariables, modelParameters, age, gender, location, varargin)

knowledgeShareFrac = min(1,max(0,agentParameters.knowledgeShareFracMean + randn() * agentParameters.knowledgeShareFracSD));
shareCostThreshold = min(1,max(0,agentParameters.shareCostThresholdMean + randn() * agentParameters.shareCostThresholdSD));
incomeShareFraction = min(1,max(0,agentParameters.incomeShareFractionMean + randn() * agentParameters.incomeShareFractionSD));
wealth = max(0,agentParameters.wealthMean + randn() * agentParameters.wealthSD);
numBestLocation = max(1,round(agentParameters.bestLocationMean + randn() * agentParameters.bestLocationSD));
numBestPortfolio = max(1,round(agentParameters.bestPortfolioMean + randn() * agentParameters.bestPortfolioSD));
numBestAspirations = numBestPortfolio; %Set number of best aspirations equal to number of best portfolios
numBestFidelity = numBestPortfolio; %keep track of fidelity length for each best portfolio

numRandomLocation = max(1,round(agentParameters.randomLocationMean + randn() * agentParameters.randomLocationSD));
numRandomPortfolio = max(1,round(agentParameters.randomPortfolioMean + randn() * agentParameters.randomPortfolioSD));
numPeriodsEvaluate = max(1,round(agentParameters.numPeriodsEvaluateMean + randn() * agentParameters.numPeriodsEvaluateSD));
numPeriodsMemory = max(1,round(agentParameters.numPeriodsMemoryMean + randn() * agentParameters.numPeriodsMemorySD));
pInteract = min(1,max(0,agentParameters.interactMean + randn() * agentParameters.interactSD));
pMeetNew = min(1,max(0,agentParameters.meetNewMean + randn() * agentParameters.meetNewSD));
pAddFitElement = min(1,max(0,agentParameters.probAddFitElementMean + randn() * agentParameters.probAddFitElementSD));
pRandomLearn = min(1,max(0,agentParameters.randomLearnMean + randn() * agentParameters.randomLearnSD));
countRandomLearn = max(1,round(agentParameters.randomLearnCountMean + randn() * agentParameters.randomLearnCountSD)); %at least 1 (Step 1c: was min(1,...), which capped it at 1)
pChoose = min(1,max(0,agentParameters.chooseMean + randn() * agentParameters.chooseSD));
%rValue sets the curvature of the prospect-theory value function used in
%choosePortfolio, with exponent 1 - rValue. That function needs an exponent
%in (0, 1], so rValue is drawn from a normal distribution truncated to
%[0, 1 - epsilon] (values outside are redrawn, not clamped)
if isfield(agentParameters, 'rValueEpsilon')
    rValueMax = 1 - agentParameters.rValueEpsilon;
else
    rValueMax = 0.99;
end
if agentParameters.rValueSD <= 0
    rValue = min(max(agentParameters.rValueMean, 0), rValueMax);
else
    rValue = agentParameters.rValueMean + randn() * agentParameters.rValueSD;
    while rValue < 0 || rValue > rValueMax
        rValue = agentParameters.rValueMean + randn() * agentParameters.rValueSD;
    end
end
discountRate = max(0, agentParameters.discountRateMean + randn() * agentParameters.discountRateSD);
prospectLoss = -max(0, agentParameters.prospectLossMean + randn() * agentParameters.prospectLossSD);
%loss curvature (beta in prospectValue). NaN, the default, ties it to the
%gain curvature 1 - rValue, as MIDAS always did. Drawn only when set, so
%runs that don't use it draw the same random numbers as before
lossCurvature = NaN;
if isfield(agentParameters, 'lossCurvatureMean') && ~isnan(agentParameters.lossCurvatureMean)
    lossCurvature = agentParameters.lossCurvatureMean;
    if isfield(agentParameters, 'lossCurvatureSD') && agentParameters.lossCurvatureSD > 0
        lossCurvature = lossCurvature + randn() * agentParameters.lossCurvatureSD;
    end
    lossCurvature = min(1, max(0.01, lossCurvature));
end
pGetLayer_informed = min(1,max(0,agentParameters.informedExpectedProbJoinLayerMean + randn() * agentParameters.informedExpectedProbJoinLayerSD));
pGetLayer_uninformed = min(1,max(0,agentParameters.uninformedMaxExpectedProbJoinLayerMean + randn() * agentParameters.uninformedMaxExpectedProbJoinLayerSD));
fDecay = min(1,max(0,agentParameters.expectationDecayMean + randn() * agentParameters.expectationDecaySD));

placeAttachment = min(1,max(0,agentParameters.placeAttachmentMean + randn() * agentParameters.placeAttachmentSD));

%(Step 2) how an agent values an aspiration across the places it knows:
%1 = at the best place ('dreamer'), 0 = the average over places
%('practical'). No random draw when the SD is 0, so the default leaves
%every other draw as it was.
if ~isfield(agentParameters, 'aspirationOptimismMean'), agentParameters.aspirationOptimismMean = 1; end
if ~isfield(agentParameters, 'aspirationOptimismSD'), agentParameters.aspirationOptimismSD = 0; end
if agentParameters.aspirationOptimismSD > 0
    aspirationOptimism = min(1, max(0, agentParameters.aspirationOptimismMean + randn() * agentParameters.aspirationOptimismSD));
else
    aspirationOptimism = min(1, max(0, agentParameters.aspirationOptimismMean));
end
placeAttachmentGrow = min(1,max(0,agentParameters.placeAttachmentGrowMean + randn() * agentParameters.placeAttachmentGrowSD));
placeAttachmentDecay = min(1,max(0,agentParameters.placeAttachmentDecayMean + randn() * agentParameters.placeAttachmentDecaySD));
initialPlaceAttachment = min(1,max(0,agentParameters.initialPlaceAttachmentMean + randn() * agentParameters.initialPlaceAttachmentSD));
%(Step 10) worth of being fully at home per quarter (exposure model of
%place attachment). No random draw when the SD is 0, so the default leaves
%every other draw as it was.
if ~isfield(agentParameters, 'homeValueMean'), agentParameters.homeValueMean = 0; end
if ~isfield(agentParameters, 'homeValueSD'), agentParameters.homeValueSD = 0; end
if agentParameters.homeValueSD > 0
    homeValue = max(0, agentParameters.homeValueMean + randn() * agentParameters.homeValueSD);
else
    homeValue = max(0, agentParameters.homeValueMean);
end


%bList has elements corresponding to each kind of utility layer present
bList = max(0, agentParameters.bListMean + randn(utilityVariables.numForms,1) * agentParameters.bListSD);

if(~isempty(varargin))
    newAgent = varargin{1};
else
    newAgent = Agent(Inf, location);
end


newAgent.accessCodesPaid = agentParameters.init_accessCodesPaid;
newAgent.knowsIncomeLocation = agentParameters.init_knowsIncomeLocation;
newAgent.effortAccrued = zeros(size(agentParameters.init_knowsIncomeLocation));   %(Step 6b, D11)
newAgent.recentLocationsLeft = zeros(0, 2);   %(Step 6b, M11)
newAgent.scratch = sparse(agentParameters.init_incomeLayersHistory(:));
newAgent.incomeLayersHistory = agentParameters.init_incomeLayersHistory;
newAgent.overlap = agentParameters.init_incomeLayersHistory;
newAgent.expectedProbOpening = agentParameters.init_expectedProbOpening;
newAgent.heardOpening = agentParameters.init_knowsIncomeLocation;
newAgent.personalIncomeHistory = zeros(size(agentParameters.init_incomeLayersHistory,3),1);
newAgent.timeProbOpeningUpdated = zeros(size(agentParameters.init_expectedProbOpening));
newAgent.currentSharedIn = 0;

newAgent.knowledgeShareFrac = knowledgeShareFrac;
newAgent.shareCostThreshold = shareCostThreshold;
newAgent.incomeShareFraction = incomeShareFraction;
newAgent.incomeHistory = zeros(size(modelParameters.timeSteps,1));
newAgent.wealth = wealth;
newAgent.wealthHistory = cell(size(modelParameters.timeSteps,1));
newAgent.realizedUtility = 0;
newAgent.numBestLocation = numBestLocation;
newAgent.numBestPortfolio = numBestPortfolio;
newAgent.placeAttachment = placeAttachment; %agent-specific place attachment 'ness'
newAgent.placeAttachmentGrow = placeAttachmentGrow; %agent-specific place attachment growth rate
newAgent.placeAttachmentDecay = placeAttachmentDecay; %agent-specific place attachment decay rate
newAgent.currentPlaceAttachment = initialPlaceAttachment * ones(size(utilityVariables.utilityBaseLayers,1),1); %attachment to each place
newAgent.currentPAScaler = zeros(size(utilityVariables.utilityBaseLayers,1),1); %scaled utility by place, based on PA
newAgent.homeValue = homeValue;   %(Step 10)
newAgent.attachmentStarted = false;
newAgent.optionLog = zeros(0, 7);   %(Step 12, measurement)
newAgent.decisionLog = zeros(0, 11);   %(measurement; logDecisions)
newAgent.moveLog = zeros(0, 6);   %(measurement; logMoves)
newAgent.mother = []; newAgent.father = [];   %(7 Dec 2026) set by assignParents when parentSchoolSupport is on
newAgent.motherID = NaN; newAgent.fatherID = NaN;
newAgent.fatherCostShare = NaN; newAgent.parentsWilling = false; newAgent.paidForChildren = 0; newAgent.schoolPaidByParents = 0;
newAgent.lastOptions = [];   %(Step 10) updateAttachment sets the starting attachment at the agent's place

newAgent.numRandomLocation = numRandomLocation;
newAgent.numRandomPortfolio = numRandomPortfolio;
newAgent.bestPortfolios = cell(size(utilityVariables.utilityHistory,1),numBestPortfolio);
newAgent.bestAspirations = cell(size(utilityVariables.utilityHistory,1), numBestAspirations);
newAgent.bestFidelity = cell(size(utilityVariables.utilityHistory,1), numBestFidelity);
newAgent.bestPortfolioValues = zeros(size(utilityVariables.utilityHistory,1),numBestPortfolio);
newAgent.consideredPortfolios = [];
newAgent.training = false(size(utilityVariables.utilityLayerFunctions,1),1);
newAgent.diploma = [];
newAgent.experience = zeros(size(utilityVariables.utilityLayerFunctions,1),1);
newAgent.consideredHistory = cell(size(modelParameters.timeSteps,1));
newAgent.agentPortfolioHistory = cell(size(modelParameters.timeSteps,1));
newAgent.agentAspirationHistory = cell(size(modelParameters.timeSteps,1));
newAgent.backCastProportion = zeros(modelParameters.timeSteps,1);
newAgent.pInteract = pInteract;
newAgent.pMeetNew = pMeetNew;
newAgent.pAddFitElement = pAddFitElement;
newAgent.pRandomLearn = pRandomLearn;
newAgent.countRandomLearn = countRandomLearn;
newAgent.pChoose = pChoose;
newAgent.fDecay = fDecay;
newAgent.pGetLayer_informed = pGetLayer_informed;
newAgent.pGetLayer_uninformed = pGetLayer_uninformed;
newAgent.numPeriodsEvaluate = numPeriodsEvaluate;
newAgent.numPeriodsMemory = numPeriodsMemory;
newAgent.discountRate = discountRate;
newAgent.rValue = rValue;
newAgent.aspirationOptimism = aspirationOptimism;
newAgent.bList = bList;
newAgent.prospectLoss = prospectLoss;
newAgent.lossCurvature = lossCurvature;
newAgent.age = age;
newAgent.gender = gender;
end