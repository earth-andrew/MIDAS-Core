function mult = seasonMultiplier(uv, held, startT, accrued, L)
%seasonMultiplier  (Step 6b, D11) For a plan, the share of each seasonal
%   payout it would earn: layers x N, 1 where nothing is seasonal.
%   held (layers x N, logical): what the plan holds in each forecast period
%   (period 1 is quarter startT). accrued (1 x layers): effort already put in
%   at the plan's place this season. Effort accrues while a layer is held;
%   at a payout quarter the payout is scaled by min(1, effort / required)
%   and the season starts again from zero. Vectorised per layer (the loop
%   version is tests/seasonMultiplierReference.m).
[nL, N] = size(held);
mult = ones(nL, N);
sl = find(uv.seasonalLayer);
if isempty(sl), return; end
sl = sl(any(held(sl, :), 2));   % only seasonal layers the plan holds matter (others carry no weight)
if isempty(sl), return; end
q = mod(startT + (0:N - 1) - 1, L) + 1;          % model quarter of each period
for l = sl(:)'
    effort = held(l, :) .* uv.timeQs(l, q);       % effort put in each period
    pays = uv.payoffPattern(l, q);                 % payout periods
    season = [0 cumsum(pays(1:end - 1))];          % 0 = the season already under way
    cs = cumsum(effort);
    % effort within each period's season: cumulative effort minus the
    % cumulative effort at the end of the previous season
    ends = find(pays);
    before = [0 cs(ends)];                         % cs at the end of season k-1, for k = 0, 1, ...
    within = cs - before(season + 1);
    within(season == 0) = within(season == 0) + accrued(l);
    req = uv.effortRequired(l, q(pays));
    share = ones(1, numel(ends));
    has = req > 0;
    share(has) = min(1, within(ends(has)) ./ req(has));
    mult(l, ends) = share;
end
end
