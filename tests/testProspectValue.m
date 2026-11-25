function tests = testProspectValue
%testProspectValue  The prospect-theory value function (prospectValue) and
%   the loss curvature option.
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

function testKahnemanTverskyForm(tc)
v = prospectValue([4 0 -4], 0.5, 1, 2);
verifyEqual(tc, v, [2 0 -8], 'AbsTol', 1e-12);
v = prospectValue(-16, 0.5, 0.5, 2.25);
verifyEqual(tc, v, -9, 'AbsTol', 1e-12);
end

function testTiedCurvatureIsTheOldFunctionTimesAlpha(tc)
% the old value: (1/alpha) * sign(x) * |x|^alpha, losses times lambda.
% With beta = alpha, prospectValue is alpha times that, so plans rank the same
rng(1, 'twister');
x = randn(1, 200) * 20;
for alpha = [0.15 0.6 1]
    lambda = 2.418;
    s = sign(x); s(s < 0) = -lambda;
    old = (1 / alpha) * s .* abs(x) .^ alpha;
    verifyEqual(tc, prospectValue(x, alpha, alpha, lambda), alpha * old, 'AbsTol', 1e-9);
end
end

function testLossCurvatureMakesSizeCount(tc)
% at beta = 0.15 a quarter 40 short is barely worse than 5 short; at 0.88 it is ~6x
flat = prospectValue([-5 -40], 0.15, 0.15, 2.418);
kt = prospectValue([-5 -40], 0.15, 0.88, 2.418);
verifyLessThan(tc, flat(2) / flat(1), 1.5);
verifyGreaterThan(tc, kt(2) / kt(1), 6);
end

function testDefaultLossCurvature(tc)
% default 0.88 (Tversky & Kahneman 1992); NaN restores the tie to 1 - rValue
w = makeToyWorld('toyB', 1);
verifyTrue(tc, all(arrayfun(@(a) a.lossCurvature == 0.88, w.agentList(w.aliveList))));
w2 = makeToyWorld('toyB', 1, {'agentParameters.lossCurvatureMean', NaN});
verifyTrue(tc, all(arrayfun(@(a) isnan(a.lossCurvature), w2.agentList(w2.aliveList))));
end
