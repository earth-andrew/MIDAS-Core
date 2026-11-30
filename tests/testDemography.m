function tests = testDemography
%testDemography  Demographic inputs (30 Nov 2026): rates given by age bin
%   apply across the whole bin; starting sex follows each region's share of
%   men; starting ages follow the population file's age structure. Uses the
%   Senegal Admin 2 shape file (Mapping Toolbox) and a synthetic population
%   file with known regional sizes, sex ratios and age pyramid
%   (tests/data/synthetic_pop_senegal.csv). The simulated death and birth
%   rates against the tables are checked over a longer run by the CI job
%   testDemography.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
addpath(fullfile(repo, 'tests'));
tc.TestData.repo = repo;
tc.TestData.oldDir = cd(repo);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

function testAgeBinStepsHoldEachRateAcrossItsBin(tc)
[p, v] = ageBinSteps([0 1 5], [0 4 9], [0.05 0.004 0.001]);
at = @(a) interp1(p, v, a);
verifyEqual(tc, [at(0) at(0.9) at(1) at(3.5) at(4.99) at(5) at(9.9)], [0.05 0.05 0.004 0.004 0.004 0.001 0.001], 'AbsTol', 1e-12);
verifyTrue(tc, isnan(at(10.5)));
end

function testTablesGiveBinRates(tc)
mortFile = [tempname '.csv']; fertFile = [tempname '.csv'];
writeLines(mortFile, {'MaxAge,Male,Female', '0,0.05,0.04', '4,0.004,0.003', '9,0.001,0.001'});
writeLines(fertFile, {'MinAge,MaxAge,Births', '15,19,73', '20,24,180'});
locations = table({'A'; 'B'}, (1:2)', 'VariableNames', {'source_ADM2_PCODE', 'matrixID'});
mp = struct('popFile', [], 'survivalFile', mortFile, 'fertilityFile', fertFile, 'agePreferencesFile', [], 'randDeath', 50, 'randBirth', 10);
[~, ~, ~, surv, fert, ~, ~, ptsS, ptsF] = buildDemography(mp, locations);
delete(mortFile); delete(fertFile);
% survival (annual) of men in place 2 at ages 0.5, 2 and 7: 1 - the bin's rate
verifyEqual(tc, interp1(ptsS, surv(2, :, 1), [0.5 2 7]), 1 - [0.05 0.004 0.001], 'AbsTol', 1e-12);
verifyEqual(tc, interp1(ptsS, surv(1, :, 2), 3), 1 - 0.003, 'AbsTol', 1e-12);
% fertility: 73 per 1000 from age 15, 180 per 1000 at 20-24, none at 25
verifyEqual(tc, interp1(ptsF, fert(1, :), [15 19.9 20 24.9]), [0.073 0.073 0.18 0.18], 'AbsTol', 1e-12);
verifyTrue(tc, isnan(interp1(ptsF, fert(1, :), 25.5)) && isnan(interp1(ptsF, fert(1, :), 14)));
end

function testStartingSexAndAgesFollowThePopulationFile(tc)
repo = tc.TestData.repo;
popFile = fullfile(repo, 'tests', 'data', 'synthetic_pop_senegal.csv');
ov = {'mapParameters.filePath', fullfile(repo, 'Data', 'Senegal Boundary Files Admin 2', 'Admin_2_Senegal.shp');
      'modelParameters.popFile', popFile; 'modelParameters.numAgents', 6000;
      'networkParameters.agentPreAllocation', 12000; 'networkParameters.nonZeroPreAllocation', 120000};
w = makeToyWorld('toyB', 2, ov);
pop = readtable(popFile);
locs = w.mapVariables.locations;
names = pop.Properties.VariableNames;
male = sum(pop{:, startsWith(names, 'male')}, 2); female = sum(pop{:, startsWith(names, 'female')}, 2);
[~, row] = ismember(locs.source_ADM2_PCODE, pop.ADM2_PCODE);
fileShareMen = male(row) ./ (male(row) + female(row));
ag = w.agentList(w.aliveList);
loc = [ag.matrixLocation]'; men = [ag.gender]' == 1; ages = [ag.age]';
% share of men in the regions the file makes 45% and 55% male
low = ismember(loc, locs.matrixID(abs(fileShareMen - 0.45) < 1e-3));
high = ismember(loc, locs.matrixID(abs(fileShareMen - 0.55) < 1e-3));
verifyEqual(tc, mean(men(low)), 0.45, 'AbsTol', 0.03);
verifyEqual(tc, mean(men(high)), 0.55, 'AbsTol', 0.03);
% share of agents aged 0-4 and 0-14 (file: 15.9% and 41.3%)
total = sum(male) + sum(female);
ageCols = @(lo, hi) startsWith(names, {'male', 'female'}) & ~cellfun(@isempty, regexp(names, sprintf('(^|male)(%s)_', strjoin(arrayfun(@(a) sprintf('%02d', a), lo:5:hi, 'UniformOutput', false), '|'))));
share04 = sum(sum(pop{:, ageCols(0, 0)})) / total; share014 = sum(sum(pop{:, ageCols(0, 10)})) / total;
verifyEqual(tc, mean(ages < 5), share04, 'AbsTol', 0.015);
verifyEqual(tc, mean(ages < 15), share014, 'AbsTol', 0.02);
end

function writeLines(f, lines)
fid = fopen(f, 'w'); fprintf(fid, '%s\n', lines{:}); fclose(fid);
end
