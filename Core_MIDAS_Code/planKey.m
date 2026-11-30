function key = planKey(plan)
%planKey  A text key that is equal for two plans exactly when every stage
%   has the same livelihoods, duration and aspiration flag (M3, D3). The
%   location is left out: plans are compared within one location.
parts = cell(1, numel(plan));
for k = 1:numel(plan)
    parts{k} = sprintf('%d', plan(k).layers);
    parts{k} = sprintf('%s:%g:%d', parts{k}, plan(k).duration, plan(k).isAspiration);
end
key = strjoin(parts, '|');
end
