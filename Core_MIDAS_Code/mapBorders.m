function border = mapBorders(unitMap)
%mapBorders  Cells on a boundary between administrative units in one level
%   of the map (unitMap: the unit each cell belongs to): a cell is a border
%   cell when the cell to its right or below belongs to another unit. Used
%   only to draw the map. (Replaces edge/bwmorph, 30 Nov 2026, so building
%   a map needs no Image Processing Toolbox.)
border = false(size(unitMap));
border(:, 1:end-1) = unitMap(:, 1:end-1) ~= unitMap(:, 2:end);
border(1:end-1, :) = border(1:end-1, :) | unitMap(1:end-1, :) ~= unitMap(2:end, :);
end
