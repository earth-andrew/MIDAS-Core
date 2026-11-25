function tests = testStep2f
%testStep2f  The forecast's any-season fallback fills only holes: it never
%   overwrites a value already forecast for another layer, and an unknown
%   value in the sample never blanks one out.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
tc.TestData.oldDir = cd(repo);
tc.TestData.world = makeToyWorld('toyB', 1);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

function testFallbackKeepsOtherLayersForecasts(tc)
% Unskilled 1 pays 10 every quarter and is known in every quarter of the
% memory window except t = 28. Ag 1 pays 50 in Q4 and is known only at
% t = 28, so its other seasons come from the fallback, which samples
% t = 28, where Unskilled 1 is unknown. Whatever order the layers are
% filled in, Unskilled 1's forecast must stay 10 in every period.
w = tc.TestData.world;
w.utilityVariables.utilityHistory(:) = 0;
w.utilityVariables.utilityHistory(1, 1, :) = 10;
w.utilityVariables.utilityHistory(1, 4, 4:4:end) = 50;
agent = makeAgent(w, 1, [1 0 0 0 0 0], 50, []);
agent.numPeriodsMemory = 16;
agent.incomeLayersHistory(:) = false;
agent.incomeLayersHistory(1, 1, 17:35) = true;
agent.incomeLayersHistory(1, 1, 28) = false;
agent.incomeLayersHistory(1, 4, 28) = true;
for s = 1:20
    rng(s, 'twister');
    f = forecastIncome(agent, w.utilityVariables, 1, 36, w.modelParameters);
    verifyFalse(tc, any(isnan(f(:))), sprintf('seed %d: NaN in forecast', s));
    verifyEqual(tc, f(1, :), 10 * ones(1, agent.numPeriodsEvaluate), sprintf('seed %d', s));
end
end
