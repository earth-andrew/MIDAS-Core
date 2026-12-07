function [outputs] = midasMainLoop(inputs, runName)
%runMigrationModel.m main time loop of migration model

close all;

tic;

outputs = [];
[agentParameters, modelParameters, networkParameters, mapParameters] = readParameters(inputs);

[agentList, aliveList, modelParameters, agentParameters, mapParameters, utilityVariables, mapVariables, demographicVariables] = buildWorld(modelParameters, mapParameters, agentParameters, networkParameters);
    
numLocations = size(mapVariables.locations,1);
numLayers = size(utilityVariables.utilityLayerFunctions,1);

sizeArray = size(utilityVariables.utilityHistory);
if ~isfield(modelParameters, 'randomLearnMaxLength'), modelParameters.randomLearnMaxLength = 6; end
earnedSeasonal = isfield(modelParameters, 'earnedSeasonalIncome') && modelParameters.earnedSeasonalIncome > 0;   %(Step 6b, D11)
debugOn = isfield(modelParameters, 'debugChecks') && modelParameters.debugChecks > 0;
%(7 Dec 2026) parents may pay for their children's schooling (assignParents, schoolCostSplit);
%children alive at the start are given parents from among the adults where they live
parentSupport = isfield(modelParameters, 'parentSchoolSupport') && modelParameters.parentSchoolSupport > 0;
if parentSupport
    for indexA = find(aliveList)
        if agentList(indexA).age < modelParameters.parentSupportAge
            agentList(indexA) = assignParents(agentList(indexA), [], agentList, aliveList, modelParameters, agentParameters);
        end
    end
end

%create any other outcome variables of interest
countAgentsPerLayer = zeros(numLocations, numLayers, modelParameters.timeSteps);
averageExpectedOpening = countAgentsPerLayer;
averageWealth = zeros(modelParameters.timeSteps ,1);
migrations = zeros(modelParameters.timeSteps,1);
population = zeros(numLocations, modelParameters.timeSteps);
outMigrations = zeros(numLocations, modelParameters.timeSteps);
inMigrations = zeros(numLocations, modelParameters.timeSteps);
migrationMatrix = zeros(numLocations,numLocations,modelParameters.timeSteps);
portfolioHistory = cell(numLocations, modelParameters.timeSteps);
trappedHistory = zeros(length(agentList),modelParameters.timeSteps);
aspirationHistory = zeros(numLayers, modelParameters.timeSteps);
%wealthHistory = zeros(modelParameters.numAgents,modelParameters.timeSteps);

%create a list of shared layers, for use in choosing new link
agentLayers = zeros(length(agentList),size(utilityVariables.utilityLayerFunctions,1));

for indexA = 1:length(agentList)   %(Step 1c) layers held now; plans carry duration and fidelity columns
    agentLayers(indexA,:) = agentList(indexA).currentPortfolio(1,1:size(agentLayers,2));
end


agentLocations = ones(1,length(agentList));
agentLocations(aliveList) = [agentList(aliveList).matrixLocation];

%optional invariant checks (modelParameters.debugChecks: 0 off, 1 count, 2 stop)
debugChecks = isfield(modelParameters,'debugChecks') && modelParameters.debugChecks > 0;
if debugChecks
    checkModes = {'log','stop'};
    invariantLog('reset', modelParameters.timeSteps, checkModes{min(2, modelParameters.debugChecks)});
    checkState = struct();
end

aspState = struct();   %(Step 12)
snapshots = {};   %(measurement only; snapshotSteps)
layoffHistory = zeros(numLocations, numLayers, modelParameters.timeSteps);   %(30 Nov 2026) used with a capacity schedule
capacityHistory = zeros(numLocations, numLayers, modelParameters.timeSteps);
for indexT = 1:modelParameters.timeSteps
    
    %update the social network links ... cap any that swelled above 1 in
    %the last loop, and allow all to decay to no less than 0
    mapVariables.network(mapVariables.network ~= 0) = min(1,mapVariables.network(mapVariables.network ~= 0));
    mapVariables.network(mapVariables.network ~= 0) = max(0,mapVariables.network(mapVariables.network ~= 0) - networkParameters.decayPerStep);
        
    livingAgents = agentList(aliveList);

    %(30 Nov 2026) capacity that changes over time (a capacity table, or
    %capacity following the working-age population): this step's capacity,
    %then layoffs where a capped livelihood now has more holders than places
    if isfield(utilityVariables, 'capacitySchedule')
        cs = utilityVariables.capacitySchedule;
        workingAge = cs.expectedWorkingAge;
        if cs.followsPopulation
            adult = [livingAgents.age] >= modelParameters.ageDecision;
            workingAge = accumarray([livingAgents(adult).matrixLocation]', 1, [numLocations 1]);
        end
        utilityVariables.nExpected = capacityAt(cs, indexT, workingAge);
        [layoffsNow, laidOff] = applyLayoffs(livingAgents, utilityVariables, numLayers, cs.layoffRule);
        for indexK = 1:size(laidOff, 1)
            agentLayers(laidOff(indexK, 1), laidOff(indexK, 2)) = 0;
        end
        layoffHistory(:, :, indexT) = layoffsNow;
        capacityHistory(:, :, indexT) = utilityVariables.nExpected;
    end

    %(Step 6, D7) live occupancy of each livelihood at each place, kept up to
    %date as agents die, are born and decide during this quarter; entry to
    %capped livelihoods checks it (choosePortfolio), while expectations of
    %openings stay based on last quarter
    utilityVariables.liveCount = zeros(numLocations, numLayers);
    for indexA = 1:length(livingAgents)
        utilityVariables.liveCount(livingAgents(indexA).matrixLocation, :) = utilityVariables.liveCount(livingAgents(indexA).matrixLocation, :) + ...
            logical(livingAgents(indexA).currentPortfolio(1, 1:numLayers));
    end
    currentRandOrder = randperm(length(livingAgents));

    %(Step 10) social part of place-attachment exposure: each living agent's
    %share of tie strength at each place, from where everyone is at the
    %start of the quarter (only when the exposure model has w_s > 0)
    tieShares = [];
    if attachmentModelIs(modelParameters, 'exposure') && isfield(modelParameters, 'socialAttachmentWeight') && modelParameters.socialAttachmentWeight > 0
        livingIds = [livingAgents.id];
        tieShares = placeTieShares(mapVariables.network, livingIds, [livingAgents.matrixLocation], numLocations);
        tieRow = zeros(1, max(livingIds));
        tieRow(livingIds) = 1:numel(livingIds);
    end

    %Update average utilities for aspirational portfolios
    %(aspirations are valued from each agent's own forecast in
    %choosePortfolio, so no population-wide aspiration values are needed)
        
    %update agent age, information and preferences, looping across agents
    for indexA = 1:length(currentRandOrder)        
        currentAgent = livingAgents(currentRandOrder(indexA));
        currentPortfolio = logical(currentAgent.currentPortfolio(1,1:size(utilityVariables.utilityHistory,2)));
        
        %age the agent
        currentAgent.age = currentAgent.age + modelParameters.cyclesPerTimeStep;

        %draw number to see if agent survives to this timestep
        agentSurvives = rand() < interp1([demographicVariables.agePointsSurvival], [demographicVariables.survivalRate(currentAgent.matrixLocation,:,currentAgent.gender,min(indexT,end))], currentAgent.age);

        if(~agentSurvives)

            %don't delete the agent, because we get into a re-indexing
            %nightmare.  just mark it dead, and force all network links to
            %0
            mapVariables.network(currentAgent.id, [currentAgent.network(:).id]) = 0;
            mapVariables.network([currentAgent.network(:).id],currentAgent.id) = 0;
            currentAgent.TOD = indexT;
            aliveList(currentAgent.id) = false;
            utilityVariables.liveCount(currentAgent.matrixLocation, :) = utilityVariables.liveCount(currentAgent.matrixLocation, :) - currentPortfolio;   %(D7)
            continue;
        end
        
        %update any age-specific agent parameters
 
        %agent expectations on openings are all updated based on how old
        %they are, with formula p = f(t) * A + (1 - f(t)) * B * rand(); f(t) =
        %f_init * (1 - d) ^ t ... A is the best case expectation with new
        %information, and B is the best case expectation in the absence of
        %any information.  As information gets older, expectation shifts
        %from based in A to mostly B
        temp_f =  (1 - currentAgent.fDecay).^(indexT - currentAgent.timeProbOpeningUpdated);
        currentAgent.expectedProbOpening = currentAgent.pGetLayer_informed * currentAgent.heardOpening .* temp_f + currentAgent.pGetLayer_uninformed * rand(size(temp_f)) .* (1 - temp_f);
        
        
        %agent gets updated knowledge of any openings available in layers
        %that it occupies
        currentAgent.heardOpening(currentAgent.matrixLocation,currentPortfolio) = utilityVariables.hasOpenSlots(currentAgent.matrixLocation,currentPortfolio);
        currentAgent.timeProbOpeningUpdated(currentAgent.matrixLocation,currentPortfolio) = indexT;
 
        %Update place attachment for all places for this agent
        %(Step 10) exposure model when on; otherwise the original update
        %(which only feeds the legacy scaler, so it changes nothing when
        %attachment is off)
        if attachmentModelIs(modelParameters, 'exposure')
            if isempty(tieShares)
                currentAgent = updateAttachment(currentAgent, [], modelParameters);
            else
                currentAgent = updateAttachment(currentAgent, tieShares(tieRow(currentAgent.id), :)', modelParameters);
            end
        else
            currentAgent = updatePlaceAttachment(currentAgent, mapVariables.distanceMatrix_scaled);
        end

        %draw number to see if (for female agents) agent gives birth
        if(currentAgent.gender == 2 && currentAgent.age >= modelParameters.ageDecision)
            agentGivesBirth = rand() < interp1(demographicVariables.agePointsFertility, demographicVariables.fertilityRate(currentAgent.matrixLocation,:,min(indexT,end)), currentAgent.age);
            if(agentGivesBirth)
                gender = 2 - (rand() > 0.5);  %let it be equally likely to be 1 or 2
                age = 0;
                
                %newBaby = initializeAgent(agentParameters, utilityVariables, age, gender, currentAgent.location, agentList(agentParameters.currentID));
                newBaby = initializeAgent(agentParameters, utilityVariables, modelParameters, age, gender, currentAgent.location);
                newBaby.id = agentParameters.currentID;
                agentList(agentParameters.currentID) = newBaby;
                agentParameters.currentID = agentParameters.currentID + 1;
                newBaby.matrixLocation = currentAgent.matrixLocation;
                if parentSupport, newBaby = assignParents(newBaby, currentAgent, agentList, aliveList, modelParameters, agentParameters); end   %(7 Dec 2026)
                newBaby.DOB = indexT;
                newBaby.moveHistory = [indexT currentAgent.matrixLocation currentAgent.visX currentAgent.visY];
                newBaby.visX = currentAgent.visX;
                newBaby.visY = currentAgent.visY;
                
                newBaby.network = currentAgent;
                newBaby.myIndexInNetwork(1) = length(currentAgent.network)+1;
                currentAgent.network(end+1) = newBaby;
                currentAgent.myIndexInNetwork(end+1) = 1;
                currentAgent.lastIntendedShareIn(end+1) = 0;
                
                newBaby = assignInitialLayers(newBaby, utilityVariables, indexT, modelParameters);
                utilityVariables.liveCount(newBaby.matrixLocation, :) = utilityVariables.liveCount(newBaby.matrixLocation, :) + logical(newBaby.currentPortfolio(1, 1:numLayers));   %(D7)
                
                mapVariables.network(newBaby.id, currentAgent.id) = 1;
                mapVariables.network(currentAgent.id, newBaby.id) = 1;
                aliveList(newBaby.id) = true;
                                
                %update this line in the array used to choose new links
                agentLayers(newBaby.id,:) = newBaby.currentPortfolio(1,1:size(agentLayers,2)); %(Step 1c) plans carry duration and fidelity columns
                agentLocations(newBaby.id) = newBaby.matrixLocation;
                
            end
        end
        
        %draw number to see if agent meets a new agent
        if(rand() < currentAgent.pMeetNew)
            %%the next bit of code sets up input to the application-specific
            %%function that generates likelihoods for new links.  may need to be
            %%adjusted depending on application
            
            %the REASON it isn't totally exported to an
            %application-specific function is that passing the large
            %network matrix around can be costly
            
            %create a list of 'shared weighted connections' with other agents;
            %(speed, 24 Nov 2026) multiply by the network itself when it is
            %exactly the size of the agent list (it is preallocated to match):
            %indexing it as network(1:n, 1:n) copied the whole sparse matrix
            %at every meeting, so the cost grew with population squared.
            %Same arithmetic, same result.
            nAgentsAll = length(agentList);
            if size(mapVariables.network, 1) == nAgentsAll && size(mapVariables.network, 2) == nAgentsAll
                connectionsWeight = mapVariables.network(currentAgent.id, :) * mapVariables.network;
            else
                connectionsWeight = mapVariables.network(currentAgent.id,1:nAgentsAll)*mapVariables.network(1:nAgentsAll, 1:nAgentsAll);
            end
            %connectionsWeight = mapVariables.network(currentAgent.id,[livingAgents.id])*mapVariables.network([livingAgents.id], [livingAgents.id]);
            
            %make a list of existing connections and dead agents, who
            %should not have any weight in the calculations
            currentConnections = mapVariables.network(currentAgent.id,:) > 0;
            %currentConnections2 = mapVariables.network(currentAgent.id,:) > 0;
            %currentConnections([agentList.TOD] > 0 | [agentList.DOB] < 0) = true;
            %currentConnections2(~aliveList) = true;
            
           
            currentConnections(currentAgent.id) = true;
            
            %create a list of distances to other agents, based on their location
            distanceWeight = mapVariables.distanceMatrix(currentAgent.matrixLocation,agentLocations);

            
            %create a list of shared layers (in same location) using
            %agentLayers            
            sameLocation = agentLocations == currentAgent.matrixLocation;
            layerWeight = sparse(ones(sum(sameLocation),1),find(sameLocation), currentPortfolio * agentLayers(sameLocation,:)', 1, length(agentList));

            %identify the new network link using the appropriate function for this
            %simulation
            newAgentConnection = chooseNewLink(networkParameters, connectionsWeight, distanceWeight, layerWeight, currentConnections, aliveList);
            connectedAgent = agentList((newAgentConnection));
            
            %now update all network parameters
            strength = rand();
            mapVariables.network(currentAgent.id, connectedAgent.id) = strength;
            mapVariables.network(connectedAgent.id, currentAgent.id) = strength;
            
            currentAgentNetworkSize = length(currentAgent.network);
            partnerAgentNetworkSize = length(connectedAgent.network);
            currentAgent.myIndexInNetwork(currentAgentNetworkSize+1) = partnerAgentNetworkSize+1;
            connectedAgent.myIndexInNetwork(partnerAgentNetworkSize+1) = currentAgentNetworkSize+1;
            currentAgent.lastIntendedShareIn(end+1) = 0;
            connectedAgent.lastIntendedShareIn(end+1) = 0;
            currentAgent.network(end+1) = connectedAgent;
            connectedAgent.network(end+1) = currentAgent;
            
        end
        
        %draw number to see if agent has social interaction with existing
        %network
        if(rand() < currentAgent.pInteract && currentAgent.age >= modelParameters.ageLearn)
            if(~isempty(currentAgent.network))
                
                %can't talk to dead people
                potentialPartners = currentAgent.network([currentAgent.network.TOD] < 0);
                if(~isempty(potentialPartners))
                    %choose an agent in social network and exchange
                    
                    %have to name currentAgent and partner as outputs of the
                    %function, otherwise MATLAB simply creates a copy of them
                    %inside the function to do writing, and doesn't write to
                    %the original
                    partner = potentialPartners(randperm(length(potentialPartners),1));
                    
                    [currentAgent, partner] = interact(currentAgent, partner, indexT);
                    
                    
                    
                    currentAgent.knowsIncomeLocation = any(currentAgent.incomeLayersHistory,3);
                    partner.knowsIncomeLocation = any(partner.incomeLayersHistory,3);
                    
                    mapVariables.network(currentAgent.id, partner.id) = mapVariables.network(currentAgent.id, partner.id) + networkParameters.interactBump;
                    mapVariables.network(partner.id, currentAgent.id) = mapVariables.network(partner.id, currentAgent.id) + networkParameters.interactBump;
                end
            end
        end
        
        %draw number to see if agent learns anything randomly new about
        %income in the world around it
        if(rand() < currentAgent.pRandomLearn && currentAgent.age >= modelParameters.ageLearn)
            %each draw reveals a run of consecutive past quarters of one
            %layer at one location, ending at a random quarter, of random
            %length 1..randomLearnMaxLength (so a run can show a whole
            %cycle, seasons included, rather than one isolated quarter)
            for indexR = 1:currentAgent.countRandomLearn
                learnedLoc = randi(sizeArray(1));
                learnedLayer = randi(sizeArray(2));
                runEnd = randi(indexT);
                runLength = randi(max(1, modelParameters.randomLearnMaxLength));
                currentAgent.incomeLayersHistory(learnedLoc, learnedLayer, max(1, runEnd - runLength + 1):runEnd) = true;
                %(Step 1c) what's learned at random can be acted on, as with
                %what's learned from network partners
                currentAgent.knowsIncomeLocation(learnedLoc, learnedLayer) = true;
            end
            temp = randperm(prod(size(utilityVariables.hasOpenSlots)), currentAgent.countRandomLearn);
            currentAgent.heardOpening(temp) = utilityVariables.hasOpenSlots(temp);
            currentAgent.timeProbOpeningUpdated(temp) = indexT;
        end
        clear temp;
       
        %draw number to see if agent updates preferences on where to
        %be/what to do
        %% 

        if(rand() < currentAgent.pChoose && indexT > modelParameters.spinupTime && currentAgent.age >= modelParameters.ageDecision)
            [currentAgent, moved, utilityVariables] = choosePortfolio(currentAgent, utilityVariables, indexT, modelParameters, mapParameters, demographicVariables, mapVariables);   %(D7) returns the live counts

            %fprintf(['Agent ' num2str(indexA) ' considered options.\n']);
            currentAgent.agentPortfolioHistory{indexT} = currentAgent.currentPortfolio;
            currentAgent.agentAspirationHistory{indexT} = currentAgent.currentAspiration;
            currentAgent.consideredHistory{indexT} = currentAgent.consideredPortfolios;
            if(~isempty(moved))
                migrations(indexT) = migrations(indexT) + 1;
                inMigrations(moved(2), indexT) = inMigrations(moved(2), indexT) + 1;
                outMigrations(moved(1), indexT) = outMigrations(moved(1), indexT) + 1;
                migrationMatrix(moved(1),moved(2),indexT) = migrationMatrix(moved(1),moved(2),indexT) + 1;
                currentAgent.moveHistory = [currentAgent.moveHistory; indexT currentAgent.matrixLocation currentAgent.visX currentAgent.visY];
                
            end
            
            %update these line in the arrays used to choose new links
            agentLayers(currentAgent.id,:) = currentAgent.currentPortfolio(1,1:size(utilityVariables.utilityHistory,2));
            
            agentLocations(currentAgent.id) = currentAgent.matrixLocation;
        end
       
        
    end %for indexA = 1:currentRandOrder
    
    
    if (mod(indexT, modelParameters.incomeInterval) == 0)
        
        %construct the current counts of the number of agents occupying
        %each layer
        agentCityIndex = [livingAgents(:).matrixLocation]';
        for indexA = 1:length(livingAgents)
            currentPortfolio = logical(livingAgents(indexA).currentPortfolio(1,1:size(utilityVariables.utilityHistory,2)));
            countAgentsPerLayer(agentCityIndex(indexA), currentPortfolio, indexT) = countAgentsPerLayer(agentCityIndex(indexA), currentPortfolio, indexT) + 1;
        end

        %(Step 6b, D11) seasonal income has to be earned: effort accrues
        %while a seasonal livelihood is held at a place, and a payout pays
        %the share of its season's effort the agent put in there. Crowding
        %at a payout counts holders by that share, so harvest-only visitors
        %don't crowd out those who did the work
        numLayersHere = size(utilityVariables.utilityHistory,2);
        earnedShare = ones(length(livingAgents), numLayersHere);
        congestionCounts = countAgentsPerLayer;
        if earnedSeasonal
            quarterNow = mod(indexT - 1, modelParameters.cycleLength) + 1;
            paysNow = utilityVariables.seasonalLayer & utilityVariables.payoffPattern(:, quarterNow)';
            congestionCounts(:, paysNow, indexT) = 0;
            for indexA = 1:length(livingAgents)
                currentAgent = livingAgents(indexA);
                held = logical(currentAgent.currentPortfolio(1,1:numLayersHere));
                loc = currentAgent.matrixLocation;
                earnedShare(indexA, :) = accrueSeason(currentAgent, utilityVariables, held, loc, quarterNow);
                for indexL = find(paysNow)
                    if held(indexL)
                        congestionCounts(loc, indexL, indexT) = congestionCounts(loc, indexL, indexT) + earnedShare(indexA, indexL);
                        if debugOn
                            invariantLog('add', 'seasonPayouts', 1);
                            invariantLog('add', 'seasonPayoutsUnearned', double(earnedShare(indexA, indexL) == 0));
                            invariantLog('add', 'seasonPayoutsPartial', double(earnedShare(indexA, indexL) > 0 && earnedShare(indexA, indexL) < 1));
                        end
                    end
                end
            end
        end

        utilityVariables = updateHistory(utilityVariables, modelParameters, indexT, congestionCounts);
       
        %make payments and transfers as appropriate to all agents, and
        %update knowledge
        for indexA = 1:length(livingAgents)
            currentAgent = livingAgents(indexA);
            currentPortfolio = logical(currentAgent.currentPortfolio(1,1:size(utilityVariables.utilityHistory,2)));
            %find out how much the current agent made, from each layer, and
            %update their knowledge
            incomeLayers = logical(currentPortfolio .* utilityVariables.incomeForms');
            newIncome = sum(reshape(utilityVariables.utilityHistory(currentAgent.matrixLocation, incomeLayers, indexT), 1, []) .* earnedShare(indexA, incomeLayers));   %(Step 6b) seasonal payouts scaled by the effort share; 1 otherwise
        
            currentAgent.incomeHistory(indexT) = newIncome;
            
            %add in any income that has been shared in to the agent, to
            %include in sharing-out decision-making
            newIncome = newIncome + currentAgent.currentSharedIn;
            currentAgent.currentSharedIn = 0;
            currentAgent.personalIncomeHistory(indexT) = newIncome;
            
            currentAgent.incomeLayersHistory(currentAgent.matrixLocation,currentPortfolio,indexT) = true;
            currentAgent.knowsIncomeLocation(currentAgent.matrixLocation, currentPortfolio) = true;
            currentAgent = gainExperience(currentAgent, utilityVariables, modelParameters, indexT); %(Step 2, M2)
            
            
            %estimate the gross intention of sharing out across network:
            %(Step 7b, D10) a share of what is left above subsistence
            need = subsistenceNeed(currentAgent, currentAgent.matrixLocation, indexT, modelParameters);
            [amountToShare, wealthChange] = settleIncome(newIncome, need, currentAgent.incomeShareFraction);
            networkStrengths = mapVariables.network(currentAgent.id, [currentAgent.network(:).id]);

            potentialAmounts = (networkStrengths ./ sum(networkStrengths)) * amountToShare;
            %(Step 2, M14) when every link has decayed to 0 strength, or there's
            %nothing to share, share nothing (0/0 here made wealth NaN for good)
            if ~(sum(networkStrengths) > 0) || ~(amountToShare > 0)
                potentialAmounts = zeros(size(networkStrengths));
            end
            
            %calculate costs associated with those shares
            remittanceFee = mapVariables.remittanceFee(currentAgent.matrixLocation, [currentAgent.network(:).matrixLocation]);
            remittanceRate = mapVariables.remittanceRate(currentAgent.matrixLocation, [currentAgent.network(:).matrixLocation]);
            remittanceCost = remittanceFee + remittanceRate / 100 .* potentialAmounts;
            
            %discard any potential transfers that exceed agent's threshold
            %for costs (i.e., agent stops making transfers if the
            %transaction costs are too much of the overall cost)
            feasibleTransfers = potentialAmounts > 0 & remittanceCost ./ potentialAmounts < currentAgent.shareCostThreshold;
            actualAmounts = zeros(size(potentialAmounts));
            actualPayments = zeros(size(potentialAmounts));
            actualAmounts(feasibleTransfers) = potentialAmounts(feasibleTransfers) - remittanceCost(feasibleTransfers);
            actualPayments(feasibleTransfers) = potentialAmounts(feasibleTransfers);
            
            %share across network and keep the rest
            for indexN = 1:size(currentAgent.network,2)
                currentConnection = currentAgent.network(indexN);
                try
                currentConnection.lastIntendedShareIn(currentAgent.myIndexInNetwork(indexN)) = potentialAmounts(indexN);
                catch
                    f=1;
                end
                if(actualAmounts(indexN) > 0)
                    
                    %income shared in is held separate until that agent
                    %comes around to their own income loop
                    currentConnection.currentSharedIn = currentConnection.currentSharedIn + actualAmounts(indexN);
                    
                    mapVariables.network(currentAgent.id, currentConnection.id) = mapVariables.network(currentAgent.id, currentConnection.id) + networkParameters.shareBump;
                    mapVariables.network(currentConnection.id, currentAgent.id) = mapVariables.network(currentConnection.id, currentAgent.id) + networkParameters.shareBump;
                    
                end
            end
            currentAgent.wealth = currentAgent.wealth + wealthChange - sum(actualPayments);   %(Step 7b) income - need - shared out
            currentAgent.wealthHistory{indexT} = currentAgent.wealth;
        end
    end %if (mod(indexT, modelParameters.incomeInterval) == 0)
    
    %ANY ACTIONS NECESSARY FOR NEXT TIMESTEP, TO OCCUR AFTER INCOME UPDATED
    %update the system-wide record of whether a layer has open slots or not
    utilityVariables.hasOpenSlots = countAgentsPerLayer(:,:,indexT) < utilityVariables.nExpected & utilityVariables.hardSlotCountYN | ~utilityVariables.hardSlotCountYN;

    %(Step 12, measurement only) aspirations taken up, achieved, abandoned
    if isfield(modelParameters, 'logAgentPaths') && modelParameters.logAgentPaths > 0
        aspState = trackAspirations(agentList(aliveList), indexT, aspState, modelParameters);
    end
    if isfield(modelParameters, 'snapshotSteps') && any(modelParameters.snapshotSteps == indexT)   %(measurement only) each living agent's state at chosen steps
        snapshots{end+1} = agentSnapshot(agentList(aliveList), indexT); %#ok<AGROW>
    end
    if debugChecks
        checkState = checkInvariants(agentList(aliveList), utilityVariables, modelParameters, indexT, checkState);
        invariantLog('flush', indexT);
    end

    %update our time path of trapped agents
    trappedHistory(aliveList([agentList(aliveList).trapped] > 0),indexT) = 1; %(Step 2) living agents only; dead ones stayed counted
    %Count number of agents with aspiration for each layer in time T
   
    if (modelParameters.visualizeYN & mod(indexT, modelParameters.visualizeInterval) == 0)
        
        mapVariables.indexT = indexT;
        mapVariables.cycleLength = modelParameters.cycleLength;
        %visualize the map
        [mapHandle] = visualizeMap(livingAgents, mapVariables, mapParameters, modelParameters);
            set(gcf,'Position',mapParameters.position)
        drawnow();
        fprintf([runName ' - Map updated.\n']);
        if(modelParameters.saveImg)
           print('-dpng','-painters','-r100', [mapParameters.saveDirectory modelParameters.shortName num2str(10000+indexT) '.png']); 
           fprintf([runName ' - Map saved.\n']);                
        end

    end
    
    averageWealth(indexT) = mean([livingAgents(:).wealth]);   %(Step 4, F10) no 'omitnan': a NaN would show here
    temp = reshape(cell2mat({livingAgents.expectedProbOpening}), size(livingAgents(1).expectedProbOpening, 1), size(livingAgents(1).expectedProbOpening,2), length(livingAgents));
    averageExpectedOpening(:,:,indexT) = mean(temp,3);
    clear temp;

    %%%%
    %averageExpectedOpening(:,:,indexT) = 0;
    numLivingAgents = length(livingAgents);
    if(numLivingAgents > 0)
        for indexI = 1:length(livingAgents)
            averageExpectedOpening(:,:,indexT) = averageExpectedOpening(:,:,indexT) + livingAgents(indexI).expectedProbOpening;        
        end
        averageExpectedOpening(:,:,indexT) = averageExpectedOpening(:,:,indexT) / indexI;
    end
    %%%%
    
    if(modelParameters.listTimeStepYN)
        fprintf([runName ' - Time step ' num2str(indexT) ' of ' num2str(modelParameters.timeSteps) ' - ' num2str(migrations(indexT)) ' migrations across ' num2str(numLivingAgents) ' total agents.\n']);
    end

    
    %%update portfolioHistory
    for indexJ = 1:numLocations
       portfolioHistory{indexJ, indexT} = {(agentList([agentList.matrixLocation] == indexJ).currentPortfolio)};
       population(indexJ, indexT) = sum([agentList.matrixLocation] == indexJ);
    end
end %for indexT = 1:modelParameters.timeSteps

%prepare outputs
outputs.averageWealth = averageWealth;
outputs.countAgentsPerLayer = countAgentsPerLayer;
outputs.migrations = migrations;
outputs.mapVariables = mapVariables;
outputs.inMigrations = inMigrations;
if isfield(utilityVariables, 'capacitySchedule')   %(30 Nov 2026)
    outputs.layoffs = layoffHistory;
    outputs.capacity = capacityHistory;
end
outputs.outMigrations = outMigrations;
outputs.migrationMatrix = migrationMatrix;
outputs.averageExpectedOpening = averageExpectedOpening;
outputs.utilityHistory = utilityVariables.utilityHistory;
outputs.portfolioHistory = portfolioHistory;
outputs.population = population;
outputs.trappedHistory = trappedHistory;
outputs.aspirationHistory = aspirationHistory;
if isfield(modelParameters, 'logAgentPaths') && modelParameters.logAgentPaths > 0   %(Step 12)
    outputs.aspirationLog = finishAspirationLog(aspState, modelParameters.timeSteps);
end
if isfield(modelParameters, 'snapshotSteps') && ~isempty(modelParameters.snapshotSteps)
    outputs.snapshots = snapshots;
end
if debugChecks
    outputs.checks = invariantLog('get');
    outputs.checks.nExpected = utilityVariables.nExpected;
    outputs.checks.hardSlotCountYN = utilityVariables.hardSlotCountYN;
end


agentList = agentList(1:agentParameters.currentID-1);
agentSummary = table([agentList(:).id]','VariableNames',{'id'});
agentSummary.wealth = [agentList(:).wealth]';
agentSummary.age = [agentList(:).age]';          %age at the end of the run, or at death
agentSummary.gender = [agentList(:).gender]';    %1 male, 2 female
agentSummary.DOB = [agentList(:).DOB]';          %time step of birth (0 = a starting agent)
agentSummary.location = [agentList(:).location]';
agentSummary.pInteract = [agentList(:).pInteract]';
agentSummary.pChoose = [agentList(:).pChoose]';
agentSummary.pRandomLearn = [agentList(:).pRandomLearn]';
agentSummary.countRandomLearn = [agentList(:).countRandomLearn]';
agentSummary.numBestLocation = [agentList(:).numBestLocation]';
agentSummary.numBestPortfolio = [agentList(:).numBestPortfolio]';
agentSummary.numRandomLocation = [agentList(:).numRandomLocation]';
agentSummary.numRandomPortfolio = [agentList(:).numRandomPortfolio]';
agentSummary.numPeriodsEvaluate = [agentList(:).numPeriodsEvaluate]';
agentSummary.numPeriodsMemory = [agentList(:).numPeriodsMemory]';
agentSummary.discountRate = [agentList(:).discountRate]';
agentSummary.rValue = [agentList(:).rValue]';
agentSummary.homeValue = arrayfun(@(a) firstOrNaN(a.homeValue), agentList(:));   %(Step 10) worth of being fully at home, per quarter
agentSummary.bList = [agentList(:).bList]';
agentSummary.TOD = [agentList(:).TOD]';
agentSummary.trapped = [agentList(:).trapped]';
agentSummary.motherID = [agentList(:).motherID]';   %(7 Dec 2026) parents (NaN: none, or parentSchoolSupport off)
agentSummary.fatherID = [agentList(:).fatherID]';
agentSummary.paidForChildren = [agentList(:).paidForChildren]';   %school costs paid for its children
agentSummary.schoolPaidByParents = [agentList(:).schoolPaidByParents]';   %school costs its parents paid for it

tempCurrentPortfolio = cell(length(agentList),1);
tempFirstPortfolio = cell(length(agentList),1);
tempPortfolioHistory = cell(length(agentList),1);
tempAspirationHistory = cell(length(agentList),1);
tempBackCastProportion = cell(length(agentList),1);
tempWealthHistory = cell(length(agentList),1);
tempIncomeHistory = cell(length(agentList),1);
tempNetwork = cell(length(agentList),1);
tempMove = cell(length(agentList),1);
tempAccess = cell(length(agentList),1);
tempConsideredHistory = cell(length(agentList),1);
tempTraining = cell(length(agentList),1);
tempExperience = cell(length(agentList),1);
tempDiploma = cell(length(agentList),1);
tempOptionLog = cell(length(agentList),1);
tempDecisionLog = cell(length(agentList),1);
tempMoveLog = cell(length(agentList),1);

for indexI = 1:length(agentList)
    tempCurrentPortfolio{indexI} = agentList(indexI).currentPortfolio;
    tempFirstPortfolio{indexI} = agentList(indexI).firstPortfolio;
    tempPortfolioHistory{indexI} = agentList(indexI).agentPortfolioHistory;
    tempAspirationHistory{indexI} = agentList(indexI).agentAspirationHistory;
    tempBackCastProportion{indexI} = agentList(indexI).backCastProportion;
    tempConsideredHistory{indexI} = agentList(indexI).consideredHistory;
    tempTraining{indexI} = agentList(indexI).training;
    tempExperience{indexI} = agentList(indexI).experience;
    tempWealthHistory{indexI} = agentList(indexI).wealthHistory;
    tempIncomeHistory{indexI} = agentList(indexI).incomeHistory;
    tempDiploma{indexI} = agentList(indexI).diploma;
    tempOptionLog{indexI} = agentList(indexI).optionLog;   %(Step 12)
    tempDecisionLog{indexI} = agentList(indexI).decisionLog;   %(measurement; logDecisions)
    tempMoveLog{indexI} = agentList(indexI).moveLog;   %(measurement; logMoves)
    try
    tempNetwork{indexI} = [agentList(indexI).network(:).id];
    catch
        f=1;
    end
    tempMove{indexI} = [agentList(indexI).moveHistory];
    tempAccess{indexI} = [agentList(indexI).accessCodesPaid];
end
agentSummary.currentPortfolio = tempCurrentPortfolio;
agentSummary.firstPortfolio = tempFirstPortfolio;
agentSummary.portfolioHistory = tempPortfolioHistory;
agentSummary.aspirationHistory = tempAspirationHistory;
agentSummary.consideredHistory = tempConsideredHistory;
agentSummary.backCastProportion = tempBackCastProportion;
agentSummary.network = tempNetwork;
agentSummary.moveHistory = tempMove;
agentSummary.accessCodes = tempAccess;
agentSummary.training = tempTraining;
agentSummary.experience = tempExperience;
agentSummary.wealthHistory = tempWealthHistory;
agentSummary.incomeHistory = tempIncomeHistory;
agentSummary.diploma = tempDiploma;
agentSummary.optionLog = tempOptionLog;   %(Step 12, measurement)
agentSummary.decisionLog = tempDecisionLog;   %(measurement; logDecisions)
agentSummary.moveLog = tempMoveLog;   %(measurement; logMoves)

outputs.agentSummary = agentSummary;

for indexI = length(agentList):-1:1
    delete(agentList(indexI));
end
clear agentList;
clear mapVariables;
clear utilityVariables;
clear *Parameters;
%pack;

fprintf([runName '- completed.\n']);

toc;
end

function v = firstOrNaN(x)
%firstOrNaN  x, or NaN when x is empty (agents created before a field existed)
if isempty(x), v = NaN; else, v = x(1); end
end
