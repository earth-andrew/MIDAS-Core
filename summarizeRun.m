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
A.firstPlace = NaN(1, n); A.lastPlace = NaN(1, n); A.nMoves = zeros(1, n); A.tBorn = NaN(1, n);
A.optMean = NaN(n, 6); A.optEarly = NaN(n, 6); A.optLate = NaN(n, 6); A.nDecisions = zeros(1, n);
A.experience = []; A.incomeRecent = NaN(1, n);
for k = 1:n
    mh = S.moveHistory{k};
    if ~isempty(mh)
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
