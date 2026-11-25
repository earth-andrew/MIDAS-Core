function mult = seasonMultiplierReference(uv, held, startT, accrued, L)
%seasonMultiplier  (Step 6b, D11) For a plan, the share of each seasonal
%   payout it would earn: layers x N, 1 where nothing is seasonal.
%   held (layers x N, logical): what the plan holds in each forecast period
%   (period 1 is quarter startT). accrued (1 x layers): effort already put in
%   at the plan's place this season. Walking forward, effort accrues while a
%   layer is held; at a payout quarter the payout is scaled by
%   min(1, effort / required) and the season starts again from zero.
[nL, N] = size(held);
mult = ones(nL, N);
sl = find(uv.seasonalLayer);
if isempty(sl), return; end
sl = sl(any(held(sl, :), 2));   % only seasonal layers the plan holds matter (others carry no weight)
if isempty(sl), return; end
acc = zeros(nL, 1);
acc(sl) = accrued(sl);
for p = 1:N
    q = mod(startT + p - 2, L) + 1;
    acc(sl) = acc(sl) + held(sl, p) .* uv.timeQs(sl, q);
    pays = sl(uv.payoffPattern(sl, q));
    for l = pays(:)'
        req = uv.effortRequired(l, q);
        if req > 0
            mult(l, p) = min(1, acc(l) / req);
        end
        acc(l) = 0;
    end
end
end
