function T = finishAspirationLog(state, indexT)
%finishAspirationLog  (Step 12) The aspiration log as a table, with income
%   at the end of the run for rows still open (see trackAspirations).
names = {'agentId', 'tStart', 'aimLayer', 'aimPlace', 'age', 'rValue', 'discountRate', ...
    'wealth', 'attachHere', 'nTies', 'firstPlace', 'placeNow', 'feasibleShare', ...
    'nLivelihoodsFeasible', 'nPlacesFeasible', 'nAspirationsFeasible', 'nBlockedBetter', ...
    'gainOverCurrent', 'outcome', 'tClose', 'incomeBefore', 'incomeAtClose', 'spare1', 'spare2', 'spare3'};
if ~isfield(state, 'log')
    T = cell2table(cell(0, numel(names)), 'VariableNames', names);
    return
end
L = state.log;
open = L(:, 19) == 0;
L(open, 20) = indexT;
T = array2table(L, 'VariableNames', names);
T(:, {'spare1', 'spare2', 'spare3'}) = [];
end
