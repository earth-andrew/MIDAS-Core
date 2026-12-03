function tests = testDecisionLog
%testDecisionLog  The decision log (modelParameters.logDecisions) is
%   measurement only and classifies every decision into one regime.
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

function testLogChangesNothing(t)
ov = {'modelParameters.numCycles', 3; 'modelParameters.listTimeStepYN', 0; ...
      'modelParameters.placeAttachmentFlag', 1; 'agentParameters.homeValueSD', 0.3};
rng(4, 'twister'); a = midasMainLoop(toyConfig('toyA', ov), 'log off');
rng(4, 'twister'); b = midasMainLoop(toyConfig('toyA', [ov; {'modelParameters.logDecisions', 1}]), 'log on');
verifyEqual(t, b.migrations, a.migrations);
verifyEqual(t, b.averageWealth, a.averageWealth);
verifyEqual(t, b.countAgentsPerLayer, a.countAgentsPerLayer);
end

function testEveryDecisionClassified(t)
ov = {'modelParameters.numCycles', 3; 'modelParameters.listTimeStepYN', 0; ...
      'modelParameters.placeAttachmentFlag', 1; 'modelParameters.logDecisions', 1};
rng(5, 'twister'); o = midasMainLoop(toyConfig('toyA', ov), 'log');
S = o.agentSummary;
rows = vertcat(S.decisionLog{:});
verifyNotEmpty(t, rows);
verifyTrue(t, all(ismember(rows(:, 2), 1:5)));
verifyEqual(t, rows(:, 3) == 1, rows(:, 2) == 1);          % moved <=> regime 1
verifyTrue(t, all(rows(rows(:, 2) == 2, 4) == 1));          % involuntary <=> trapped elsewhere
% every move in the agents' paths after spin-up is a logged move
moves = 0;
for k = 1:height(S)
    mh = S.moveHistory{k};
    if size(mh, 1) > 1, moves = moves + sum(mh(2:end, 1) > 0); end
end
verifyEqual(t, sum(rows(:, 2) == 1), moves);
s = summarizeRun(o);
verifyEqual(t, sum(s.decisions.byPlaceYear(:)), size(rows, 1));
verifyEqual(t, size(rows, 2), 11);
verifyTrue(t, all(ismember(rows(:, 10), [0 1])) && all(ismember(rows(:, 11), [0 1])));
% every agent that decided is in exactly one cell of everCombos
verifyEqual(t, sum(s.decisions.everCombos), numel(unique(arrayfun(@(k) k, find(~cellfun(@isempty, S.decisionLog))))));
verifyLessThanOrEqual(t, s.decisions.upskillThenMove(1), s.decisions.upskillThenMove(2));
end

function testMoveLogChangesNothing(t)
ov = {'modelParameters.numCycles', 3; 'modelParameters.listTimeStepYN', 0; 'modelParameters.placeAttachmentFlag', 1};
rng(6, 'twister'); a = midasMainLoop(toyConfig('toyA', ov), 'moves off');
rng(6, 'twister'); b = midasMainLoop(toyConfig('toyA', [ov; {'modelParameters.logMoves', 1}]), 'moves on');
verifyEqual(t, b.migrations, a.migrations);
verifyEqual(t, b.averageWealth, a.averageWealth);
L = vertcat(b.agentSummary.moveLog{:});
verifyEqual(t, size(L, 1), sum(b.migrations));   % one row per move
s = summarizeRun(b);
verifyEqual(t, numel(s.moves.t), size(L, 1));
end

function testConfirmEntryNeverRefused(t)
% with places checked before moving, no move arrives to find a capped place full
ov = {'modelParameters.numCycles', 3; 'modelParameters.listTimeStepYN', 0; ...
      'modelParameters.logMoves', 1; 'modelParameters.confirmCappedEntry', 1};
rng(7, 'twister'); o = midasMainLoop(toyConfig('toyA', ov), 'confirm');
L = vertcat(o.agentSummary.moveLog{:});
if ~isempty(L), verifyEqual(t, sum(L(:, 6)), 0); end
s = summarizeRun(o); inv = s.invariants; if isfield(inv, 'totals'), inv = inv.totals; end
verifyEqual(t, inv.I8, 0);   % capacity never exceeded
end
