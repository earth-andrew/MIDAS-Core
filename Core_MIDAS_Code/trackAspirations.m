function state = trackAspirations(agents, indexT, state, modelParameters)
%trackAspirations  (Step 12, measurement only; modelParameters.logAgentPaths)
%   Keeps a log of aspirations: one row each time an agent takes up a plan
%   aiming at a livelihood, closed when it is achieved (the agent holds the
%   livelihood aimed at) or abandoned (its plan no longer aims at it and it
%   does not hold it). Rows still open at the end of the run are outcome 0.
%   Called once a quarter, after decisions, for the living agents.
%   Columns of state.log (see finishAspirationLog for names):
%     agent id, quarter taken up, livelihood aimed at, place aimed at,
%     age, rValue, discount rate, wealth, attachment where it lives,
%     number of ties, first place (birthplace or start), place now,
%     the options it faced at that decision (optionLog columns 2-7),
%     outcome (0 open, 1 achieved, 2 abandoned), quarter closed, income
%     over the 4 quarters before taking it up, income over the 4 quarters
%     before closing (or the end)
nCols = 25;
if ~isfield(state, 'log')
    state.log = zeros(0, nCols);
    state.openRow = containers.Map('KeyType', 'double', 'ValueType', 'double');
end
for a = 1:numel(agents)
    ag = agents(a);
    target = find(ag.currentAspiration, 1);
    held = logical(ag.currentPortfolio(1, :));
    hasOpen = isKey(state.openRow, ag.id);
    if hasOpen
        r = state.openRow(ag.id);
        aim = state.log(r, 3);
        if held(aim)
            state = closeRow(state, r, ag, indexT, 1);
            hasOpen = false;
        elseif isempty(target) || target ~= aim
            state = closeRow(state, r, ag, indexT, 2);
            hasOpen = false;
        else
            state.log(r, 22) = recentIncome(ag, indexT);   % still open: income so far
        end
    end
    if ~hasOpen && ~isempty(target) && ~held(target)
        row = NaN(1, nCols);
        row(1) = ag.id; row(2) = indexT; row(3) = target;
        row(4) = ag.currentPlan(end).location;
        row(5) = ag.age; row(6) = ag.rValue; row(7) = ag.discountRate; row(8) = ag.wealth;
        if ~isempty(ag.currentPlaceAttachment), row(9) = ag.currentPlaceAttachment(ag.matrixLocation); end
        row(10) = numel(ag.network);
        row(11) = ag.moveHistory(1, 2); row(12) = ag.matrixLocation;
        if ~isempty(ag.lastOptions), row(13:18) = ag.lastOptions(2:7); end
        row(19) = 0;
        row(21) = recentIncome(ag, indexT);
        state.log(end + 1, :) = row;
        state.openRow(ag.id) = size(state.log, 1);
    end
end
end

function state = closeRow(state, r, ag, indexT, outcome)
state.log(r, 19) = outcome;
state.log(r, 20) = indexT;
state.log(r, 22) = recentIncome(ag, indexT);
remove(state.openRow, ag.id);
end

function y = recentIncome(ag, indexT)
h = ag.incomeHistory;
y = NaN;
if numel(h) >= indexT
    y = mean(h(max(1, indexT - 3):indexT));
end
end
