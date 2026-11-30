function results = runToy(name, seeds, overrides)
%runToy  Runs a toy configuration for several seeds and summarizes each run.
%   results = runToy('toyA')                 seeds 1-10, in parallel if available
%   results = runToy('toyB', 1:3)
%   results = runToy('toyA', 1:10, {'modelParameters.numCycles', 2})
%   results.summaries{k} is summarizeRun's output for seeds(k).

if nargin < 2, seeds = 1:10; end
if nargin < 3, overrides = {}; end

repo = fileparts(mfilename('fullpath'));
addpath(fullfile(repo, 'Core_MIDAS_Code'));
addpath(fullfile(repo, 'Application_Specific_MIDAS_Code'));
addpath(fullfile(repo, 'tests'));
oldDir = cd(repo);
restoreDir = onCleanup(@() cd(oldDir));

n = numel(seeds);
summaries = cell(n, 1);
runtimes = zeros(n, 1);

useParallel = n > 1 && license('test', 'Distrib_Computing_Toolbox') == 1;
if useParallel
    try
        if isempty(gcp('nocreate'))
            parpool('Processes', min(n, feature('numcores')));
        end
    catch
        useParallel = false;
    end
end

if useParallel
    parfor k = 1:n
        [summaries{k}, runtimes(k)] = oneRun(name, seeds(k), overrides, repo);
    end
else
    for k = 1:n
        [summaries{k}, runtimes(k)] = oneRun(name, seeds(k), overrides, repo);
    end
end

results.name = name;
results.seeds = seeds;
results.overrides = overrides;
results.summaries = summaries;
results.runtimesSec = runtimes;
results.aggregate = aggregate(summaries);
end

function [s, runtime] = oneRun(name, seed, overrides, repo)
cd(repo);
rng(seed, 'twister');
inputs = toyConfig(name, overrides);
t0 = tic;
out = midasMainLoop(inputs, sprintf('%s seed %d', name, seed));
runtime = toc(t0);
s = summarizeRun(out);
s.seed = seed;
end

function a = aggregate(summaries)
% mean across seeds of the scalar metrics, and total invariant breaches
S = [summaries{:}];
a.meanMigrations = mean([S.meanMigrations]);
a.migrationsByQuarter = mean(vertcat(S.migrationsByQuarter), 1);
a.trappedShare = mean([S.trappedShare]);
W = [S.wealthFinal];
a.wealthFinal = struct('mean', mean([W.mean]), 'median', mean([W.median]), ...
    'p05', mean([W.p05]), 'p95', mean([W.p95]));
a.nNaNWealthFinal = sum([S.nNaNWealthFinal]);
a.savingStageShare = mean([S.savingStageShare]);
a.backCastMean = mean([S.backCastMean], 'omitnan');
a.occupancyMean = mean(vertcat(S.occupancyMean), 1, 'omitnan');
a.occupancyMax = max(vertcat(S.occupancyMax), [], 1);
names = {'I1', 'I2', 'I3', 'I4', 'I5', 'I6', 'I7', 'I8', 'I9', 'I10'};
for k = 1:numel(names)
    v = arrayfun(@(x) x.invariants.(names{k}), S);
    a.invariantTotals.(names{k}) = sum(v);
    a.invariantSeedsBroken.(names{k}) = sum(v > 0);
end
D = [S.denominators];
a.denominators = struct('decisions', sum([D.decisions]), 'moves', sum([D.moves]), ...
    'agentSteps', sum([D.agentSteps]));
end
