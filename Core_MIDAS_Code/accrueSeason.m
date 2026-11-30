function share = accrueSeason(agent, uv, held, loc, quarterNow)
%accrueSeason  (Step 6b, D11) One quarter of seasonal effort for AGENT at
%   LOC holding HELD (1 x layers, logical) in model quarter quarterNow.
%   Adds the effort of held seasonal livelihoods to agent.effortAccrued(loc,:);
%   for livelihoods paying out this quarter, returns the share of the
%   payout earned, min(1, effort here / effort required), and starts their
%   season again (everywhere). share is 1 for everything else. AGENT is a
%   handle, so its effortAccrued is updated in place.
nL = numel(held);
share = ones(1, nL);
grow = held(:)' & uv.seasonalLayer;
agent.effortAccrued(loc, grow) = agent.effortAccrued(loc, grow) + uv.timeQs(grow, quarterNow)';
paysNow = uv.seasonalLayer & uv.payoffPattern(:, quarterNow)';
for l = find(paysNow)
    req = uv.effortRequired(l, quarterNow);
    if req > 0
        share(l) = min(1, agent.effortAccrued(loc, l) / req);
    end
end
agent.effortAccrued(:, paysNow) = 0;
end
