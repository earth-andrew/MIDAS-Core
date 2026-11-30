function portfolio = addStackedPrereqs(portfolio, prereqs)
%addStackedPrereqs  Adds every stacked prerequisite (link type 1, see
%   prereqLinks) of the layers in PORTFOLIO, following chains (Q3 needs Q2
%   needs Q1). Keeps the shape (row or column) of PORTFOLIO.

stack = prereqLinks(prereqs);
shape = size(portfolio);
p = logical(portfolio(:));
while true
    pNew = p | any(stack(p, :), 1)';
    if isequal(pNew, p), break; end
    p = pNew;
end
portfolio = reshape(p, shape);
end
