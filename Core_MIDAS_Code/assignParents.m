function child = assignParents(child, mother, agentList, aliveList, modelParameters, agentParameters)
%assignParents  (7 Dec 2026; modelParameters.parentSchoolSupport) Gives a
%   child a mother and a father, who may later pay for its schooling
%   (schoolCostSplit). There are no households: a father is a man who is
%   simply named, and parents need not live together or with the child.
%   mother: the agent who gave birth, or [] for a child alive at the start
%   (then a woman is chosen as below). Each parent is an adult (at least
%   ageDecision older than the child), alive, of the right sex, living where
%   the child lives; people in the mother's network come first, then anyone
%   in the place. No candidate: that parent is missing.
%   Also draws, once per child, the father's share of school costs
%   (fatherCostShareMean, fatherCostShareSD, kept within 0-1) and whether
%   the family will pay for schooling at all (parentSupportWillingness,
%   a probability).
%   Gender codes: 1 male, 2 female.
if isempty(mother)
    mother = pickParent(child, 2, [], agentList, aliveList, modelParameters);
end
father = pickParent(child, 1, mother, agentList, aliveList, modelParameters);
child.mother = mother;
child.father = father;
child.motherID = NaN; if ~isempty(mother), child.motherID = mother.id; end
child.fatherID = NaN; if ~isempty(father), child.fatherID = father.id; end
child.fatherCostShare = min(1, max(0, agentParameters.fatherCostShareMean + randn() * agentParameters.fatherCostShareSD));
child.parentsWilling = rand() < agentParameters.parentSupportWillingness;
end

function parent = pickParent(child, gender, mother, agentList, aliveList, modelParameters)
% a random eligible adult of this gender: from the mother's network if any
% is eligible there, otherwise from everyone alive in the child's place
parent = [];
minAge = child.age + modelParameters.ageDecision;
eligible = @(a) a.TOD < 0 && a.gender == gender && a.age >= minAge && a.matrixLocation == child.matrixLocation && a.id ~= child.id;
if ~isempty(mother) && ~isempty(mother.network)
    net = mother.network;
    ok = arrayfun(eligible, net);
    if any(ok)
        idx = find(ok);
        parent = net(idx(randi(numel(idx))));
        return
    end
end
alive = agentList(find(aliveList));
ok = arrayfun(eligible, alive);
if any(ok)
    idx = find(ok);
    parent = alive(idx(randi(numel(idx))));
end
end
