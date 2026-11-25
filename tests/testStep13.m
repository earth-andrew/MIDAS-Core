function tests = testStep13
%testStep13  Step 13: shock settings (shockNation, shockSteps, shockFactor).
%   The defaults reproduce the original shock; each setting moves the shock
%   where it says.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
addpath(fullfile(repo, 'tests'));
tc.TestData.oldDir = cd(repo);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

function [ub, nation] = layersFor(overrides)
base = {'modelParameters.numCycles', 15; 'modelParameters.numAgents', 40};
w = makeToyWorld('toyB', 3, [base; overrides]);
ub = w.utilityVariables.utilityBaseLayers;
nation = w.mapVariables.locations.AdminUnit1;
end

function testDefaultFarmShock(tc)
[u0, n] = layersFor({'modelParameters.shockExperiment', 0});
u1 = layersFor({'modelParameters.shockExperiment', 1});
in1 = n == 1;
verifyEqual(tc, u1(in1, 4:5, 41:52), u0(in1, 4:5, 41:52) * 0.1, 'AbsTol', 1e-12);
verifyEqual(tc, u1(~in1, :, :), u0(~in1, :, :));
verifyEqual(tc, u1(:, 1:3, :), u0(:, 1:3, :));
verifyEqual(tc, u1(:, :, [1:40 53:end]), u0(:, :, [1:40 53:end]));
end

function testOtherNationStepsAndFactor(tc)
[u0, n] = layersFor({'modelParameters.shockExperiment', 0});
nations = unique(n);
other = nations(end);
u2 = layersFor({'modelParameters.shockExperiment', 2; 'modelParameters.shockNation', other; ...
    'modelParameters.shockSteps', 30:33; 'modelParameters.shockFactor', 0.5});
hit = n == other;
verifyEqual(tc, u2(hit, :, 30:33), u0(hit, :, 30:33) * 0.5, 'AbsTol', 1e-12);
verifyEqual(tc, u2(~hit, :, :), u0(~hit, :, :));
verifyEqual(tc, u2(:, :, [1:29 34:end]), u0(:, :, [1:29 34:end]));
end
