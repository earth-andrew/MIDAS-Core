function agent = gainExperience(agent, utilityVariables, modelParameters, indexT)
%gainExperience  One quarter of experience in every livelihood the agent
%   holds now, then any certifications that earns (experience of at least
%   max(1, minimum duration)). Called each quarter when income is paid
%   (Step 2, M2; before, experience only grew in quarters when the agent
%   made a decision, inside trainingTracker).

numLayers = size(utilityVariables.utilityHistory, 2);
held = logical(agent.currentPortfolio(1, 1:numLayers))';
agent.experience = agent.experience + held;
wasTrained = agent.training;
certified = agent.experience >= max(1, utilityVariables.utilityDuration(:, 1));
agent.training = agent.training | certified;
if agent.training(modelParameters.educationLayer) && ~wasTrained(modelParameters.educationLayer)
    agent.diploma = [agent.diploma indexT];
end
end
