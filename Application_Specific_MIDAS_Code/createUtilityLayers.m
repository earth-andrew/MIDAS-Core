function [ utilityLayerFunctions, utilityHistory, utilityAccessCosts, utilityTimeConstraints, utilityDuration, utilityAccessCodesMat, utilityPrereqs, utilityBaseLayers, utilityForms, incomeForms, nExpected, hardSlotCountYN ] = createUtilityLayers(locations, modelParameters, demographicVariables )
%createUtilityLayers defines the different income/utility layers (and the
%functions that generate them)

%utility layers are described in this model by:
% 
% i) a function used to generate a utility value, utilityLayerFunctions
% ii) a set of particular codes corresponding to access requirements to use 
% this layer, utilityAccessCodesMat
% iii) a vector of costs associated with each of those codes,
% utilityAccessCosts, and
% iv) a time constraint explaining the fraction of an agent's time consumed 
% by accessing that particular layer, utilityTimeConstraints

% additionally, the estimation of utility is likely to require in most
% applications:
%
% v) a 'base' trajectory for each utility layer over time, that is modified
% by the utility function, utilityBaseLayers
% vi) a stored value of the realized utility value at each point in time
% and space, utilityHistory
% vii) a relationship matrix describing which layers must previously have
% been accessed in order to access a layer, utilityPrereqs
% viii) an identification of the expected occupancy of the layer for which
% utility levels are defined, nExpected
% ix) a flag for whether the expected number can be exceeded or not,
% hardSlotCountYN
% x) a flag differentiating the form of utility generated (against which
% agents may have heterogeneous preferences), utilityForm
% xi) a binary version of the above identifying income as a utility form
% xii) A selectable logical array indicating which utility layers can be
% selected by agent in time t (e.g. whether agents have met pre-reqs and
% sufficient funds)

%all of these variables are generated here.

%other things to port in or define:
%noise = modelParameters.utility_noise;
%iReturn = modelParameters.utility_iReturn;
%iDiscount = modelParameters.utility_iDiscount;
%iYears = modelParameters.utility_iYears;
%utility_layers = table2array(orderedTable(:,2:end));
%numLocations = size(utility_layers,1);
%utility_levels = 1;
%utility_layers(:,modelParameters.educationLayer:modelParameters.educationLayer+2) = zeros(numLocations,utility_levels); %Add additional income layers for education * utility_levels

mean_utility_by_layer = [10; ... %unskilled 1
    20; ... %unskilled 2
    30; ... %skilled
    10; ... %ag 1
    20; ... %ag 2
    0; ... %school
];

%%%%%%%%%%%%%%%%%%%%%%%
%%utilityLayerFunctions
%%%%%%%%%%%%%%%%%%%%%%%
%in the sample below, individual layer functions are defined as anonymous functions
%of x, y, t (timestep), and n (number of agents occupying the layer).  any
%additional arguments can be fed by varargin.  the key constraint of the
%anonymous function is that whatever is input must be executable in a
%single line of code - if the structure for the layer is more complicated,
%one must either export some of the calculation to an intermediate variable
%that can be fed to a single-line version of the layer function OR revisit
%this anonymous function structure.

utilityLayerFunctions = [];
for indexI = 1:(size(mean_utility_by_layer,1)) 
    %(Step 6, M10) uncrowded (n_actual <= m nExpected) pays base exactly; was
    %max(1, ...), which paid base * mN / (k + mN); capacity 0 pays 0, not NaN
    utilityLayerFunctions{indexI,1} = @(k,m,nExpected,n_actual, base) (m * nExpected > 0) * base * (m * nExpected) / max(eps, max(0, n_actual - m * nExpected) * k + m * nExpected);   %some income layer - base layer input times density-dependent extinction
end

%%%%%%%%%%%%%%%%%%%%%%%
%%utilityHistory
%%%%%%%%%%%%%%%%%%%%%%%
leadTime = modelParameters.spinupTime;
timeSteps = modelParameters.numCycles * modelParameters.cycleLength; 
utilityHistory = zeros(height(locations),height(utilityLayerFunctions),timeSteps+leadTime);

%%%%%%%%%%%%%%%%%%%%%%%
%%utilityBaseLayers
%%%%%%%%%%%%%%%%%%%%%%%

%utilityBaseLayers has dimensions of (location, activity, time)

localOnly = [0; ... %unskilled 1
    0; ... %unskilled 2
    0; ... %skilled
    1; ... %ag 1
    1; ... %ag 2
    0; ... %school
];

timeQs =[0.5 0.5 0.5 0.5; ... %unskilled 1
    0.49 0.49 0.49 0.49; ... %unskilled 2
    0.5 0.5 0.5 0.5; ... %skilled (initially 0.75)
    0.0 0.5 0.5 0; ... %ag 1 
    0.0 0.49 0.49 0; ... %ag 2 (initially 0.1)
    0.49 0.49 0.49 0.49; ... %school
];

incomeQs =[1 1 1 1; ... %unskilled 1
    1 1 1 1; ... %unskilled 2
    1 1 1 1; ... %skilled
    0 0 0 1; ... %ag 1 %Initial 0 0 0 1
    0 0 0 1; ... %ag 2 %Initial 0 0 0 1
    0 0 0 0];  %school
%(2 Dec 2026) farm income paid in 1 (Q4, default), 2 (Q2 and Q4) or all 4
%quarters, the year's total unchanged (quarterShare below normalises)
if isfield(modelParameters, 'farmPayoutQuarters') && ~isempty(modelParameters.farmPayoutQuarters)
    switch modelParameters.farmPayoutQuarters
        case 1, incomeQs(4:5, :) = repmat([0 0 0 1], 2, 1);
        case 2, incomeQs(4:5, :) = repmat([0 1 0 1], 2, 1);
        case 4, incomeQs(4:5, :) = 1;
        otherwise, error('createUtilityLayers:farmPayoutQuarters', 'farmPayoutQuarters must be 1, 2 or 4');
    end
end

% N x 2 Matrix specifying the [minimum, maximum] number of cycles that each layer entails
utilityDuration = [4 inf; %unskilled 1
    8 inf; %unskilled 2
    12 inf; %skilled
    8 inf; %ag 1
    16 inf; %ag 2
    modelParameters.schoolLength modelParameters.schoolLength; %school
    ];

quarterShare = incomeQs ./ (sum(incomeQs,2));
quarterShare(isnan(quarterShare)) = 0;
quarterShare = (mean_utility_by_layer * ones(1,4)) .* quarterShare;

utilityBaseLayers = ones(size(locations,1),size(utilityLayerFunctions,1),timeSteps);

%(Step 2, toy worlds) optional income scale per location and livelihood,
%numLocations x numLayers, e.g. higher wages in cities and higher farm
%incomes in rural places. Default: the same everywhere.
locationLayerScale = ones(size(utilityBaseLayers,1), size(utilityBaseLayers,2));
if isfield(modelParameters, 'locationLayerScale') && ~isempty(modelParameters.locationLayerScale)
    if ~isequal(size(modelParameters.locationLayerScale), size(locationLayerScale))
        error('createUtilityLayers:scaleSize', 'locationLayerScale must be %d x %d (locations x livelihoods)', size(locationLayerScale, 1), size(locationLayerScale, 2));
    end
    locationLayerScale = modelParameters.locationLayerScale;
end

for indexI = 1:size(utilityBaseLayers,1)
    for indexJ = 1:size(utilityBaseLayers,2)
        temp_2 = zeros(size(utilityBaseLayers,3),1);
        for indexM = 1:modelParameters.cycleLength:size(utilityBaseLayers,3)
            temp_2(indexM:indexM + modelParameters.cycleLength - 1) = utilityBaseLayers(indexI,indexJ,indexM) * locationLayerScale(indexI,indexJ) * quarterShare(indexJ,:);
        end
        utilityBaseLayers(indexI,indexJ,:) = temp_2;
    end
end

%now add some lead time for agents to learn before time actually starts
%moving
utilityBaseLayers(:,:,leadTime+1:leadTime+timeSteps) = utilityBaseLayers;
for indexI = leadTime:-1:1
   utilityBaseLayers(:,:,indexI) = utilityBaseLayers(:,:,indexI+modelParameters.cycleLength); 
end

%%%%%%%
%if this is a 'shock' experiment, add the shock (however it's defined)
%(Step 13) which nation, which quarters and how hard are settings now:
%shockNation (AdminUnit1 id, default 1), shockSteps (model time steps,
%default 41:52) and shockFactor (earnings multiplied by this, default 0.1).
%The defaults reproduce the original experiments exactly.
shockNation = 1;
if isfield(modelParameters, 'shockNation'), shockNation = modelParameters.shockNation; end
shockSteps = 41:52;
if isfield(modelParameters, 'shockSteps'), shockSteps = modelParameters.shockSteps; end
shockSteps = shockSteps(shockSteps >= 1 & shockSteps <= size(utilityBaseLayers, 3));
shockFactor = 0.1;
if isfield(modelParameters, 'shockFactor'), shockFactor = modelParameters.shockFactor; end
switch modelParameters.shockExperiment

    case 0
        %don't do anything

    case 1
        %agriculture failure (livelihoods 4:5, the farm layers) in one
        %nation for the shock quarters
        shockLocations = locations.AdminUnit1 == shockNation;
        utilityBaseLayers(shockLocations,4:5,shockSteps) = utilityBaseLayers(shockLocations,4:5,shockSteps) * shockFactor;

    case 2
        %income failure in all sectors in one nation for the shock quarters
        shockLocations = locations.AdminUnit1 == shockNation;
        utilityBaseLayers(shockLocations,:,shockSteps) = utilityBaseLayers(shockLocations,:,shockSteps) * shockFactor;

end

%%%%%%%%%%%%%%%%%%%%%%%
%%utilityAccessCosts and utilityAccessCodesMat
%%%%%%%%%%%%%%%%%%%%%%%
%define the cost of access for utility layers ... payments may provide
%access to different locations (i.e., a license within a state or country)
%or to different layers (i.e., training and certification in related
%fields, or capital investment in related tools, etc.)  

%utilityAccessCosts Dimensions: n x 2, where n is the number of different costs, and the 2
%columns are for the ID and the value

%utilityAccessCodesMat Dimensions: n x m x k, where n is the number of different costs, m is the
%number of different utility layers, and k is the number of locations

%estimate costs for access, such that the expected ROI is i +/- noise, given discount
%rate j, assuming average value over time from incomeMean and estimating
%marginal increase moving from one quartile to the next.  for assets, these
%values are place-specific.  for qualifications, average the costs over the
%appropriate domain

%in this particular example, farming and school cost money to buy into, AND
%are place specific.  Thus, there is a unique access code for each of
%these, for each place

utilityAccessCosts = [];

%(4 Dec 2026) educationCost may be one value for every place or one per
%place (e.g. school fees waived in some places)
educationCost = modelParameters.educationCost(:);
if numel(educationCost) == 1, educationCost = repmat(educationCost, size(locations,1), 1); end
if numel(educationCost) ~= size(locations,1)
    error('createUtilityLayers:educationCost', 'educationCost must be one value or one per place (%d)', size(locations,1));
end

for indexK = 1:size(locations,1)

    utilityAccessCosts = [utilityAccessCosts; ...
        (indexK - 1)*3 + 1 modelParameters.smallFarmCost; %cost of buying small farm %original 1000
        (indexK - 1)*3 + 2 modelParameters.largeFarmCost; %cost of growing to a large farm %original 4000
        (indexK - 1)*3 + 3 educationCost(indexK); %cost of going to school %original 5000
        ];
end

utilityAccessCodesMat = zeros(size(utilityAccessCosts,1), size(mean_utility_by_layer,1), size(locations,1));

for indexK = 1:size(locations,1)
    utilityAccessCodesMat((indexK - 1) * 3 + 1,4,indexK) = 1;
    utilityAccessCodesMat((indexK - 1) * 3 + 2,5,indexK) = 1;
    utilityAccessCodesMat((indexK - 1) * 3 + 3,6,indexK) = 1;

end

%%%%%%%%%%%%%%%%%
%nExpected
%%%%%%%%%%%%%%%%%
%in some way, estimate the number of agents you expect to be occupying a
%particular slot, as well as whether there are a fixed number of slots
%(i.e., jobs) or not (i.e., free entry to that layer).  By default these
%are all set to 0

locationProb = demographicVariables.locationLikelihood;
locationProb(2:end) = locationProb(2:end) - locationProb(1:end-1);
numAgentsModel = locationProb * modelParameters.numAgents;

%utility_layers_prop gives the proportion of agents who would occupy each
%layer, so this one is a simple multiplication.  first 15 of 30 layers are
%'jobs' with fixed slots available, last 15 of 30 are small enterprises
%without fixed slots

nExpected =  zeros(size(locations,1),size(mean_utility_by_layer,1));

%let initial occupation be about 40% in unskilled 1, 15% in unskilled 2,
%and 5% in skilled; 40% in ag 1, 20% in ag 2, and 10% in school.
%(Step 6) the shares can be set with modelParameters.capacityShare: one
%row of 6 shares, or one row per location
capacityShare = [0.4 0.15 0.05 0.4 0.2 0.1];
if isfield(modelParameters, 'capacityShare') && ~isempty(modelParameters.capacityShare)
    capacityShare = modelParameters.capacityShare;
end
if size(capacityShare, 1) == 1
    capacityShare = repmat(capacityShare, size(locations,1), 1);
end
nExpected = floor(numAgentsModel(:) .* capacityShare);

hardSlotCountYN = false(size(nExpected));
hardSlotCountYN(:,3) = true;  %skilled labor opportunities represent fixed job opportunities
hardSlotCountYN(:,6) = true;  %schools have fixed numbers of seats available

%utility layers may be income, use value, etc.  identify what form of
%utility it is, so that they get added and weighted appropriately in
%calculation.  BY DEFAULT, '1' is income.  THE NUMBER IN UTILITY FORMS
%CORRESPONDS WITH THE ELEMENT IN THE AGENT'S B LIST.
utilityForms = zeros(length(utilityLayerFunctions),1);

%Utility form values correspond to the list of utility coefficients in
%agent utility functions (i.e., numbered 1 to n) ... in null case, all are
%income (same coefficient)
utilityForms(1:length(utilityLayerFunctions)) = 1;

%Income form is either 0 or 1 (with 1 meaning income)
incomeForms = utilityForms == 1;


%utilityTimeConstraints: n x (k+1) where n is number of layers and k number of periods in cycle
% specify the fraction of time for each period in a cycle that a layer
%consumes (this example using a year with 4 periods)
%utilityTimeConstraints = ...
%    [1 0.5 0.25 0.25 0.5; %accessing layer 1 is a 25% FTE commitment
%    2 0.5 0.25 0.25 0.5; %accessing layer 2 is a 50% FTE commitment
%    3 0.5 0.75 0.75 0]; %accessing layer 3 is a 50% FTE commitment

utilityTimeConstraints = [];
for indexI = 1:size(timeQs,1)
    utilityTimeConstraints = [utilityTimeConstraints; timeQs(indexI,:)];
end
utilityTimeConstraints = [(1:size(utilityTimeConstraints,1))' utilityTimeConstraints];

%define linkages between layers (such as where different layers represent
%progressive investment in a particular line of utility (e.g., farmland)
utilityPrereqs = zeros(size(utilityTimeConstraints,1));

%for now, no prereqs, but can apply the below code if we want to link 1st
%through 5th (for example) layers in farming, livestock, etc., to capture
%the idea of simply growing the enterprise

%let the 2nd Quartile require the 1st, the 3rd require 2nd and 1st, and 4th
%require 1st, 2nd, and 3rd for every layer source
% for indexI = 4:4:size(utilityTimeConstraints,1)
%    utilityPrereqs(indexI, indexI-3:indexI-1) = 1; 
%    utilityPrereqs(indexI-1, indexI-3:indexI-2) = 1; 
%    utilityPrereqs(indexI-2, indexI-3) = 1; 
% end

%in the form utilityPrereqs('this layer' , 'requires this layer') = type,
%where type 1 = STACK (held alongside: growing the same enterprise) and
%type 2 = COMPLETE (completed first, then may be dropped). See prereqLinks.
utilityPrereqs(2, 1) = 2; %unskilled 2 requires completing unskilled 1 (a different job)
utilityPrereqs(5, 4) = 1; %ag 2 stacks on ag 1 (more land, more assets)
utilityPrereqs(3, 6) = 2; %skilled labor requires completing school



%each layer 'requires' itself
utilityPrereqs = utilityPrereqs + eye(size(utilityTimeConstraints,1));
utilityPrereqs = sparse(utilityPrereqs);


%%% OTHER EXAMPLE CODE BELOW HERE
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%


%%CODE HERE UPDATES utilityBaseLayers TO SPECIFIC BENCHMARK EXPERIMENTS

switch modelParameters.runID

    case 'D_Dev'

        utilityBaseLayers(locations.AdminUnit1 == 1,:,:) = utilityBaseLayers(locations.AdminUnit1 == 1,:,:) * 1.5;
        utilityBaseLayers(locations.AdminUnit1 == 2,:,:) = utilityBaseLayers(locations.AdminUnit1 == 2,:,:) * 0.5;

    case 'HUB1'
        
        hub_location = randperm(size(utilityBaseLayers,1),1);
        utilityBaseLayers(hub_location,:,:) = utilityBaseLayers(hub_location,:,:) * 2.5;

    case 'HUB4'
        
        hub_location = randperm(size(utilityBaseLayers,1),4);
        utilityBaseLayers(hub_location,:,:) = utilityBaseLayers(hub_location,:,:) * 2.5;

    case 'HUB4_CA'
        
        hub_location = randperm(size(utilityBaseLayers,1),4);
        utilityBaseLayers(hub_location,:,:) = utilityBaseLayers(hub_location,:,:) * 2.5;
    
    case 'VRC'
        
        hub_location = randperm(size(utilityBaseLayers,1),4);
        utilityBaseLayers(hub_location,:,:) = utilityBaseLayers(hub_location,:,:) * 2.5;

    case 'VRC_CA'
        
        hub_location = randperm(size(utilityBaseLayers,1),4);
        utilityBaseLayers(hub_location,:,:) = utilityBaseLayers(hub_location,:,:) * 2.5;

    case 'VE'
        
        hub_location = randperm(size(utilityBaseLayers,1),4);
        utilityBaseLayers(hub_location,:,:) = utilityBaseLayers(hub_location,:,:) * 2.5;
end