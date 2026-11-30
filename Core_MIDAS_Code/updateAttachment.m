function agent = updateAttachment(agent, socialShare, modelParameters)
%updateAttachment  (Step 10) One quarter of place attachment, 'exposure'
%   model (modelParameters.placeAttachmentModel, the default when
%   placeAttachmentFlag is 1).
%
%   The agent holds one attachment stock per place, A_i in [0, 1]. Every
%   source of attachment uses the same update, so no effect can come from
%   handling sources in different ways:
%
%       A_i <- A_i + g * e_i * (1 - A_i) - d * A_i
%
%   e_i is the agent's exposure to place i this quarter:
%       1                     at the place where the agent lives
%     + w_s * socialShare(i)  the share of the agent's total network tie
%                             strength located at place i, weighted by
%                             w_s = modelParameters.socialAttachmentWeight
%   so w_s = 1 means "all my ties are there" builds attachment as fast as
%   living there, and w_s = 0 (default) means birthplace and time lived
%   there only. Note: the network already pulls agents toward their ties'
%   places through information (what places pay is learned through the
%   network), so w_s > 0 partly double-counts that pull; keep it at 0
%   unless an experiment is about social attachment.
%
%   g and d come from half-lives in years (attachmentRates): from nothing,
%   living in a place takes attachHalfLifeYears to reach A = 1/2 (ignoring
%   decay); away from a place, A halves every forgetHalfLifeYears. Decay
%   applies everywhere, so a place lived in for good settles at
%   A* = g / (g + d) (0.80 with the defaults, 5 and 20 years).
%
%   Start: the first call sets A = 1 at the agent's current place and 0
%   elsewhere (initial agents: their starting place; newborns: their
%   birthplace), then applies the quarter's update.
%
%   socialShare: numLocations x 1 shares summing to 1 (or empty / all 0
%   when the agent has no ties). See placeTieShares.

numPlaces = numel(agent.currentPlaceAttachment);
if isempty(agent.attachmentStarted) || ~agent.attachmentStarted
    agent.currentPlaceAttachment = zeros(numPlaces, 1);
    agent.currentPlaceAttachment(agent.matrixLocation) = 1;
    agent.attachmentStarted = true;
end

exposure = zeros(numPlaces, 1);
exposure(agent.matrixLocation) = 1;
w = 0;
if isfield(modelParameters, 'socialAttachmentWeight'), w = modelParameters.socialAttachmentWeight; end
if w > 0 && ~isempty(socialShare)
    exposure = exposure + w * socialShare(:);
end

[g, d] = attachmentRates(modelParameters);
A = agent.currentPlaceAttachment(:);
A = A + g * exposure .* (1 - A) - d * A;
agent.currentPlaceAttachment = min(1, max(0, A));
end
