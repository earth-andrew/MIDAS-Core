function shares = placeTieShares(network, ids, locations, numPlaces)
%placeTieShares  (Step 10) For each living agent, the share of its total
%   network tie strength located at each place: a numel(ids) x numPlaces
%   matrix whose rows sum to 1 (or 0 for an agent with no ties). Ties are
%   network(ids, ids); locations(k) is agent ids(k)'s place. Used for the
%   social part of attachment exposure (updateAttachment).
W = network(ids, ids);
P = sparse(1:numel(ids), locations(:), 1, numel(ids), numPlaces);
S = W * P;
total = sum(S, 2);
total(total == 0) = 1;
shares = full(S ./ total);
end
