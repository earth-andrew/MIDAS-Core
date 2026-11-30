function tests = testTimeVarying
%testTimeVarying  Inputs that change over time (30 Nov 2026): linear
%   interpolation between time points, constant outside; region rows
%   overriding 'all'; capacity schedules and layoffs.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
addpath(fullfile(repo, 'tests'));
addpath(repo);
tc.TestData.oldDir = cd(repo);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

function f = csvFile(lines)
f = [tempname '.csv'];
fid = fopen(f, 'w'); fprintf(fid, '%s\n', lines{:}); fclose(fid);
end

function testInterpolationBetweenPointsConstantOutside(tc)
v = interpInTime([2020 2040], [10 30], [2010 2020 2025 2040 2050]);
verifyEqual(tc, v, [10 10 15 30 30], 'AbsTol', 1e-12);
% a step written as two points one quarter apart
v = interpInTime([2030 2030.25], [1 2], [2029.75 2030 2030.25 2031]);
verifyEqual(tc, v, [1 1 2 2], 'AbsTol', 1e-12);
% matrices: time along the last dimension
v = interpInTime([0 1], cat(3, [1 2; 3 4], [3 4; 5 6]), [0 0.5 1]);
verifyEqual(tc, v(:, :, 2), [2 3; 4 5], 'AbsTol', 1e-12);
% one time point: constant, one step
verifyEqual(tc, interpInTime(2020, [7 8], 0:3), [7 8]);
end

function testMortalityByYearAndRegion(tc)
f = csvFile({'Year,Region,MaxAge,Male,Female', '2020,all,0,0.06,0.04', '2020,all,4,0.004,0.004', ...
    '2040,all,0,0.02,0.02', '2040,all,4,0.002,0.002', '2020,B,0,0.10,0.10', '2020,B,4,0.01,0.01'});
locations = table({'A'; 'B'}, (1:2)', 'VariableNames', {'source_ADM2_PCODE', 'matrixID'});
steps = 2020:5:2050;                         % 2020 2025 ... 2050
[pts, s] = readRateTable(f, 'survival', locations, 'ADM2_PCODE', steps);
delete(f);
verifySize(tc, s, [2 numel(pts) 2 numel(steps)]);
at = @(place, sex, t, age) interp1(pts, s(place, :, sex, t), age);
verifyEqual(tc, at(1, 1, 1, 0.5), 1 - 0.06, 'AbsTol', 1e-12);    % A, men, 2020, infants
verifyEqual(tc, at(1, 1, 3, 0.5), 1 - 0.04, 'AbsTol', 1e-12);    % 2030: halfway
verifyEqual(tc, at(1, 1, 7, 0.5), 1 - 0.02, 'AbsTol', 1e-12);    % 2050: held at 2040
verifyEqual(tc, at(1, 2, 3, 2), 1 - 0.003, 'AbsTol', 1e-12);     % women 1-4, 2030
verifyEqual(tc, at(2, 1, 3, 0.5), 1 - 0.10, 'AbsTol', 1e-12);    % B: its own, constant
end

function testConstantTableUnchanged(tc)
f = csvFile({'MinAge,MaxAge,Births', '15,19,73', '20,24,180'});
locations = table({'A'; 'B'}, (1:2)', 'VariableNames', {'source_ADM2_PCODE', 'matrixID'});
[pts, r] = readRateTable(f, 'fertility', locations, 'ADM2_PCODE', 0:0.25:10);
delete(f);
verifySize(tc, r, [2 4]);                          % one step: constant
verifyEqual(tc, interp1(pts, r(2, :), 21), 0.18, 'AbsTol', 1e-12);
end

function testCapacityTable(tc)
f = csvFile({'Year,Region,Livelihood,Share', '0,all,3,0.05', '10,all,3,0.15', '0,B,3,0.30'});
locations = table({'A'; 'B'}, (1:2)', 'VariableNames', {'source_ADM2_PCODE', 'matrixID'});
S = readCapacityTable(f, locations, 'ADM2_PCODE', 0:5:20, 6, {});
delete(f);
verifySize(tc, S, [2 6 5]);
verifyEqual(tc, squeeze(S(1, 3, :))', [0.05 0.10 0.15 0.15 0.15], 'AbsTol', 1e-12);
verifyEqual(tc, squeeze(S(2, 3, :))', 0.30 * ones(1, 5), 'AbsTol', 1e-12);
verifyTrue(tc, all(isnan(S(:, [1 2 4 5 6], :)), 'all'));
cs = struct('expectedWorkingAge', [100; 200], 'baseCapacity', [10 20 30 40 50 60; 1 2 3 4 5 6], ...
    'followsPopulation', true, 'share', S);
N = capacityAt(cs, 2, [100; 400]);                 % B's population doubled
verifyEqual(tc, N(:, 3), [10; 120]);               % share x working age
verifyEqual(tc, N(:, 1), [10; 2]);                 % no share: application's, scaled
end

function testShrinkingSkilledCapacityLaysOff(tc)
% Toy C cities have skilled work; its share falls from 5% to 1% of
% working-age residents in year 4. Holders above capacity are laid off,
% capacity follows the schedule, and the rule checks stay at zero.
f = csvFile({'Year,Livelihood,Share', '0,3,0.05', '3.75,3,0.05', '4,3,0.01'});
base = {'modelParameters.numCycles', 6; 'modelParameters.listTimeStepYN', 0; 'modelParameters.capacityFile', f};
for rule = {'random', 'seniority'}
    rng(2, 'twister');
    o = midasMainLoop(toyConfig('toyC', [base; {'modelParameters.layoffRule', rule{1}}]), ['layoffs ' rule{1}]);
    capSkilled = squeeze(sum(o.capacity(:, 3, :), 1));
    verifyLessThan(tc, capSkilled(end), 0.4 * capSkilled(12), rule{1});
    verifyGreaterThan(tc, sum(o.layoffs(:, 3, :), 'all'), 0, rule{1});
    verifyEqual(tc, sum(o.checks.I8, 'omitnan'), 0, rule{1});
end
delete(f);
end

function testNoNewInputsLeavesRunIdentical(tc)
% capacityFollowsPopulation on without a table, and population that has
% not moved yet, gives the application's capacity at step 1
w = makeToyWorld('toyA', 3, {'modelParameters.capacityFollowsPopulation', 1});
w0 = makeToyWorld('toyA', 3, {});
verifyEqual(tc, w.utilityVariables.nExpected, w0.utilityVariables.nExpected);
verifyFalse(tc, isfield(w0.utilityVariables, 'capacitySchedule'));
end
