function state = checkInvariants(agents, utilityVariables, modelParameters, indexT, state)
%checkInvariants  End-of-step checks of rules that should always hold.
%   Called from midasMainLoop when modelParameters.debugChecks > 0.
%   Counts are written to invariantLog. Each count is the number of living
%   agents (or, for I8, excess entries) breaking the rule this step.
%   Reads model state only; never draws random numbers.
%
%   I2  codes needed by held livelihoods in the current location are paid
%   I3  wealth is finite
%   I4  held livelihoods exist in the region (layerAvailable, D5)
%   I5  held livelihoods have their prerequisites: stacked ones held
%       alongside, completed ones certified (Step 1c; see prereqLinks)
%   I6  plan shape (D9): currentPlan is a struct of stages with 1 x numLayers
%       logical layers, whole durations >= 0 summing to numPeriodsEvaluate, a
%       firm first stage, and currentPortfolio equal to that stage's layers
%   I8  capped livelihoods never go past capacity (or past their count at
%       the start of the step) through entries this step (D7)
%   I9  experience rises by exactly 1 per quarter for each livelihood held
%       that quarter (the plan it earned income from)
%   (I1, I7 and I10 - no option valued as NaN - are checked inside choosePortfolio.)

nL = size(utilityVariables.utilityHistory, 2);
nLoc = size(utilityVariables.utilityHistory, 1);
numAgents = numel(agents);
[stackLinks, completeLinks] = prereqLinks(utilityVariables.utilityPrereqs);

if ~isfield(state, 'prevHeld')
    state.prevHeld = false(0, nL);
    state.prevLoc = zeros(0, 1);
    state.prevExp = zeros(0, nL);
end

ids = [agents.id];
held = false(numAgents, nL);
loc = zeros(numAgents, 1);
expNow = zeros(numAgents, nL);
wealth = zeros(numAgents, 1);
nI2 = 0; nI3 = 0; nI4 = 0; nI5 = 0; nI6 = 0; nI9 = 0; nTrapped = 0; nSaving = 0;
backCast = NaN(numAgents, 1);

for a = 1:numAgents
    ag = agents(a);
    p = ag.currentPortfolio;
    held(a, :) = logical(p(1, 1:nL));
    loc(a) = ag.matrixLocation;
    expNow(a, :) = ag.experience(:)';
    wealth(a) = ag.wealth;

    % I2
    needed = any(utilityVariables.utilityAccessCodesMat(:, held(a, :), loc(a)), 2);
    nI2 = nI2 + any(needed & ~ag.accessCodesPaid(:));

    % I3
    nI3 = nI3 + ~isfinite(ag.wealth);

    % I4
    nI4 = nI4 + any(held(a, :) & ~utilityVariables.layerAvailable(loc(a), :));

    % I5
    missingStack = any(stackLinks(held(a, :), :) & ~held(a, :), 2);
    missingComplete = any(completeLinks(held(a, :), :) & ~ag.training(:)', 2);
    nI5 = nI5 + any(missingStack | missingComplete);

    % I6 (D9: on the plan struct)
    plan = ag.currentPlan;
    okShape = isstruct(plan) && ~isempty(plan) && islogical(p) && isequal(size(p), [1 nL]);
    if okShape
        d = [plan.duration];
        okShape = all(arrayfun(@(st) islogical(st.layers) && isequal(size(st.layers), [1 nL]), plan)) && ...
            all(d >= 0) && all(d == round(d)) && sum(d) == ag.numPeriodsEvaluate && ...
            isequal(plan(1).layers, p) && ~plan(1).isAspiration;
        nSaving = nSaving + (sum(~[plan.isAspiration]) >= 2);
    end
    nI6 = nI6 + ~okShape;
    if ~okShape   % which part failed, to trace the remaining cases
        if ~isstruct(plan) || isempty(plan)
            invariantLog('add', 'I6_noPlan', 1);
        elseif ~isequal(plan(1).layers, p)
            invariantLog('add', 'I6_mismatch', 1);
        elseif plan(1).isAspiration
            invariantLog('add', 'I6_firstIsAspiration', 1);
        elseif sum([plan.duration]) ~= ag.numPeriodsEvaluate
            invariantLog('add', 'I6_durationSum', 1);
        else
            invariantLog('add', 'I6_other', 1);
        end
    end

    nTrapped = nTrapped + (ag.trapped > 0);
    if numel(ag.backCastProportion) >= indexT
        backCast(a) = ag.backCastProportion(indexT);
    end
end

% I8 and I9 need the previous step
nI8 = 0;
known = false(size(ids));
inRange = ids <= numel(state.prevLoc);
known(inRange) = state.prevLoc(ids(inRange)) > 0;   % alive at the end of last step
if indexT > 1 && any(known)
    % places open at the start of this step, from last step's holdings
    countPrev = zeros(nLoc, nL);
    prevIds = find(state.prevLoc > 0);
    for k = prevIds(:)'
        countPrev(state.prevLoc(k), :) = countPrev(state.prevLoc(k), :) + state.prevHeld(k, :);
    end
    %(Step 6, D7) with live counts, entries never push a capped livelihood
    %past its capacity, or past where it already stood at the start of the
    %step (holders over capacity may stay, F11). Agents born this step are
    %not counted, as before
    countNow = zeros(nLoc, nL);
    for a = find(known)
        k = ids(a);
        countNow(loc(a), :) = countNow(loc(a), :) + held(a, :);
        % I9
        delta = expNow(a, :) - state.prevExp(k, :);
        nI9 = nI9 + any(delta ~= double(held(a, :)));   %(Step 2) what it held this quarter, after any decision
    end
    capped = logical(utilityVariables.hardSlotCountYN);
    excess = max(0, countNow - max(utilityVariables.nExpected, countPrev));
    nI8 = sum(excess(capped));
end

invariantLog('add', 'I2', nI2);
invariantLog('add', 'I3', nI3);
invariantLog('add', 'I4', nI4);
invariantLog('add', 'I5', nI5);
invariantLog('add', 'I6', nI6);
invariantLog('add', 'I8', nI8);
invariantLog('add', 'I9', nI9);

% diagnostic metrics (living agents only)
invariantLog('set', 'nLiving', numAgents);
invariantLog('set', 'nTrapped', nTrapped);
invariantLog('set', 'nSavingStage', nSaving);
invariantLog('set', 'nNaNWealth', sum(~isfinite(wealth)));
invariantLog('set', 'debtShare', mean(wealth < 0));   %(Step 7b) share of living agents in debt
w = sort(wealth(isfinite(wealth)));
if ~isempty(w)
    q = @(pr) w(max(1, min(numel(w), round(pr * numel(w)))));
    invariantLog('set', 'wealthMean', mean(w));
    invariantLog('set', 'wealthMedian', median(w));
    invariantLog('set', 'wealthP05', q(0.05));
    invariantLog('set', 'wealthP95', q(0.95));
end
invariantLog('set', 'backCastMean', mean(backCast(isfinite(backCast))));
invariantLog('set', 'nBackCastNaN', sum(isnan(backCast)));

% time series for the standard figures (living agents, children included):
% share holding each livelihood, and agents' own earnings (before sharing)
invariantLog('set', 'occupationShare', sum(held, 1) / max(numAgents, 1));
% share of living agents who have seen an income for each livelihood
% somewhere (knowledge diffusion; measurement only)
knows = zeros(1, nL);
knowsHere = zeros(1, nL);
for a = 1:numAgents
    k = agents(a).knowsIncomeLocation;
    if ~isempty(k)
        knows = knows + full(any(k(:, 1:nL), 1));
        if ~isempty(agents(a).matrixLocation)
            knowsHere = knowsHere + full(k(agents(a).matrixLocation, 1:nL) ~= 0);
        end
    end
end
invariantLog('set', 'knowShare', knows / max(numAgents, 1));
% share holding each livelihood among agents with low (< 1/3), middle and
% high (> 2/3) rValue, i.e. near risk-neutral to strongly risk-averse
% (measurement only); stored as [low middle high] x livelihoods, flattened
rv = arrayfun(@(x) x.rValue, agents(:));
band = 1 + (rv >= 1/3) + (rv > 2/3);
heldByRisk = NaN(3, nL);
for b = 1:3
    if any(band == b), heldByRisk(b, :) = mean(held(band == b, :), 1); end
end
invariantLog('set', 'heldByRisk', heldByRisk(:)');
invariantLog('set', 'nByRisk', accumarray(band, 1, [3 1])');
% share of living agents at each place (measurement only)
nPlaces = size(utilityVariables.utilityHistory, 1);
invariantLog('set', 'popShare', accumarray(loc(:), 1, [nPlaces 1])' / max(numAgents, 1));
invariantLog('set', 'knowHereShare', knowsHere / max(numAgents, 1));   % at the agent's own place
L = modelParameters.cycleLength;
yearEnd = mod(indexT, L) == 0;
incomeNow = zeros(numAgents, 1);
incomeYear = zeros(numAgents, 1);
for a = 1:numAgents
    h = agents(a).incomeHistory;
    if numel(h) >= indexT, incomeNow(a) = h(indexT); end
    if yearEnd
        % agents born this year (or this quarter) have a shorter history
        incomeYear(a) = sum(h(max(1, indexT - L + 1):min(numel(h), indexT)));
    end
end
invariantLog('set', 'incomeMean', mean(incomeNow(isfinite(incomeNow))));
% realised value (measurement only): this quarter's own earnings through
% each agent's own value function, as choosePortfolio values plans
vA = arrayfun(@(ag, x) prospectValue(x, 1 - ag.rValue, lossCurvatureOf(ag), -ag.prospectLoss), agents(:), incomeNow(:));
invariantLog('set', 'realisedValueMean', mean(vA(isfinite(vA))));
% (Step 10, measurement only) mobility patterns of working-age agents, for
% validating place attachment:
%   stayAtRisk(k) / stayMoved(k): agents whose time at their current place
%     (before any move this quarter) is k-1 whole years (last bin: 10 or
%     more), and how many of them moved this quarter: the chance of moving
%     by time in place ('cumulative inertia'). Initial agents count time
%     from the start of the run.
%   adultMoves, returnMoves, originMoves: moves this quarter, those to a
%     place the agent had lived in before, and those to its first place
%     (birthplace, or starting place for initial agents)
%   attachHereMean: mean attachment to the place where the agent lives
L = modelParameters.cycleLength;
stayAtRisk = zeros(1, 11);
stayMoved = zeros(1, 11);
adultMoves = 0; returnMoves = 0; originMoves = 0;
attachHere = NaN(1, numAgents);
for a = 1:numAgents
    ag = agents(a);
    if ag.age < modelParameters.ageDecision, continue; end
    mh = ag.moveHistory;
    if isempty(mh), continue; end
    movedNow = size(mh, 1) > 1 && mh(end, 1) == indexT;
    if movedNow
        arrived = mh(end - 1, 1);
        adultMoves = adultMoves + 1;
        returnMoves = returnMoves + any(mh(1:end - 2, 2) == mh(end, 2));
        originMoves = originMoves + (mh(1, 2) == mh(end, 2));
    else
        arrived = mh(end, 1);
    end
    k = min(10, floor((indexT - arrived) / L)) + 1;
    stayAtRisk(k) = stayAtRisk(k) + 1;
    stayMoved(k) = stayMoved(k) + movedNow;
    if ~isempty(ag.currentPlaceAttachment)
        attachHere(a) = ag.currentPlaceAttachment(ag.matrixLocation);
    end
end
invariantLog('set', 'stayAtRisk', stayAtRisk);
invariantLog('set', 'stayMoved', stayMoved);
invariantLog('set', 'adultMoves', adultMoves);
invariantLog('set', 'returnMoves', returnMoves);
invariantLog('set', 'originMoves', originMoves);
invariantLog('set', 'attachHereMean', mean(attachHere, 'omitnan'));
if yearEnd
    invariantLog('set', 'incomeMeanAnnual', mean(incomeYear(isfinite(incomeYear))));
    invariantLog('set', 'incomeGiniAnnual', gini(incomeYear(isfinite(incomeYear))));
end

% remember this step
maxId = max([ids, size(state.prevHeld, 1)]);
state.prevHeld(maxId, nL) = false;
state.prevLoc(maxId, 1) = 0;
state.prevExp(maxId, nL) = 0;
state.prevLoc(:) = 0;            % agents not alive now drop out
state.prevHeld(ids, :) = held;
state.prevLoc(ids) = loc;
state.prevExp(ids, :) = expNow;
end

function g = gini(x)
%gini  Gini coefficient of non-negative values (0 if all are zero)
x = sort(max(x(:), 0));
n = numel(x);
if n == 0 || sum(x) <= 0
    g = 0;
else
    g = (2 * sum((1:n)' .* x) / (n * sum(x))) - (n + 1) / n;
end
end

function b = lossCurvatureOf(ag)
%the agent's loss curvature; NaN means the same as its gain curvature
b = ag.lossCurvature;
if isempty(b) || isnan(b), b = 1 - ag.rValue; end
end
