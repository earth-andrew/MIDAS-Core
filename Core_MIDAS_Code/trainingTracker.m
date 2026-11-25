function [ currentAgent, backCastNum] = trainingTracker(currentAgent, utilityVariables, modelParameters, backCastNum, indexT)
%This function tracks how many periods of "training" an agent has received in
%any given layer. To make this generalizable, we track the periods of
%experience in each layer, even though not all layers may have formal
%training.

%Algorithm
%1. (For agent experience vector) Based on agent's current Portfolio, add 1 period experience for each
%layer in which agent is currently engaged.
% 2.(For agent certification vector) Based on experience vector, adjust any
% certifications from "false" to "true" if agent has reached minimum
% experience needed for certification.
%3. Test if agent aspiration is now selectable. If so, generate random portfolio with this aspiration and set this as the
%agent's current bestPortfolio (Step 1c: the code now does this; it used to
%overwrite currentPortfolio).
%4. If aspiration is still not selectable, update duration of high-fidelity
%portions of currentPortfolio and other bestPortfolios based on extra
%period of training.

[i,j,s] = find(utilityVariables.utilityPrereqs);
%Add increment of 1 period experience for each layer in agent's current
%Portfolio
numLayers = size(utilityVariables.utilityLayerFunctions,1);
currentPortfolio = currentAgent.currentPortfolio(:);   %(D9) livelihoods held now
currentAspiration = find(currentAgent.currentAspiration);
%(Step 2, M2) experience and certification are now updated every quarter
%in the main loop (gainExperience), not here, where they only grew in
%quarters when the agent made a decision

%Test if agent aspiration is now selectable (if aspirations are turned on)
if modelParameters.aspirationsFlag == 1

    selectableLayers = selectableFlag(utilityVariables.utilityPrereqs, utilityVariables.utilityAccessCodesMat, utilityVariables.utilityAccessCosts, currentAgent.training, currentAgent.experience, [], [], utilityVariables.utilityDuration(:,2));

    if any(selectableLayers' & currentAgent.currentAspiration)
        %(Step 1c) offer the plan built around the newly reachable aspiration
        %as a candidate at home (the last 'best' slot), so choosePortfolio
        %weighs it with its costs and the credit check, as the header says.
        %It used to overwrite currentPortfolio, which skipped both.
        if ~isempty(currentAgent.matrixLocation)   % (preallocated agents not yet placed have none)
            %(Step 2) at the place the aspiration points to (the best place
            %the agent knows for it), else here; choosePortfolio always
            %evaluates that place, so the move is decided at full detail
            here = currentAgent.matrixLocation;
            if ~isempty(currentAgent.currentPlan) && currentAgent.currentPlan(end).isAspiration && isfinite(currentAgent.currentPlan(end).location)
                here = currentAgent.currentPlan(end).location;
            end
            [newPlan, backCastNum] = createPortfolio(currentAgent.currentAspiration, find(any(currentAgent.knowsIncomeLocation(here,:),1)),utilityVariables.utilityTimeConstraints, utilityVariables.utilityPrereqs, currentAgent.pAddFitElement, currentAgent.training, currentAgent.experience, utilityVariables.utilityAccessCosts, utilityVariables.utilityDuration, currentAgent.numPeriodsEvaluate, selectableLayers & utilityVariables.layerAvailable(here,:)', [], currentAgent.wealth, backCastNum, utilityVariables.utilityAccessCodesMat, modelParameters, layerEntryCosts(utilityVariables, here, currentAgent.accessCodesPaid));
            [newPlan.location] = deal(here);
            currentAgent.bestPortfolios{here, end} = newPlan;
        end

    %Adjust time of high-fidelity duration if new experience helps fulfill prereq
    else
        %Ensure portfolio is not empty
        if any(currentPortfolio)
            %Identify any layers in currentPortfolio that are prereqs for
            %aspiration
            try
            prereqs = j(i==currentAspiration);
            catch
                f=1;
            end
            prereqs(prereqs == currentAspiration) = [];
            plan = currentAgent.currentPlan;
            %Figure out time left on any prereqs
            if any(prereqs)
                plan(1).layers(prereqs') = true;
                currentAgent.currentPortfolio(prereqs') = true;
                timeToTraining = max(utilityVariables.utilityDuration(prereqs,1) - currentAgent.experience(prereqs));
            else
                timeToTraining = 0;
            end
            %Figure out max time left in any time-bound layers
            timeLeftInLayer = min(min(utilityVariables.utilityDuration(logical(currentPortfolio),2) - currentAgent.experience(logical(currentPortfolio))), currentAgent.numPeriodsEvaluate);
            if timeLeftInLayer < timeToTraining
                highFidelityDuration = max(timeLeftInLayer,0);
            
            else
                highFidelityDuration = max(timeToTraining,0);
            end

            plan = adjustStageDurations(plan, highFidelityDuration, currentAgent.numPeriodsEvaluate);
            currentAgent.currentPlan = plan;
        end

    end


    %Now repeat for the B other best portfolios the agent has stored in each of L locations 
    [sortedLocations, sortedIndex] = sortrows(currentAgent.bestPortfolioValues,-1);
    sortedIndex = sortedIndex(sortedLocations > 0);
    bestLocations = sortedIndex(1:min(length(sortedIndex),currentAgent.numBestLocation));

    if ~isempty(bestLocations)

        for indexL = 1:length(bestLocations)
            locationIndex = bestLocations(indexL);
            nextBest = currentAgent.bestPortfolios{locationIndex,1};
            if ~isempty(nextBest)
                focalPortfolio = nextBest(1).layers';
                focalAspiration = false(1,numLayers);
                if nextBest(end).isAspiration
                    focalAspiration = nextBest(end).layers;  
                end
                indAspiration = find(focalAspiration);

                if any(selectableLayers' & focalAspiration)
                    [newPlan, backCastNum] = createPortfolio(focalAspiration, find(any(currentAgent.knowsIncomeLocation(locationIndex,:),1)),utilityVariables.utilityTimeConstraints, utilityVariables.utilityPrereqs, currentAgent.pAddFitElement, currentAgent.training, currentAgent.experience, utilityVariables.utilityAccessCosts, utilityVariables.utilityDuration, currentAgent.numPeriodsEvaluate, selectableLayers, [], currentAgent.wealth, backCastNum, utilityVariables.utilityAccessCodesMat, modelParameters, layerEntryCosts(utilityVariables, locationIndex, currentAgent.accessCodesPaid));
                    [newPlan.location] = deal(locationIndex);
                    currentAgent.bestPortfolios{locationIndex,1} = newPlan;
                    %Adjust time of high-fidelity duration if new experience helps fulfill prereq
                else
                    %Ensure portfolio is not empty
                    if any(focalPortfolio)
    
                        %Identify any layers in currentPortfolio that are prereqs for aspiration
                        prereqs = j(i==indAspiration);
                        prereqs(prereqs == indAspiration) = [];
    
                        %Figure out time left on any prereqs
                        if any(prereqs)
                            nextBest(1).layers(prereqs') = true;
                            timeToTraining = max(utilityVariables.utilityDuration(prereqs,1) - currentAgent.experience(prereqs));
                        else
                            timeToTraining = 0;
                        end
                        
                        %Figure out max time left in any time-bound layers
                        timeLeftInLayer = min(min(utilityVariables.utilityDuration(logical(focalPortfolio),2) - currentAgent.experience(logical(focalPortfolio))), currentAgent.numPeriodsEvaluate);
                    
                        if timeLeftInLayer < timeToTraining
                            highFidelityDuration = max(timeLeftInLayer,0);
                
                        else
                            highFidelityDuration = max(timeToTraining,0);
                        end
    
                        currentAgent.bestPortfolios{locationIndex,1} = adjustStageDurations(nextBest, highFidelityDuration, currentAgent.numPeriodsEvaluate);
                    end
                end
            end
        end
    end
  end
end

function plan = adjustStageDurations(plan, highFidelityDuration, numPeriodsEvaluate)
%(D9) the duration bookkeeping that used to write into the last columns of
%the plan matrix, unchanged in effect: the first stage gets the new
%high-fidelity duration, then the time left goes to the aspiration if it
%has a non-zero duration, else to the intermediate stage, else the first
%stage takes the whole horizon.
plan(1).duration = highFidelityDuration;
if any(plan(end).layers) && plan(end).duration > 0
    plan(end).duration = numPeriodsEvaluate - sum([plan(1:end-1).duration]);
elseif numel(plan) > 2
    plan(end-1).duration = numPeriodsEvaluate - plan(end-2).duration;
else
    plan(1).duration = numPeriodsEvaluate;
end
plan = normalizePlanDurations(plan, numPeriodsEvaluate);   %(Step 2/6, I6) keep the stages inside the horizon
end
