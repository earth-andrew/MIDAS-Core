function nExpected = capacityAt(cs, t, workingAge)
%capacityAt  Capacity of each livelihood at each place in model step t
%   (places x livelihoods), from the capacity schedule cs built in
%   buildWorld: share x working-age population where the capacity table
%   gives a share; elsewhere the application's capacity, scaled by the
%   place's working-age population against its expected starting one when
%   cs.followsPopulation is set. workingAge is the population to use
%   (places x 1): the expected starting one, or the current one.
ratio = 1;
if cs.followsPopulation
    ratio = workingAge(:) ./ max(cs.expectedWorkingAge(:), eps);
end
nExpected = cs.baseCapacity .* ratio;
S = cs.share(:, :, min(t, size(cs.share, 3)));
fromTable = workingAge(:) .* S;
given = ~isnan(S);
nExpected(given) = fromTable(given);
nExpected = floor(nExpected);
end
