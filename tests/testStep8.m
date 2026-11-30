function tests = testStep8
%testStep8  Step 8: demography input (F18-F20). A synthetic population file
%   (Toy D) for 4 regions, rows deliberately out of matrixID order.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
% region | male share | ages:  1 70% even;  2 50% all 20-24;
%                              3 30% even;  4 men all 0-4, women all 60-64
f = [tempname '.csv'];
fid = fopen(f, 'w');
fprintf(fid, 'ADM2_PCODE,male0_4,male20_24,male60_64,female0_4,female20_24,female60_64\n');
fprintf(fid, 'C,3,3,3,7,7,7\n');
fprintf(fid, 'A,7,7,7,3,3,3\n');
fprintf(fid, 'D,10,0,0,0,0,10\n');
fprintf(fid, 'B,0,10,0,0,10,0\n');
fclose(fid);
locations = table({'A'; 'B'; 'C'; 'D'}, (1:4)', 'VariableNames', {'source_ADM2_PCODE', 'matrixID'});
mp = struct('popFile', f, 'survivalFile', [], 'fertilityFile', [], 'agePreferencesFile', [], 'randDeath', 50, 'randBirth', 10);
[tc.TestData.locLik, tc.TestData.genderLik, tc.TestData.ageLik, ~, ~, ~, tc.TestData.agePoints] = buildDemography(mp, locations);
delete(f);
end

function testGenderLikelihoodByRegion(tc)
verifyEqual(tc, tc.TestData.genderLik(:)', [0.7 0.5 0.3 0.5], 'AbsTol', 1e-12);
end

function testAgeProfilesByRegionAndSex(tc)
a = tc.TestData.ageLik;
verifyEqual(tc, tc.TestData.agePoints, [5 25 65]);   % bin X_Y holds ages up to Y + 1
verifyEqual(tc, a(1, :, 1), [1 2 3] / 3, 'AbsTol', 1e-12);
verifyEqual(tc, a(2, :, 1), [0 1 1], 'AbsTol', 1e-12);
verifyEqual(tc, a(2, :, 2), [0 1 1], 'AbsTol', 1e-12);
verifyEqual(tc, a(4, :, 1), [1 1 1], 'AbsTol', 1e-12);   % men all 0-4
verifyEqual(tc, a(4, :, 2), [0 0 1], 'AbsTol', 1e-12);   % women all 60-64
end

function testLocationLikelihoodFollowsPopulation(tc)
% totals A 30, B 20, C 30, D 20 of 100
verifyEqual(tc, tc.TestData.locLik(:)', cumsum([30 20 30 20]) / 100, 'AbsTol', 1e-12);
end
