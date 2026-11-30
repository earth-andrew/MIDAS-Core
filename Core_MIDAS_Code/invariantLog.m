function out = invariantLog(action, varargin)
%invariantLog  Per-run store for invariant checks and diagnostic metrics.
%   Used only when modelParameters.debugChecks > 0. Never draws random
%   numbers, so it cannot change model behaviour.
%
%   invariantLog('reset', timeSteps, mode)  mode 'log' counts, 'stop' errors
%   invariantLog('add', name, count)        add to this step's count for name
%   invariantLog('set', name, value)        set this step's value for name
%                                           (a vector is stored as a column)
%   invariantLog('flush', t)                store this step's values at time t
%   s = invariantLog('get')                 struct of name -> 1 x timeSteps

persistent current history T stopMode
out = [];
switch action
    case 'reset'
        T = varargin{1};
        stopMode = numel(varargin) > 1 && strcmp(varargin{2}, 'stop');
        current = struct();
        history = struct();
    case 'add'
        name = varargin{1};
        value = double(varargin{2});
        if ~isfield(current, name), current.(name) = 0; end
        current.(name) = current.(name) + value;
        if stopMode && value > 0 && startsWith(name, 'I')
            error('MIDAS:invariant', 'Invariant %s broken (count %g).', name, value);
        end
    case 'set'
        current.(varargin{1}) = double(varargin{2});
    case 'flush'
        t = varargin{1};
        names = fieldnames(current);
        for k = 1:numel(names)
            v = current.(names{k});
            if ~isfield(history, names{k}), history.(names{k}) = NaN(numel(v), T); end
            history.(names{k})(:, t) = v(:);
        end
        current = struct();
    case 'get'
        out = history;
    otherwise
        error('invariantLog: unknown action %s', action);
end
end
