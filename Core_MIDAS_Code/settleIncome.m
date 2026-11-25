function [amountToShare, wealthChangeBeforeSharing] = settleIncome(income, need, incomeShareFraction)
%settleIncome  (Step 7b, D10) An agent shares a fraction of its income above
%   its subsistence need (none if income falls short), and its wealth
%   changes by income - need before what it shares out is deducted.
%   INCOME includes what was shared in to it this quarter.
amountToShare = max(0, income - need) * incomeShareFraction;
wealthChangeBeforeSharing = income - need;
end
