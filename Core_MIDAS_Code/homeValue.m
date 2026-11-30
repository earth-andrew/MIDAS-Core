function hv = homeValue(agent, place, N, modelParameters)
%homeValue  (Step 10) The non-monetary value per quarter of living at PLACE,
%   for the next N quarters, as an N x 1 column in income units:
%       homeValue = h * A_place
%   h = agent.homeValue (the worth of being fully at home, per quarter) and
%   A_place the agent's attachment there (updateAttachment). It is added to
%   each quarter's net amount in choosePortfolio, before the prospect-theory
%   value function, so it is valued and discounted exactly like income, and
%   it raises a place's value whatever its sign. The agent takes its
%   current attachment as given over the horizon.
%   Zero unless placeAttachmentFlag is 1 and placeAttachmentModel is
%   'exposure'.
hv = zeros(N, 1);
if attachmentModelIs(modelParameters, 'exposure') && ~isempty(agent.homeValue) && agent.homeValue ~= 0
    hv(:) = agent.homeValue * agent.currentPlaceAttachment(place);
end
end
