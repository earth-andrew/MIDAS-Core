function share = readCapacityTable(file, locations, regionCol, stepYears, numLayers, layerNames)
%readCapacityTable  Capacity of each livelihood as a share of a place's
%   working-age population, by place and model step: places x livelihoods
%   x steps, NaN where the table says nothing (those livelihoods keep the
%   application's capacity). Columns: Livelihood (a number, or a name in
%   layerNames), Share, and optionally Year (interpolated in time by
%   interpInTime) and Region (a value of the map's regionCol, or 'all'; a
%   region's own rows override 'all' for that place). (30 Nov 2026)
if ispc
    T = readtable(file, 'UseExcel', false);
else
    T = readtable(file);
end
vn = T.Properties.VariableNames;
nRows = height(T);
if ismember('Region', vn)
    reg = strtrim(string(T.Region));
    reg(reg == "" | lower(reg) == "all") = "all";
else
    reg = repmat("all", nRows, 1);
end
hasYear = ismember('Year', vn);
if hasYear, yr = T.Year; else, yr = zeros(nRows, 1); end
if isnumeric(T.Livelihood)
    layer = T.Livelihood;
else
    [found, layer] = ismember(strtrim(string(T.Livelihood)), string(layerNames));
    if ~all(found)
        error('readCapacityTable:livelihood', '%s: unknown livelihoods: %s', file, strjoin(unique(string(T.Livelihood(~found))), ', '));
    end
end
if any(layer < 1 | layer > numLayers | layer ~= round(layer))
    error('readCapacityTable:livelihood', '%s: livelihood numbers must be 1 to %d', file, numLayers);
end
n = height(locations);
nT = 1; if hasYear, nT = numel(stepYears); end
placeIds = strings(n, 1);
if any(reg ~= "all")
    idCol = ['source_' regionCol];   % shape-file maps carry the region as source_<name>; other maps by its own name
    if ~ismember(idCol, locations.Properties.VariableNames), idCol = regionCol; end
    placeIds = string(locations.(idCol));
    unknown = setdiff(unique(reg(reg ~= "all")), placeIds);
    if ~isempty(unknown)
        error('readCapacityTable:region', '%s: regions not on the map: %s', file, strjoin(unknown, ', '));
    end
end
share = nan(n, numLayers, nT);
% 'all' rows first, then each region's rows over them
for pass = 1:2
    for l = unique(layer)'
        if pass == 1, groups = "all"; else, groups = unique(reg(reg ~= "all" & layer == l))'; end
        for g = groups
            rows = reg == g & layer == l;
            if ~any(rows), continue, end
            [years, ~, k] = unique(yr(rows));
            values = accumarray(k, T.Share(rows), [], @mean)';
            v = interpInTime(years', values, stepYears);
            v = repmat(v(:)', 1, nT / numel(v));
            if g == "all", places = 1:n; else, places = find(placeIds == g)'; end
            share(places, l, :) = repmat(reshape(v, 1, 1, nT), numel(places), 1, 1);
        end
    end
end
end
