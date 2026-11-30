function tests = testStep9
%testStep9  Step 9 options: children hold no livelihood (F9, childrenInert)
%   and place attachment that always rewards attachment (M5).
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
tc.TestData.oldDir = cd(repo);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

function testAttachmentDefaultIsUnchanged(tc)
mp = struct();
verifyEqual(tc, scaleByAttachment(-10, 1.5, mp), -15);
verifyEqual(tc, scaleByAttachment(10, 1.5, mp), 15);
end

function testAttachmentAdditiveRewardsAttachment(tc)
mp = struct('placeAttachmentAdditive', 1);
verifyEqual(tc, scaleByAttachment(10, 1.5, mp), 15);     % same as before for positive values
verifyEqual(tc, scaleByAttachment(-10, 1.5, mp), -5);    % attached: less negative (was -15)
verifyEqual(tc, scaleByAttachment(-10, 0.5, mp), -15);   % less attached: more negative
verifyEqual(tc, scaleByAttachment(-Inf, 1.5, mp), -Inf);
end

function testChildrenStartWithNothing(tc)
w = makeToyWorld('toyB', 2, {'modelParameters.childrenInert', 1});
ages = arrayfun(@(a) a.age, w.agentList(w.aliveList));
held = arrayfun(@(a) any(a.currentPortfolio), w.agentList(w.aliveList));
verifyTrue(tc, any(ages < w.modelParameters.ageDecision), 'no children in this world');
verifyFalse(tc, any(held(ages < w.modelParameters.ageDecision)));
verifyTrue(tc, mean(held(ages >= w.modelParameters.ageDecision)) > 0.9);
end

function testChildrenHoldNothingInARun(tc)
rng(5, 'twister');
out = midasMainLoop(toyConfig('toyB', {'modelParameters.numCycles', 3; 'modelParameters.numAgents', 60; ...
    'modelParameters.childrenInert', 1; 'modelParameters.listTimeStepYN', 0}), 'children inert');
for k = {'I1', 'I2', 'I3', 'I5', 'I6', 'I8', 'I9', 'I10'}
    if isfield(out.checks, k{1})
        verifyEqual(tc, sum(out.checks.(k{1}), 'omitnan'), 0, k{1});
    end
end
end
