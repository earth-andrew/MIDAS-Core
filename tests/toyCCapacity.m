function share = toyCCapacity(scale)
%toyCCapacity  Toy C's capacity shares (of each place's population), places
%   x livelihoods (Unskilled 1, Unskilled 2, Skilled, Ag 1, Ag 2, School).
%   Cities (1-2) have room for skilled work and school, towns (3-4) some,
%   rural places (5-8) farm. toyCCapacity(s) scales all shares by s.
if nargin < 1, scale = 1; end
city  = [0.6 0.4 0.25 0   0   0.2];
town  = [0.5 0.3 0.10 0.4 0.2 0.15];
rural = [0.4 0.15 0   0.6 0.3 0.1];
share = scale * [city; city; town; town; rural; rural; rural; rural];
end
