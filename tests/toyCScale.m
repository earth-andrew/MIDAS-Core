function scale = toyCScale()
%toyCScale  Toy C's income scale by place and livelihood (places x
%   Unskilled 1, Unskilled 2, Skilled, Ag 1, Ag 2, School): cities (1-2)
%   wages x1.5, skilled x2, no farming; towns (3-4) wages x1.2, skilled
%   x1.4, farming x0.8; rural (5-8) wages x0.8, no skilled work, farming x1.3.
city  = [1.5 1.5 2.0 0   0   1];
town  = [1.2 1.2 1.4 0.8 0.8 1];
rural = [0.8 0.8 0   1.3 1.3 1];
scale = [city; city; town; town; rural; rural; rural; rural];
end
