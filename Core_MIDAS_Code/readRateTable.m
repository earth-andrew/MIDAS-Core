function [points, rates] = readRateTable(file, kind, locations, regionCol, stepYears)
%readRateTable  A mortality or fertility table, by age bin and optionally by
%   year and region, as rates for every place and model step.
%   kind 'survival': columns MaxAge, Male, Female (annual probability of
%     death; each row covers whole years from the previous row's MaxAge + 1,
%     the first from 0); rates is places x 2*bins x 2 (sex) x steps, the
%     annual probability of surviving.
%   kind 'fertility': columns MinAge, MaxAge, Births (per 1000 women a
%     year); rates is places x 2*bins x steps, births per woman a year.
%   Optional columns: Year (time points, interpolated in time by
%   interpInTime; without it the table is constant and rates has one step)
%   and Region (a value of the map's regionCol, or 'all'; a region's own
%   rows override the 'all' rows for that place). Each row applies across
%   its whole age bin (ageBinSteps). Every year and region must use the
%   same age bins.
%   (30 Nov 2026; before, tables were national and constant.)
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
n = height(locations);
regions = unique(reg);
placeIds = strings(n, 1);
if any(regions ~= "all")
    idCol = ['source_' regionCol];   % shape-file maps carry the region as source_<name>; other maps by its own name
    if ~ismember(idCol, locations.Properties.VariableNames), idCol = regionCol; end
    placeIds = string(locations.(idCol));
    unknown = setdiff(regions(regions ~= "all"), placeIds);
    if ~isempty(unknown)
        error('readRateTable:region', '%s: regions not on the map: %s', file, strjoin(unknown, ', '));
    end
end
points = [];
series = cell(numel(regions), 1);
for r = 1:numel(regions)
    rows = reg == regions(r);
    years = unique(yr(rows))';
    vals = [];
    for y = 1:numel(years)
        sub = sortrows(T(rows & yr == years(y), :), 'MaxAge');
        switch kind
            case 'survival'
                maxAge = sub.MaxAge';
                low = [0 maxAge(1:end-1) + 1];
                [p, vm] = ageBinSteps(low, maxAge, 1 - sub.Male');
                [~, vf] = ageBinSteps(low, maxAge, 1 - sub.Female');
                v = [vm; vf];
            case 'fertility'
                [p, v] = ageBinSteps(sub.MinAge, sub.MaxAge, sub.Births' / 1000);
        end
        if isempty(points)
            points = p;
        elseif ~isequal(size(p), size(points)) || any(abs(p - points) > 1e-9)
            error('readRateTable:bins', '%s: every year and region must use the same age bins', file);
        end
        vals = cat(3, vals, v);
    end
    if hasYear
        series{r} = interpInTime(years, vals, stepYears);
    else
        series{r} = vals;
    end
end
nT = max(cellfun(@(x) size(x, 3), series));
for r = 1:numel(series)
    if size(series{r}, 3) == 1 && nT > 1, series{r} = repmat(series{r}, 1, 1, nT); end   % a constant region in a time-varying table
end
nSex = size(series{1}, 1);
isAll = find(regions == "all");
rates = nan(n, numel(points), nSex, nT);
for i = 1:n
    r = find(regions == placeIds(i) & placeIds(i) ~= "", 1);
    if isempty(r), r = isAll; end
    if isempty(r)
        error('readRateTable:missing', '%s: no rows for place %s and no ''all'' rows', file, placeIds(i));
    end
    rates(i, :, :, :) = permute(series{r}, [4 2 1 3]);
end
if strcmp(kind, 'fertility')
    rates = reshape(rates, n, numel(points), nT);
end
end
