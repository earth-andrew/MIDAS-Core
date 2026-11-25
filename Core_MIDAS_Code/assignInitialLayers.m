function [ agentList ] = assignInitialLayers( agentList, utilityVariables, currentT, modelParameters )
%assignInitialLayers initializes who is doing what at the start of the
%simulation

numLayers = size(utilityVariables.utilityDuration,1);

%Flag for whether the randomly-generated portfolio is backcasted
backCastCount = 0;

for indexA = 1:length(agentList)
    currentAgent = agentList(indexA);
   %some basic temporary code to initialize layers.  ideally this initial
   %distribution is informed by census data or other.  note that layers
   %that agents' access code profile should be updated to capture their
   %respective initial state, though i haven't done that here.

   
   currentAgent.currentPortfolio = false(size(utilityVariables.utilityLayerFunctions,1),1); 
   currentAgent.currentAspiration = false(size(utilityVariables.utilityLayerFunctions,1),1);
   %(Step 9, F9) with childrenInert, a child holds no livelihood and only
   %observes (it still learns from ageLearn); it first chooses at
   %ageDecision, through choosePortfolio's location filter and open-place
   %check like any other decision
   if isfield(modelParameters, 'childrenInert') && modelParameters.childrenInert > 0 && currentAgent.age < modelParameters.ageDecision
       currentAgent.currentPlan = makePlan(false(1, numLayers), currentAgent.numPeriodsEvaluate, false, currentAgent.matrixLocation);
       currentAgent.currentPortfolio = currentAgent.currentPlan(1).layers;
       currentAgent.currentAspiration = false(1, numLayers);
       currentAgent.currentFidelity = currentAgent.numPeriodsEvaluate;
       currentAgent.firstPortfolio = currentAgent.currentPortfolio;
       currentAgent.agentPortfolioHistory{currentT} = currentAgent.currentPortfolio;
       currentAgent.agentAspirationHistory{currentT} = currentAgent.currentAspiration;
       currentAgent.backCastProportion(currentT) = 0;
       continue
   end
   %(Step 1c) layers needing a completed prerequisite aren't open to a new
   %agent (was: everything allowed). A new agent knows its home's incomes
   %over the past year, so the back-cast checks affordability against those
   %(was: location 1's first year, for everyone)
   selectable = selectableFlag(utilityVariables.utilityPrereqs, [], [], currentAgent.training, currentAgent.experience, [], [], utilityVariables.utilityDuration(:,2));
   firstQ = max(1, currentT - modelParameters.cycleLength);   %the year before now
   if ~isempty(currentAgent.matrixLocation)   %(D5) only what exists here
       selectable = selectable & utilityVariables.layerAvailable(currentAgent.matrixLocation, :)';
   end
   homeIncome = utilityVariables.utilityHistory(currentAgent.matrixLocation, :, firstQ:firstQ + modelParameters.cycleLength - 1);

   %randomly assign a couple of the initial base layers
   [portfolioSet, backCastCount] = createPortfolio([], find(selectable),utilityVariables.utilityTimeConstraints, utilityVariables.utilityPrereqs, currentAgent.pAddFitElement, currentAgent.training, currentAgent.experience, utilityVariables.utilityAccessCosts, utilityVariables.utilityDuration, currentAgent.numPeriodsEvaluate, selectable, homeIncome, currentAgent.wealth, backCastCount, utilityVariables.utilityAccessCodesMat, modelParameters, layerEntryCosts(utilityVariables, currentAgent.matrixLocation, currentAgent.accessCodesPaid));

   %(D9) the starting plan is a single stage lasting the whole horizon
   %(as before; the drawn plan's aspiration is kept separately), and
   %currentPortfolio is that stage's livelihoods as a logical row
   firstStage = portfolioSet(1);
   currentAgent.currentPlan = makePlan(firstStage.layers, currentAgent.numPeriodsEvaluate, false, currentAgent.matrixLocation);
   currentAgent.currentPortfolio = currentAgent.currentPlan(1).layers;
   if portfolioSet(end).isAspiration
       currentAgent.currentAspiration = portfolioSet(end).layers;
   end
   
   currentAgent.currentFidelity = firstStage.duration;
   
   currentAgent.accessCodesPaid(any(utilityVariables.utilityAccessCodesMat(:,currentAgent.currentPortfolio', currentAgent.matrixLocation),2)) = true;
   
   currentAgent.firstPortfolio = currentAgent.currentPortfolio;
   currentAgent = trainingTracker(currentAgent, utilityVariables, modelParameters, backCastCount, currentT);
   currentAgent.agentPortfolioHistory{currentT} = currentAgent.currentPortfolio;
   currentAgent.agentAspirationHistory{currentT} = currentAgent.currentAspiration;
   currentAgent.backCastProportion(currentT) = backCastCount; %Since only 1 portfolio is randomly generated, this is either 0 or 1
end

