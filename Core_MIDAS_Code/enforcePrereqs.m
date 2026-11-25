function portfolio = enforcePrereqs(portfolio, prereqs, selectable)
%enforcePrereqs  Reduces PORTFOLIO to layers the agent may hold now: drops
%   layers that aren't selectable (see selectableFlag), then drops any layer
%   whose stacked prerequisite (link type 1, see prereqLinks) isn't held,
%   following chains. It never adds layers, so the plan can't outgrow the
%   time it was drawn to fit; draws add stacked prerequisites themselves
%   (addStackedPrereqs). Keeps the shape (row or column) of PORTFOLIO.

stack = prereqLinks(prereqs);
shape = size(portfolio);
p = logical(portfolio(:)) & logical(selectable(:));
while true
    drop = p & any(stack(:, ~p), 2);
    if ~any(drop), break; end
    p(drop) = false;
end
portfolio = reshape(p, shape);
end
