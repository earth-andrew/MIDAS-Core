function [row, col] = geoCellOf(Z, refvec, lat, lon)
%geoCellOf  Row and column of the map cell containing each (lat, lon), for
%   a map Z referenced by a legacy referencing vector refvec = [cells per
%   degree, north edge latitude, west edge longitude]. Replaces the Mapping
%   Toolbox function setpostn, removed in recent MATLAB releases; same
%   result for points inside the map (row 1 is the north edge). Points
%   outside are moved to the nearest edge cell.
d = refvec(1);
row = floor((refvec(2) - lat) * d) + 1;
col = floor((lon - refvec(3)) * d) + 1;
row = min(max(row, 1), size(Z, 1));
col = min(max(col, 1), size(Z, 2));
end
