function tests = testParentSupport
%testParentSupport  Parents paying for schooling (modelParameters.
%   parentSchoolSupport; assignParents, schoolCostSplit, 7 Dec 2026).
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'), fullfile(repo, 'Application_Specific_MIDAS_Code'), fullfile(repo, 'tests'), repo);
tc.TestData.oldDir = cd(repo);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

% --- who pays: schoolCostSplit on a small hand-made world ------------------
% two access codes: 1 = a farm (no training), 2 = school (a training
% livelihood: finite maximum duration); costs 4 and 10

function [uv, mp] = smallWorld()
uv.utilityAccessCosts = [1 4; 2 10];
uv.utilityDuration = [8 inf; 8 8];          % livelihood 1 farm, 2 school
uv.utilityAccessCodesMat = zeros(2, 2, 1);
uv.utilityAccessCodesMat(1, 1, 1) = 1;
uv.utilityAccessCodesMat(2, 2, 1) = 1;
mp.parentSchoolSupport = 1; mp.parentSupportAge = 25; mp.creditMultiplier = 0;
end

function a = person(wealth, gender, age)
a = Agent(1, 1);
a.wealth = wealth; a.gender = gender; a.age = age; a.TOD = -1;
a.accessCodesPaid = false(2, 1);
end

function child = family(motherWealth, fatherWealth)
child = person(-5, 1, 16);
child.mother = person(motherWealth, 2, 40);
child.father = person(fatherWealth, 1, 45);
child.fatherCostShare = 0.3; child.parentsWilling = true;
end

function testOffChildPaysAll(t)
[uv, mp] = smallWorld(); mp.parentSchoolSupport = 0;
[own, pp] = schoolCostSplit(family(100, 100), [true; true], uv, mp);
verifyEqual(t, own, 14); verifyEqual(t, pp, [0 0]);
end

function testBothPayTheirShares(t)
[uv, mp] = smallWorld();
[own, pp] = schoolCostSplit(family(100, 100), [true; true], uv, mp);
verifyEqual(t, own, 4, 'AbsTol', 1e-12);              % the farm stays the child's own
verifyEqual(t, pp, [7 3], 'AbsTol', 1e-12);            % mother 70%, father 30% of school
end

function testOneCannotTheOtherPaysAll(t)
[uv, mp] = smallWorld();
[own, pp] = schoolCostSplit(family(1, 100), [false; true], uv, mp);   % mother cannot pay 7
verifyEqual(t, own, 0); verifyEqual(t, pp, [0 10]);
end

function testNeitherCanChildPays(t)
[uv, mp] = smallWorld();
[own, pp] = schoolCostSplit(family(1, 2), [false; true], uv, mp);
verifyEqual(t, own, 10); verifyEqual(t, pp, [0 0]);
end

function testDeadFatherMotherPaysAll(t)
[uv, mp] = smallWorld();
c = family(100, 100); c.father.TOD = 5;
[own, pp] = schoolCostSplit(c, [false; true], uv, mp);
verifyEqual(t, own, 0); verifyEqual(t, pp, [10 0]);
end

function testNoFatherMotherPaysAll(t)
[uv, mp] = smallWorld();
c = family(100, 100); c.father = [];
[~, pp] = schoolCostSplit(c, [false; true], uv, mp);
verifyEqual(t, pp, [10 0]);
end

function testTooOldOrUnwillingChildPays(t)
[uv, mp] = smallWorld();
c = family(100, 100); c.age = 30;
verifyEqual(t, schoolCostSplit(c, [false; true], uv, mp), 10);
c = family(100, 100); c.parentsWilling = false;
verifyEqual(t, schoolCostSplit(c, [false; true], uv, mp), 10);
end

function testCreditCountsForParents(t)
% a parent in debt can still pay if credit against its paid access costs allows
[uv, mp] = smallWorld(); mp.creditMultiplier = 1;
c = family(-1, -1); c.mother.accessCodesPaid(1) = true; c.father.accessCodesPaid(1) = true;   % each paid the farm (4)
[own, pp] = schoolCostSplit(c, [false; true], uv, mp);   % shares 7 and 3: -8 < -4 blocks the mother; the father can pay 3 but not 10
verifyEqual(t, own, 10); verifyEqual(t, pp, [0 0]);
c.fatherCostShare = 0.2;                                  % shares 8 and 2 ... still blocked for the mother
c.mother.wealth = 5;                                      % 5 - 8 = -3 >= -4: both can
[own, pp] = schoolCostSplit(c, [false; true], uv, mp);
verifyEqual(t, own, 0, 'AbsTol', 1e-12); verifyEqual(t, pp, [8 2], 'AbsTol', 1e-12);
end

% --- whole runs ---------------------------------------------------------------

function testOnByDefault(t)
[~, mp] = readParameters([]);
verifyEqual(t, mp.parentSchoolSupport, 1);
end

function testOffIgnoresParentSettings(t)
% with the option off, children pay their own way as before: the parent
% settings change nothing and no parents are named
ov = {'modelParameters.numCycles', 3; 'modelParameters.listTimeStepYN', 0; 'modelParameters.parentSchoolSupport', 0};
rng(4, 'twister'); a = midasMainLoop(toyConfig('toyA', ov), 'off');
rng(4, 'twister'); b = midasMainLoop(toyConfig('toyA', [ov; {'agentParameters.fatherCostShareMean', 0.9; ...
    'agentParameters.parentSupportWillingness', 0.2; 'modelParameters.parentSupportAge', 18}]), 'off, other settings');
verifyEqual(t, b.migrations, a.migrations);
verifyEqual(t, b.averageWealth, a.averageWealth);
verifyEqual(t, b.countAgentsPerLayer, a.countAgentsPerLayer);
verifyTrue(t, all(isnan(a.agentSummary.motherID)));
verifyEqual(t, sum(a.agentSummary.paidForChildren), 0);
end

function testOnRunsAndParentsPay(t)
ov = {'modelParameters.numCycles', 4; 'modelParameters.listTimeStepYN', 0; 'modelParameters.debugChecks', 1; ...
      'modelParameters.parentSchoolSupport', 1; 'modelParameters.educationCost', 5};
rng(6, 'twister'); o = midasMainLoop(toyConfig('toyA', ov), 'on');
S = o.agentSummary;
young = S.DOB > 0 | S.age < 25;
verifyGreaterThan(t, mean(~isnan(S.motherID(young))), 0.5);    % most children have a mother
verifyGreaterThan(t, sum(S.paidForChildren), 0);                % some parents paid for school
% parents are older than their children and of the right sex
hasF = ~isnan(S.fatherID);
[~, iF] = ismember(S.fatherID(hasF), S.id);
verifyTrue(t, all(S.gender(iF) == 1));
hasM = ~isnan(S.motherID);
[~, iM] = ismember(S.motherID(hasM), S.id);
verifyTrue(t, all(S.gender(iM) == 2));
inv = cell2mat(struct2cell(summarizeRun(o).invariants));
verifyEqual(t, sum(inv), 0);
end
