function [lat, lon] = geoCellCenter(Z, refvec, row, col)
%geoCellCenter  Latitude and longitude of the centre of map cells (row, col),
%   for a map Z referenced by a legacy referencing vector refvec = [cells
%   per degree, north edge latitude, west edge longitude]. Replaces the
%   Mapping Toolbox function setltln, removed in recent MATLAB releases.
%   Z is unused; kept so calls read like the function it replaces.
d = refvec(1);
lat = refvec(2) - (row - 0.5) / d;
lon = refvec(3) + (col - 0.5) / d;
end
