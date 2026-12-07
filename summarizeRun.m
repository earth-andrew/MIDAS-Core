function s = summarizeRun(out)
%summarizeRun  Standard metrics for one MIDAS run (used by runToy and ciRun).
%   Needs outputs.checks, i.e. a run with modelParameters.debugChecks > 0.
%   Steps before the first decision (spin-up) are excluded from averages.

c = out.checks;
T = numel(out.migrations);
if isfield(c, 'decisions') && any(c.decisions > 0)
    firstDecision = find(c.decisions > 0, 1);
else
    firstDecision = 1;
end
post = firstDecision:T;
s.timeSteps = T;
s.firstDecisionStep = firstDecision;

% migration
s.migrationsPerStep = out.migrations(:)';
s.meanMigrations = mean(out.migrations(post));
q = mod(post - 1, 4) + 1;
for k = 1:4
    s.migrationsByQuarter(k) = mean(out.migrations(post(q == k)));
end

% trapped, wealth, aspirations (living agents)
s.trappedShare = mean(c.nTrapped(post) ./ c.nLiving(post));
s.wealthMean = c.wealthMean;
s.wealthFinal = struct('mean', c.wealthMean(T), 'median', c.wealthMedian(T), ...
    'p05', c.wealthP05(T), 'p95', c.wealthP95(T));
s.nNaNWealthFinal = c.nNaNWealth(T);
s.savingStageShare = mean(c.nSavingStage(post) ./ c.nLiving(post));
s.backCastMean = mean(c.backCastMean(post), 'omitnan');
s.backCastNaNTotal = sum(c.nBackCastNaN(post));

% occupancy relative to capacity, per livelihood (mean over regions and steps)
occ = out.countAgentsPerLayer(:, :, post) ./ c.nExpected;
occ(~isfinite(occ)) = NaN;
s.occupancyMean = squeeze(mean(mean(occ, 3, 'omitnan'), 1, 'omitnan'))';
s.occupancyMax = squeeze(max(max(occ, [], 3), [], 1))';

% invariants: total breaches after spin-up, and denominators
names = {'I1', 'I2', 'I3', 'I4', 'I5', 'I6', 'I7', 'I8', 'I9', 'I10'};
for k = 1:numel(names)
    if isfield(c, names{k})
        v = c.(names{k})(post);
        v(isnan(v)) = 0;
        s.invariants.(names{k}) = sum(v);
    else
        s.invariants.(names{k}) = 0;
    end
end
s.denominators.decisions = sum(subsetOf(getSeries(c, 'decisions'), post), 'omitnan');
s.denominators.moves = sum(subsetOf(getSeries(c, 'moves'), post), 'omitnan');   % no field if nobody ever moved
s.denominators.agentSteps = sum(c.nLiving(post));

% per-step series (one value per time step), for plotting
s.series.migrations = out.migrations(:)';
s.series.nLiving = c.nLiving;
s.series.decisions = getSeries(c, 'decisions');
s.series.moves = getSeries(c, 'moves');
s.series.occupationShare = getSeries(c, 'occupationShare');
s.series.knowShare = getSeries(c, 'knowShare');
s.series.knowHereShare = getSeries(c, 'knowHereShare');
s.series.popShare = getSeries(c, 'popShare');
s.series.heldByRisk = getSeries(c, 'heldByRisk');   % rows: (band, livelihood) as band + 3*(livelihood-1)
s.series.nByRisk = getSeries(c, 'nByRisk');
% Step 6b counts after spin-up (0 when the flags are off)
for nm = {'seasonPayouts', 'seasonPayoutsUnearned', 'seasonPayoutsPartial', 'roundTrips', 'moves'}
    s.counts.(nm{1}) = sum(subsetOf(getSeries(c, nm{1}), post), 'omitnan');
end
% decision diagnostics (choosePortfolio, at home): totals after spin-up,
% one value per livelihood (dgDecisions is the number of home decisions)
dg = fieldnames(c);
dg = dg(startsWith(dg, 'dg'));
for k = 1:numel(dg)
    v = c.(dg{k});
    s.diag.(dg{k}) = sum(v(:, post), 2, 'omitnan')';
end
% (Step 10) mobility patterns after spin-up: moving rate by whole years in
% place (cumulative inertia), and the share of moves that are returns
if isfield(c, 'stayAtRisk')
    s.mobility.atRiskByYears = sum(c.stayAtRisk(:, post), 2, 'omitnan')';
    s.mobility.movedByYears = sum(c.stayMoved(:, post), 2, 'omitnan')';
    for nm = {'adultMoves', 'returnMoves', 'originMoves'}
        s.mobility.(nm{1}) = sum(subsetOf(c.(nm{1}), post), 'omitnan');
    end
end
s.series.attachHereMean = getSeries(c, 'attachHereMean');
s.series.returnMoves = getSeries(c, 'returnMoves');
s.series.adultMoves = getSeries(c, 'adultMoves');
% (Step 12, measurement only; runs with logAgentPaths) the aspiration log,
% and one compact row per agent: traits, places, moves, the options it faced
% (optionLog means over its decisions, and over its first and last 8),
% experience by livelihood and its mean income over its last 8 quarters
if isfield(out, 'aspirationLog')
    s.aspirations = table2struct(out.aspirationLog, 'ToScalar', true);
    s.agents = agentRows(out.agentSummary);
end
if ismember('decisionLog', out.agentSummary.Properties.VariableNames) && any(~cellfun(@isempty, out.agentSummary.decisionLog))
    s.decisions = decisionCounts(out.agentSummary, size(out.countAgentsPerLayer, 1), T, 4);   % (measurement only; logDecisions) years of 4 quarters, as in the toys
end
if ismember('moveLog', out.agentSummary.Properties.VariableNames) && any(~cellfun(@isempty, out.agentSummary.moveLog))
    s.moves = moveTable(out.agentSummary);   % (measurement only; logMoves)
end
if isfield(out, 'snapshots')   % (measurement only) agents' state at chosen steps
    s.snapshots = out.snapshots;
end
s.series.incomeMean = getSeries(c, 'incomeMean');
s.series.realisedValueMean = getSeries(c, 'realisedValueMean');
s.series.debtShare = getSeries(c, 'debtShare');
s.series.incomeMeanAnnual = getSeries(c, 'incomeMeanAnnual');
s.series.incomeGiniAnnual = getSeries(c, 'incomeGiniAnnual');
for k = 1:numel(names)
    s.series.(names{k}) = getSeries(c, names{k});
end
end

function v = getSeries(c, name)
if isfield(c, name)
    v = c.(name);
else
    v = NaN(1, numel(c.nLiving));
end
end

function v = subsetOf(x, idx)
x(isnan(x)) = 0;
v = x(idx);
end

function A = agentRows(S)
S = S(~cellfun(@isempty, S.moveHistory), :);   % agents that existed (the list is preallocated)
n = height(S);
A.id = S.id(:)'; A.rValue = S.rValue(:)'; A.discountRate = S.discountRate(:)'; A.TOD = S.TOD(:)';
A.memory = S.numPeriodsMemory(:)';
if ismember('homeValue', S.Properties.VariableNames), A.homeValue = S.homeValue(:)'; end
A.gender = S.gender(:)';   % 1 male, 2 female
if ismember('paidForChildren', S.Properties.VariableNames)   %(7 Dec 2026) parents paying for schooling
    A.paidForChildren = S.paidForChildren(:)'; A.schoolPaidByParents = S.schoolPaidByParents(:)';
end
A.firstPlace = NaN(1, n); A.lastPlace = NaN(1, n); A.nMoves = zeros(1, n); A.tBorn = NaN(1, n);
A.optMean = NaN(n, 6); A.optEarly = NaN(n, 6); A.optLate = NaN(n, 6); A.nDecisions = zeros(1, n);
A.experience = []; A.incomeRecent = NaN(1, n);
A.path = cell(1, n);   % [step place] of the start and each move, for circular-migration measures
for k = 1:n
    mh = S.moveHistory{k};
    if ~isempty(mh)
        A.path{k} = mh(:, 1:2);
        A.tBorn(k) = mh(1, 1); A.firstPlace(k) = mh(1, 2); A.lastPlace(k) = mh(end, 2); A.nMoves(k) = size(mh, 1) - 1;
    end
    L = S.optionLog{k};
    if ~isempty(L)
        A.nDecisions(k) = size(L, 1);
        A.optMean(k, :) = mean(L(:, 2:7), 1, 'omitnan');
        A.optEarly(k, :) = mean(L(1:min(end, 8), 2:7), 1, 'omitnan');
        A.optLate(k, :) = mean(L(max(1, end - 7):end, 2:7), 1, 'omitnan');
    end
    e = S.experience{k};
    if isempty(A.experience), A.experience = NaN(n, numel(e)); end
    if ~isempty(e), A.experience(k, 1:numel(e)) = e(:)'; end
    h = S.incomeHistory{k};
    if numel(h) >= 1
        last = find(h ~= 0, 1, 'last');
        if ~isempty(last), A.incomeRecent(k) = mean(h(max(1, last - 7):last)); end
    end
end
end

function d = decisionCounts(S, nPlaces, T, L)
% Decisions by regime (logDecision; 1 voluntary mobility, 2 involuntary
% immobility, 3 stays by choice, 4 change in place, 5 nothing better):
%   byPlaceYear: places x regimes x years (year y = quarters (y-1)L+1..yL)
%   byMemory, byHomeValue, byWealth: terciles (within the run) x regimes,
%   over all decisions; byAge: [<25, 25-44, 45+] x regimes
nY = ceil(T / L);
rows = []; agentIdx = [];
for k = 1:height(S)
    r = S.decisionLog{k};
    if ~isempty(r), rows = [rows; r]; agentIdx = [agentIdx; repmat(k, size(r, 1), 1)]; end %#ok<AGROW>
end
reg = rows(:, 2); yr = ceil(rows(:, 1) / L); place = rows(:, 9);
d.byPlaceYear = accumarray([place, reg, yr], 1, [nPlaces, 5, nY]);
tercile = @(x) 1 + (x > quantileSimple(x, 1/3)) + (x > quantileSimple(x, 2/3));
mem = S.numPeriodsMemory(agentIdx);
d.byMemory = accumarray([tercile(mem), reg], 1, [3, 5]);
d.memoryCuts = [quantileSimple(mem, 1/3), quantileSimple(mem, 2/3)];
if ismember('homeValue', S.Properties.VariableNames)
    hv = S.homeValue(agentIdx);
    if all(isfinite(hv))
        d.byHomeValue = accumarray([tercile(hv), reg], 1, [3, 5]);
        d.homeValueCuts = [quantileSimple(hv, 1/3), quantileSimple(hv, 2/3)];
    end
end
w = rows(:, 7);
d.byWealth = accumarray([tercile(w), reg], 1, [3, 5]);
d.wealthCuts = [quantileSimple(w, 1/3), quantileSimple(w, 2/3)];
ageBin = 1 + (rows(:, 8) >= 25) + (rows(:, 8) >= 45);
d.byAge = accumarray([ageBin, reg], 1, [3, 5]);
d.trappedAtHomeShare = mean(rows(:, 5));
if size(rows, 2) >= 11
    d = addAgentHistories(d, rows, agentIdx);
end
end

function d = addAgentHistories(d, rows, agentIdx)
% Per-agent histories, to measure strategies as complements. Each decision
% gets one event: 1 move, 2 upskill (entered training or an advanced
% livelihood without moving), 3 other change in place, 4 trapped
% (involuntary immobility), 5 stays by choice, 6 nothing better.
%   everCombos: agents by which of {moved, upskilled, changed in place,
%     trapped, stayed by choice} they ever did: 32 cells, bit k = event k
%     (cell index 1 + sum of 2^(k-1))
%   transitions: 6 x 6 counts of an agent's consecutive events other than
%     'nothing better' (from row to column)
%   upskillThenMove / moveThenUpskill: agents who upskilled and later moved,
%     and who moved and later upskilled; with the agents who did each
upskill = (rows(:, 10) > 0 | rows(:, 11) > 0);
ev = 6 * ones(size(rows, 1), 1);
ev(rows(:, 2) == 5) = 6;
ev(rows(:, 2) == 3) = 5;
ev(rows(:, 2) == 2) = 4;
ev(rows(:, 2) == 4) = 3;
ev(rows(:, 2) == 4 & upskill) = 2;
ev(rows(:, 2) == 1) = 1;
agents = unique(agentIdx);
combos = zeros(1, 32); trans = zeros(6, 6);
upThenMove = 0; moveThenUp = 0; nUp = 0; nMove = 0;
for a = agents'
    e = ev(agentIdx == a);
    u = upskill(agentIdx == a);
    ever = [any(e == 1), any(u), any(e == 3), any(e == 4), any(e == 5)];
    combos(1 + sum(ever .* 2 .^ (0:4))) = combos(1 + sum(ever .* 2 .^ (0:4))) + 1;
    act = e(e < 6);
    for k = 2:numel(act), trans(act(k - 1), act(k)) = trans(act(k - 1), act(k)) + 1; end
    iu = find(u, 1); im = find(e == 1, 1);
    nUp = nUp + ~isempty(iu); nMove = nMove + ~isempty(im);
    if ~isempty(iu), upThenMove = upThenMove + any(e(iu + 1:end) == 1); end
    if ~isempty(im), moveThenUp = moveThenUp + any(u(im + 1:end)); end
end
d.everCombos = combos;
d.transitions = trans;
d.upskillThenMove = [upThenMove, nUp];
d.moveThenUpskill = [moveThenUp, nMove];
end

function q = quantileSimple(x, p)
% p-quantile by sorting (no Statistics Toolbox)
x = sort(x(isfinite(x)));
if isempty(x), q = NaN; return, end
q = x(max(1, ceil(p * numel(x))));
end

function m = moveTable(S)
% One row per move (logMoves): quarter, from, to, expected income per
% quarter at the destination and at home over the next four (the agent's
% forecasts), income actually received per quarter over the four quarters
% from the move and over the four before it, whether a capped livelihood
% was full on arrival, and the quarters until the agent moved back to the
% place it left (NaN if it never did)
cols = {'t', 'from', 'to', 'expectedDest', 'expectedHome', 'refusedOnArrival', 'incomeAfter', 'incomeBefore', 'returnGap'};
rows = zeros(0, numel(cols));
for k = 1:height(S)
    L = S.moveLog{k};
    if isempty(L), continue, end
    h = S.incomeHistory{k}; h = h(:)';
    for i = 1:size(L, 1)
        t = L(i, 1);
        after = h(t:min(numel(h), t + 3));
        before = h(max(1, t - 4):min(numel(h), t - 1));
        back = find(L(i + 1:end, 3) == L(i, 2), 1);
        gap = NaN; if ~isempty(back), gap = L(i + back, 1) - t; end
        rows(end + 1, :) = [L(i, 1:6), mean(after), mean(before), gap]; %#ok<AGROW>
    end
end
m = cell2struct(num2cell(rows, 1), cols, 2);
end
