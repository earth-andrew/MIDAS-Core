function [locationLikelihood, genderLikelihood, ageLikelihood, survivalRate, fertilityRate, ageDiscountRateFactor, agePointsPopulation, agePointsSurvival, agePointsFertility, agePointsPref] = buildDemography(modelParameters, locations)

%this function can be set up however you like, but is used by MIDAS to
%establish initial distributions of agents and per-period survival in a
%particular way, so that outputs must be structured as follows:

%locationLikelihood is an n x 1 vector providing a cumulative distribution
%scaling from 0 to 1, where n is the number of places in the instance, and
%the interval between element i and the previous element is the likelihood
%of an agent being assigned to place i.  Here, i corresponds to the
%matrixID property of the locations stored in the model map.

%genderLikelihood is an n x 1 vector, in which each element i is the
%likelihood of an agent being MALE in place i

%agePoints is an m x 1 vector of ages at which likelihoods / survival /
%fertility are evaluated.  MIDAS uses interpolation to evaluate ages and survival
%probabilities, so this vector SHOULD include the minimum age (i.e., 0) and
%whatever maximum age you expect in your model.  In most cases, data will
%be in age classes, so agePoints would start with the minimum of the first
%bin and end with the maximum of the last bin.

%ageLikelihood is an n x m_1 x 2 array, where n is the number of places, m_1 is
%the number of points at which age classes are evaluated, and 2 is the
%number of sexes considered by the model (male and female).  Each m-element
%row of ageLikelihood corresponding to place i should be the cumulative
%distribution of ages, for that sex, in place i.

%survivalRate is an n x m_2 x 2 array, where n is the number of places, m_2 is
%the number of points at which age classes are evaluated, and 2 is the
%number of sexes considered by the model (male and female).  Each element
%in survival rate should show the likelihood of ANNUAL (real world years)
%survival of someone that age, sex, and in that location.  MIDAS will
%convert to per-timestep likelihoods

%fertility rate is an n x m_3 array, where n is the number of places, m_3
%is the number of points at which age classes are evaluated.  Each element
%should show the likelihood of a female agent having ONE child.  At present
%MIDAS doesn't worry about multiple births, but also doesn't preclude a
%female agent having a child each timestep, so in practice the number of
%dependents should match the statistical rates well enough

%the following code is specific to a particular input file.

%make locationLikelihood - if there is no data, let the likelihood be
%uniform random
%(30 Nov 2026) the column naming regions in the population file and in
%region-specific rate tables (the map's locations carry it as source_<name>),
%and the year of each model step, for rate tables with a Year column
regionCol = 'ADM2_PCODE';
if isfield(modelParameters, 'regionIDColumn') && ~isempty(modelParameters.regionIDColumn), regionCol = modelParameters.regionIDColumn; end
startYear = 0;
if isfield(modelParameters, 'simulationStartYear') && ~isempty(modelParameters.simulationStartYear), startYear = modelParameters.simulationStartYear; end
stepYears = startYear;
if isfield(modelParameters, 'timeSteps') && isfield(modelParameters, 'cycleLength')
    stepYears = startYear + (0:modelParameters.timeSteps - 1) / modelParameters.cycleLength;
end

if(~isempty(modelParameters.popFile))
    if(ispc)
        popTable = readtable(modelParameters.popFile,'UseExcel',false);
    else
        popTable = readtable(modelParameters.popFile);
    end
    popTable = join(popTable,locations,'LeftKeys',{regionCol},'RightKeys',{['source_' regionCol]});

    %(Step 8, F18-F20) compute every count and profile in the table's own
    %row order, then put each array into map order exactly once with
    %matrixID. (Before: male totals in map order were written back into the
    %table; female rows were indexed by matrixID before being reordered, so
    %they were permuted twice; and the male total was overwritten by the
    %female total, so every region's sex ratio came from its women.)
    names = popTable.Properties.VariableNames;
    maleCols = startsWith(names, 'male');
    femaleCols = startsWith(names, 'female');
    [agePointsPopulation, maleOrder] = sort(binUpperAges(names(maleCols)), 'ascend');
    [~, femaleOrder] = sort(binUpperAges(names(femaleCols)), 'ascend');
    maleCounts = popTable{:, maleCols};
    maleCounts = maleCounts(:, maleOrder);
    femaleCounts = popTable{:, femaleCols};
    femaleCounts = femaleCounts(:, femaleOrder);
    male = sum(maleCounts, 2);
    female = sum(femaleCounts, 2);
    population = male + female;
    ids = popTable.matrixID;
    n = height(locations);
    nAges = numel(agePointsPopulation);

    %cumulative age profiles per region and sex (regions with no one of that
    %sex get an even profile; they draw no agents of it anyway)
    maleProfile = cumsum(maleCounts, 2) ./ max(male, eps);
    femaleProfile = cumsum(femaleCounts, 2) ./ max(female, eps);
    maleProfile(male == 0, :) = repmat((1:nAges) / nAges, sum(male == 0), 1);
    femaleProfile(female == 0, :) = repmat((1:nAges) / nAges, sum(female == 0), 1);

    ageLikelihood = repmat((1:nAges) / nAges, [n 1 2]);
    ageLikelihood(ids, :, 1) = maleProfile;
    ageLikelihood(ids, :, 2) = femaleProfile;

    locationLikelihood = zeros(n, 1);
    locationLikelihood(ids) = population;
    locationLikelihood = cumsum(locationLikelihood / sum(locationLikelihood));

    genderLikelihood = 0.5 * ones(n, 1);     % regions not in the file draw no agents
    genderLikelihood(ids) = male ./ max(population, eps);
else
    locationLikelihood = ones(height(locations),1) / height(locations);
    locationLikelihood = cumsum(locationLikelihood);
    agePointsPopulation = [0 50 100];
    ageLikelihood = ones(height(locations),1) * [0 0.5 1];
    ageLikelihood(:,:,2) = ageLikelihood;
    genderLikelihood = rand(height(locations),1);
end

if(~isempty(modelParameters.survivalFile))
    %(Demography, 30 Nov 2026) annual probability of death by age bin and
    %sex, applied across each bin; optionally by Year (interpolated in time)
    %and Region (see readRateTable)
    [agePointsSurvival, survivalRate] = readRateTable(modelParameters.survivalFile, 'survival', locations, regionCol, stepYears);
else
    agePointsSurvival = agePointsPopulation;
    survivalRate = 1 - rand(height(locations),size(agePointsSurvival,2),2) / modelParameters.randDeath;  %this gives annual likelihood of death up to 2% for all ages, places, and genders
end

if(~isempty(modelParameters.fertilityFile))
    %(Demography, 30 Nov 2026) births per 1000 women a year by age bin,
    %applied across each bin, none outside; optionally by Year and Region
    [agePointsFertility, fertilityRate] = readRateTable(modelParameters.fertilityFile, 'fertility', locations, regionCol, stepYears);
else
    agePointsFertility = [0 10 15 49 100];
    fertilityRate = rand(height(locations),size(agePointsFertility,2)) / modelParameters.randBirth;  %this gives annual likelihood of birth up to 10%
    fertilityRate(:,[1 2 4 5]) = 0; 
end

%any additional age-specific factors ought to be handled here
if(~isempty(modelParameters.agePreferencesFile))
    if(ispc)
        agePrefTable = readtable(modelParameters.agePreferencesFile,'UseExcel',false);
    else
        agePrefTable = readtable(modelParameters.agePreferencesFile);
    end
    agePointsPref = (agePrefTable.MaxAge)';
    
    ageDiscountRateFactor = agePrefTable.discRateAge;
    
else
    agePointsPref = [0 100];
    ageDiscountRateFactor = [1 1];  %no change in discount rate with age
end

function upper = binUpperAges(names)
%binUpperAges  Age-bin column names of the form maleX_Y / femaleX_Y (or
%   maleX): the upper edge of each bin, Y + 1 (X + 1 if there is no _Y)
upper = zeros(1, numel(names));
for k = 1:numel(names)
    ages = regexp(names{k}, '\d+', 'match');
    upper(k) = str2double(ages{end}) + 1;   %(Demography, 30 Nov 2026) a bin X_Y holds whole years X to Y, so ages up to Y + 1 (was Y: agents drawn about a year too young)
end
