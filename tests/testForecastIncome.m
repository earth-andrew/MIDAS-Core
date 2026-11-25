function tests = testForecastIncome
%testForecastIncome  The 20 Nov forecast changes: forecastIncome reproduces
%   its earlier version exactly when whole years may come from any past year
%   (forecastWholeYearsInMemory = 0); with whole years from memory only, the
%   forecast is built of whole remembered years with the same expected
%   values; aspirationForecast's seasonal means.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
repo = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
tc.TestData.oldDir = cd(repo);
tc.TestData.world = makeToyWorld('toyB', 1);
end

function teardownOnce(tc)
cd(tc.TestData.oldDir);
end

function testExactlyAsBeforeWithAnyPastYear(tc)
% random histories, knowledge, memory, horizon and quarter: same draws, same forecast
w = tc.TestData.world; uv = w.utilityVariables; mp = w.modelParameters;
mp.forecastWholeYearsInMemory = 0;
rng(21, 'twister');
uv.utilityHistory = rand(size(uv.utilityHistory)) * 10;
uv.utilityHistory(:, 4, mod(1:end, 4) ~= 2) = 0;                 % one seasonal livelihood
for k = 1:200
    agent = makeAgent(w, 1, [1 0 0 0 0 0], 50, []);
    agent.incomeLayersHistory = rand(size(agent.incomeLayersHistory)) < rand();
    agent.numPeriodsMemory = randi([2 24]);
    agent.numPeriodsEvaluate = randi([1 24]);
    t = randi([2 size(uv.utilityHistory, 3)]);
    loc = randi(size(uv.utilityHistory, 1));
    rng(1000 + k, 'twister'); a = forecastIncome(agent, uv, loc, t, mp);
    rng(1000 + k, 'twister'); b = forecastIncomeReference(agent, uv, loc, t, mp);
    verifyEqual(tc, a, b, sprintf('case %d (t %d, memory %d, horizon %d)', k, t, agent.numPeriodsMemory, agent.numPeriodsEvaluate));
end
end

function testWholeYearsComeFromMemory(tc)
% each past year has its own signature (income = 100*year + quarter of year);
% memory holds the last 2 whole years; full knowledge. Every whole-year block
% of the forecast is one of those 2 remembered years, intact
w = tc.TestData.world; uv = w.utilityVariables; mp = w.modelParameters;
mp.forecastWholeYearsInMemory = 1;
T = size(uv.utilityHistory, 3);
year = ceil((1:T) / 4); qoy = mod((1:T) - 1, 4) + 1;
uv.utilityHistory(:, :, :) = repmat(reshape(100 * year + qoy, 1, 1, T), size(uv.utilityHistory, 1), size(uv.utilityHistory, 2));
agent = makeAgent(w, 1, [1 0 0 0 0 0], 50, []);
agent.numPeriodsMemory = 8;
agent.numPeriodsEvaluate = 12;
t = 41;                                                   % remembered: quarters 33-40 = years 9 and 10
for k = 1:50
    f = forecastIncome(agent, uv, 1, t, mp);
    for y = 1:3
        block = f(1, (y - 1) * 4 + 1:y * 4);
        verifyTrue(tc, isequal(block, 100 * 9 + (1:4)) || isequal(block, 100 * 10 + (1:4)), sprintf('draw %d year %d: %s', k, y, mat2str(block)));
    end
end
end

function testSameExpectedValuesAsBefore(tc)
% with full knowledge, whole years from memory average to the mean of the
% remembered quarters of the same season (unbiased). The earlier method
% (forecastWholeYearsInMemory = 0) is not: most whole-year draws came back
% empty and were refilled by gap-filling blocks, whose continuation quarters
% follow their start quarter rather than being drawn for themselves, and
% blocks starting late in memory are cut short at the present; this test
% found it about 6% low in one period. Kept as a check on the new default.
w = tc.TestData.world; uv = w.utilityVariables; mp = w.modelParameters;
rng(5, 'twister');
uv.utilityHistory = rand(size(uv.utilityHistory)) * 10;
agent = makeAgent(w, 1, [1 0 0 0 0 0], 50, []);
agent.numPeriodsMemory = 12; agent.numPeriodsEvaluate = 8;
t = 40; window = 28:39;
expected = zeros(1, 8);
for k = 1:8
    s = mod(t - 1 + k, 4);
    expected(k) = mean(squeeze(uv.utilityHistory(1, 1, window(mod(window, 4) == s))));
end
for flag = 1
    mp.forecastWholeYearsInMemory = flag;
    acc = zeros(1, 8);
    for k = 1:3000
        f = forecastIncome(agent, uv, 1, t, mp); acc = acc + f(1, :);
    end
    verifyEqual(tc, acc / 3000, expected, 'AbsTol', 0.25, sprintf('forecastWholeYearsInMemory %d', flag));
end
end

function testAspirationSeasonalMeans(tc)
w = tc.TestData.world; uv = w.utilityVariables; mp = w.modelParameters;
T = size(uv.utilityHistory, 3);
uv.utilityHistory(:) = 0;
uv.utilityHistory(2, 3, :) = reshape(1:T, 1, 1, T);      % place 2, skilled: income = t
uv.utilityHistory(2, 4, mod(1:T, 4) == 2) = 40;          % place 2, farm: pays in season 2 only
uv.utilityHistory(3, 1, 37) = 7;                         % place 3, unskilled: 7 in quarter 37
agent = makeAgent(w, 1, [1 0 0 0 0 0], 50, []);
agent.numPeriodsMemory = 8; agent.numPeriodsEvaluate = 6;
agent.incomeLayersHistory(:) = false;
agent.incomeLayersHistory(2, 3, 33:40) = true;           % skilled known in all of memory
agent.incomeLayersHistory(2, 4, 33:40) = true;           % farm known in all of memory
agent.incomeLayersHistory(3, 1, 37) = true;              % place 3: one quarter of unskilled
t = 41;
f = aspirationForecast(agent, uv, t, mp);
% skilled at place 2: period k is quarter 40 + k; mean of the two remembered quarters of its season
for k = 1:6
    s = mod(40 + k, 4);
    rem = 33:40; rem = rem(mod(rem, 4) == s);
    verifyEqual(tc, f(2, 3, k), mean(rem), 'AbsTol', 1e-12);
end
% the farm stays lumpy: 40 in its season, 0 otherwise
verifyEqual(tc, squeeze(f(2, 4, :))', 40 * (mod(40 + (1:6), 4) == 2), 'AbsTol', 1e-12);
% place 3 unskilled: known in one season only, so the other seasons fall back to that mean
verifyEqual(tc, squeeze(f(3, 1, :))', 7 * ones(1, 6), 'AbsTol', 1e-12);
% nothing known: 0
verifyEqual(tc, squeeze(f(1, 2, :))', zeros(1, 6));
end
