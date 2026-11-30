function tests = testStep7
%testStep7  Step 7: the credit rule (F4/D6). Agents can borrow in
%   proportion to the access costs they have already paid.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
end

function testBorrowingInProportionToInvestment(tc)
% creditMultiplier 0.3, paid 100, new cost 5: the floor is -30
verifyFalse(tc, exceedsCredit(-20, 0, 5, 100, 0.3));   % -25 >= -30: allowed
verifyTrue(tc, exceedsCredit(-28, 0, 5, 100, 0.3));    % -33 <  -30: blocked
verifyFalse(tc, exceedsCredit(-25, 0, 5, 100, 0.3));   % exactly at the floor: allowed
end

function testMovingCostCounts(tc)
verifyTrue(tc, exceedsCredit(-20, 6, 5, 100, 0.3));    % -31 < -30
end

function testNoNewDebtWhenMultiplierZero(tc)
verifyFalse(tc, exceedsCredit(5, 0, 5, 100, 0));       % 0 >= 0
verifyTrue(tc, exceedsCredit(4.99, 0, 5, 100, 0));
end

function testMoreInvestmentLoosensCredit(tc)
% the old rule did the reverse: the more paid, the larger the cushion needed
verifyTrue(tc, exceedsCredit(10, 0, 20, 10, 0.3));     % floor -3, would be -10
verifyFalse(tc, exceedsCredit(10, 0, 20, 100, 0.3));   % floor -30
end

function testNoNewCostsNeverBlocked(tc)
verifyFalse(tc, exceedsCredit(-1000, 0, 0, 0, 0));
verifyFalse(tc, exceedsCredit(-1000, 0, 0, 100, 0.3));
end
