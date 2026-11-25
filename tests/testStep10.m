function tests = testStep10
%testStep10  Step 10: place attachment, exposure model (updateAttachment,
%   attachmentRates, homeValue, placeTieShares). One attachment stock per
%   place, one update for every source of exposure, valued as a home value
%   per quarter.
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

function mp = params(halfYears, forgetYears, w)
mp = struct('placeAttachmentFlag', 1, 'placeAttachmentModel', 'exposure', ...
    'attachHalfLifeYears', halfYears, 'forgetHalfLifeYears', forgetYears, ...
    'socialAttachmentWeight', w, 'cycleLength', 4);
end

function ag = agentAt(place, numPlaces, A)
ag = struct('matrixLocation', place, 'currentPlaceAttachment', A(:), ...
    'attachmentStarted', true, 'homeValue', 2);
if isempty(A), ag.currentPlaceAttachment = zeros(numPlaces, 1); end
end

function ag = run(ag, mp, quarters, share)
for t = 1:quarters
    ag = updateAttachment(ag, share, mp);
end
end

function testHalfLifeOfGrowth(tc)
% living somewhere from no attachment, without forgetting: half attached
% after attachHalfLifeYears
mp = params(5, Inf, 0);
ag = run(agentAt(1, 3, []), mp, 20, []);
verifyEqual(tc, ag.currentPlaceAttachment(1), 0.5, 'AbsTol', 1e-12);
verifyEqual(tc, ag.currentPlaceAttachment(2:3), [0; 0]);
end

function testHalfLifeOfForgetting(tc)
% away from a place, attachment halves every forgetHalfLifeYears
mp = params(5, 20, 0);
ag = run(agentAt(2, 3, [0.8 0 0]), mp, 80, []);
verifyEqual(tc, ag.currentPlaceAttachment(1), 0.4, 'AbsTol', 1e-12);
end

function testSettlesAtEquilibrium(tc)
mp = params(5, 20, 0);
[g, d] = attachmentRates(mp);
ag = run(agentAt(1, 2, []), mp, 2000, []);
verifyEqual(tc, ag.currentPlaceAttachment(1), g / (g + d), 'AbsTol', 1e-9);
end

function testStartsAtOwnPlace(tc)
% first call: attachment 1 at the agent's place, 0 elsewhere, then one update
mp = params(5, 20, 0);
[~, d] = attachmentRates(mp);
ag = agentAt(3, 4, zeros(4, 1));
ag.attachmentStarted = false;
ag.currentPlaceAttachment = 0.5 * ones(4, 1);    % the legacy start, overwritten
ag = updateAttachment(ag, [], mp);
verifyEqual(tc, ag.currentPlaceAttachment, [0; 0; 1 - d; 0], 'AbsTol', 1e-12);
end

function testSocialWeightZeroChangesNothing(tc)
share = [0; 1; 0];
a0 = run(agentAt(1, 3, []), params(5, 20, 0), 40, []);
a1 = run(agentAt(1, 3, []), params(5, 20, 0), 40, share);
verifyEqual(tc, a1.currentPlaceAttachment, a0.currentPlaceAttachment);
end

function testSocialWeightOneMatchesLivingThere(tc)
% w_s = 1 and all ties at place 2: attachment to place 2 grows exactly as
% it would for an agent living at place 2 with no ties
viaTies = run(agentAt(1, 3, []), params(5, 20, 1), 40, [0; 1; 0]);
living = run(agentAt(2, 3, []), params(5, 20, 0), 40, []);
verifyEqual(tc, viaTies.currentPlaceAttachment(2), living.currentPlaceAttachment(2), 'AbsTol', 1e-12);
end

function testIndependentOfNumberOfPlaces(tc)
small = run(agentAt(1, 3, []), params(5, 20, 0), 30, []);
large = run(agentAt(1, 30, []), params(5, 20, 0), 30, []);
verifyEqual(tc, large.currentPlaceAttachment(1), small.currentPlaceAttachment(1));
verifyEqual(tc, homeValue(large, 1, 4, params(5, 20, 0)), homeValue(small, 1, 4, params(5, 20, 0)));
end

function testHomeValue(tc)
ag = agentAt(1, 2, [0.5 0.25]);
mp = params(5, 20, 0);
verifyEqual(tc, homeValue(ag, 1, 3, mp), [1; 1; 1]);       % h = 2, A = 0.5
verifyEqual(tc, homeValue(ag, 2, 2, mp), [0.5; 0.5]);
mp.placeAttachmentFlag = 0;
verifyEqual(tc, homeValue(ag, 1, 3, mp), zeros(3, 1));     % off: nothing
mp.placeAttachmentFlag = 1; mp.placeAttachmentModel = 'legacy';
verifyEqual(tc, homeValue(ag, 1, 3, mp), zeros(3, 1));     % legacy: the multiplier instead
end

function testTieShares(tc)
% agents 1-3 at places 1, 2, 2; agent 1 tied to 2 (strength 1) and 3 (0.5);
% agent 3 has no ties
W = sparse([1 2 1 3], [2 1 3 1], [1 1 0.5 0.5], 4, 4);
W(3, 1) = 0;
s = placeTieShares(W, [1 2 3], [1 2 2], 2);
verifyEqual(tc, s(1, :), [0 1], 'AbsTol', 1e-12);
verifyEqual(tc, s(2, :), [1 0], 'AbsTol', 1e-12);
verifyEqual(tc, s(3, :), [0 0]);
end

function testZeroHomeValueRunMatchesAttachmentOff(tc)
% attachment on with h = 0 has no effect: same world and seed as attachment off
base = {'modelParameters.numCycles', 4; 'modelParameters.numAgents', 80; 'modelParameters.listTimeStepYN', 0};
rng(7, 'twister'); o0 = midasMainLoop(toyConfig('toyB', [base; {'modelParameters.placeAttachmentFlag', 0}]), 'PA off');
rng(7, 'twister'); o1 = midasMainLoop(toyConfig('toyB', [base; {'modelParameters.placeAttachmentFlag', 1; 'agentParameters.homeValueMean', 0}]), 'PA on, h 0');
verifyEqual(tc, o1.migrations, o0.migrations);
verifyEqual(tc, o1.averageWealth, o0.averageWealth);
end

function testHomeValueRunHoldsRules(tc)
% a strong home value: the run completes, the rule checks hold, attachment
% to where agents live is recorded, and people move no more than without it
base = {'modelParameters.numCycles', 4; 'modelParameters.numAgents', 80; 'modelParameters.listTimeStepYN', 0; 'modelParameters.debugChecks', 1};
rng(7, 'twister'); o0 = midasMainLoop(toyConfig('toyB', [base; {'modelParameters.placeAttachmentFlag', 0}]), 'PA off');
rng(7, 'twister'); o1 = midasMainLoop(toyConfig('toyB', [base; {'modelParameters.placeAttachmentFlag', 1; 'agentParameters.homeValueMean', 20}]), 'PA on, h 20');
for k = 1:10
    nm = sprintf('I%d', k);
    if isfield(o1.checks, nm), verifyEqual(tc, sum(o1.checks.(nm), 'omitnan'), 0, nm); end
end
a = o1.checks.attachHereMean;
verifyTrue(tc, all(a(isfinite(a)) > 0 & a(isfinite(a)) <= 1));
verifyLessThanOrEqual(tc, sum(o1.migrations), sum(o0.migrations));
end
