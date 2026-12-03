function agent = logDecision(agent, currentT, locationList, homePlace, chosenValue, bestBlockedValue, bestValueNoHome, heldAtStart, newLayers, trainingLayers, advancedLayers)
%logDecision  (measurement only; modelParameters.logDecisions) Classifies one
%   decision and appends a row to agent.decisionLog. Changes nothing else.
%   Regimes (one per decision, in this order of precedence):
%     1 voluntary mobility: the agent moved
%     2 involuntary immobility: it stayed, and an option at another place
%       that it could not afford was worth more than what it chose
%     3 voluntary immobility, stays by choice: it stayed, and without the
%       value of being at home (place attachment) another place's best
%       affordable option would have been worth more than home's
%     4 voluntary immobility, change in place: it stayed and changed the
%       livelihoods it holds
%     5 voluntary immobility, nothing better: it stayed and kept what it held
%   Row: [quarter, regime, moved, trapped elsewhere, trapped at home,
%         changed livelihoods, wealth, age, place decided at,
%         entered training, entered an advanced livelihood]
%   Training livelihoods have a finite maximum duration (school); advanced
%   ones need a completed prerequisite (Skilled after school, Unskilled 2
%   after Unskilled 1). Entering either is upskilling, wherever the agent is.
%   locationList(1) is the agent's place when it decided (homePlace);
%   bestBlockedValue and bestValueNoHome are per place in locationList.
away = locationList(:) ~= homePlace;
moved = agent.matrixLocation ~= homePlace;
trappedAway = any(bestBlockedValue(away) > chosenValue);
trappedHome = any(bestBlockedValue(~away) > chosenValue);
changed = any(logical(newLayers(:)') ~= logical(heldAtStart(:)'));
entered = logical(newLayers(:)') & ~logical(heldAtStart(:)');
enteredTraining = any(entered & trainingLayers(:)');
enteredAdvanced = any(entered & advancedLayers(:)');
stayByChoice = any(away) && max(bestValueNoHome(away)) > max(bestValueNoHome(~away));
if moved
    regime = 1;
elseif trappedAway
    regime = 2;
elseif stayByChoice
    regime = 3;
elseif changed
    regime = 4;
else
    regime = 5;
end
row = [currentT, regime, moved, trappedAway, trappedHome, changed, agent.wealth, agent.age, homePlace, enteredTraining, enteredAdvanced];
agent.decisionLog = [agent.decisionLog; row];
end
