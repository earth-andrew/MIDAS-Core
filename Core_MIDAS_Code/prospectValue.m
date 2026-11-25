function v = prospectValue(x, gainCurvature, lossCurvature, lossAversion)
%prospectValue  Prospect-theory value of net amounts x, measured from the
%   reference point 0 (Kahneman & Tversky 1979; Tversky & Kahneman 1992):
%
%       v(x) =  x ^ gainCurvature                    for x >= 0
%       v(x) = -lossAversion * (-x) ^ lossCurvature  for x <  0
%
%   gainCurvature (alpha, 0 < alpha <= 1): diminishing sensitivity to gains;
%       smaller is more risk-averse over gains. MIDAS sets alpha = 1 - rValue.
%   lossCurvature (beta, 0 < beta <= 1): diminishing sensitivity to losses.
%       beta = 1 counts losses in proportion to their size; small beta makes
%       every loss look alike (a quarter 40 short barely worse than 5 short).
%   lossAversion (lambda >= 1): losses weigh lambda times as much as gains
%       of the same size (MIDAS: -agent.prospectLoss).
%   In MIDAS, x is a quarter's net amount: income - subsistence need - any
%   costs paid that quarter (+ sharing in), so the reference point is
%   "covering needs". Works elementwise on arrays.
v = zeros(size(x));
gain = x >= 0;
v(gain) = x(gain) .^ gainCurvature;
v(~gain) = -lossAversion * (-x(~gain)) .^ lossCurvature;
end
