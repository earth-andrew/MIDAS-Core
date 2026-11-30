function blocked = exceedsCredit(wealth, movingCost, newCosts, paidAccessTotal, creditMultiplier)
%exceedsCredit  The credit rule (Step 7, F4/D6): an agent can borrow in
%   proportion to what it has invested in access costs. A candidate with new
%   costs is out of reach only if paying them would leave wealth below
%   -creditMultiplier * (access costs already paid). With creditMultiplier 0
%   this is a plain "no new debt" rule. A candidate with no new costs is
%   never blocked. (Before: wealth - costs < +creditMultiplier * paid, which
%   demanded a cushion that grew with investment, trapping the agents who
%   had invested most.)
cost = movingCost + newCosts;
blocked = cost > 0 && (wealth - cost < -creditMultiplier * paidAccessTotal);
end
