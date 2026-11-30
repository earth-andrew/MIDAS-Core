# MIDAS-Core

MIDAS is an agent-based model of migration and livelihood choice, written in MATLAB. Agents hold portfolios of
livelihoods at a place, remember the incomes they have seen, forecast from
that memory, and each decision quarter choose a multi-stage plan (what to do
now, what to save or train for, what to aspire to) at their own place or one
they know of, valued with prospect theory. Moving, entering livelihoods,
schooling and capacity limits all cost something; networks carry information
and income sharing. The model is described in the ODD+D protocol
(`ODD+D.md`; the 2018 version, `ODD+D_MIDAS_Nov27_2018.pdf`, describes the
model before the 2026 revision); `CHANGES.md` lists every change to the core
mechanisms in that revision.

Requires MATLAB (developed and tested on R2024a). The
Parallel Computing Toolbox is optional: `runToy` uses it when available.

## Quick start: the toy worlds

The toy worlds are small, synthetic versions of the benchmark setup and are
the place to start an experiment. Each has 8 places (2 nations x 2 regions x
2 districts), 200 agents and six livelihoods: unskilled wage work 1 and 2,
skilled work (needs school), farm 1 and farm 2 (farm 2 needs farm 1; farm
income is paid once a year) and school.

```matlab
results = runToy('toyA', 1:3);                                   % 3 seeds
results = runToy('toyA', 1, {'modelParameters.numCycles', 5});   % overrides
results.aggregate                                               % means over seeds
```

| Toy | What it is |
|---|---|
| `toyA` | Aspirations on (the main case) |
| `toyB` | Aspirations off |
| `toyC` / `toyCoff` | A world meant to move and upskill: two cities (higher wages, skilled jobs, no farming), two towns, four rural places (better farming, no skilled jobs), place-specific capacities, 2-year school; `toyCoff` has aspirations off |
| `twoLocation` | Two places: farming at home, wage work in the city |

`tests/toyConfig.m` defines them as lists of parameter overrides on top of
`readParameters.m`, so a new experiment is usually a new set of overrides:
any parameter in `readParameters.m` can be set by name, as in the example
above. `summarizeRun.m` turns one run's output into standard measures
(migration, income, inequality, occupations, trapped agents, mobility by
time in place, and the rule checks below).

To run a single simulation directly:

```matlab
addpath Core_MIDAS_Code Application_Specific_MIDAS_Code tests
rng(1, 'twister');
out = midasMainLoop(toyConfig('toyA'), 'my run');
s = summarizeRun(out);
```

## Folders

- `Core_MIDAS_Code/`: the model itself; integral to every application and
  not normally changed for one.
- `Application_Specific_MIDAS_Code/`: written or adapted for each
  application: parameters and their defaults (`readParameters.m`), the
  livelihoods and their incomes, costs and capacities
  (`createUtilityLayers.m`), demography (`buildDemography.m`), moving and
  remittance costs, consumption (`subsistenceNeed.m`).
- `tests/`: unit tests (`runtests('tests')`) and the toy worlds.
- `Data/`, `Calibration Testing/`, `Outputs/`: inputs and outputs of the
  Senegal application.
- `runMIDAS*.m`: run scripts of the earlier applications (one run, the
  experiments, the benchmarks). They predate the changes in `CHANGES.md` and
  may need their parameter settings updated.

## Building an application

Start from a toy and replace what the application needs to differ:

1. **Parameters.** Change defaults in `readParameters.m`, or pass overrides
   as the toys do. Every behaviour added since 2018 has a switch there
   (see `CHANGES.md`, "Options and defaults").
2. **Livelihoods.** `createUtilityLayers.m` sets each livelihood's income by
   place and quarter, access costs, time use, prerequisites, capacity and
   which livelihoods exist where (`layerUnavailable`).
3. **Map and people.** `buildWorld.m` builds the map (random, or from shape
   files with `createMapFromSHP.m`) and the population (`buildDemography.m`
   reads census-style population, mortality and fertility tables). Mortality,
   fertility and livelihood capacity (`capacityFile`) may change over time
   and by region: give values at time points in a `Year` column and they are
   interpolated (see `CHANGES.md`). The toy worlds use the random map;
   `tests/testDemography.m` builds a world from shape files and tables. Check
   an application's own data with the rule checks on.
4. **Consumption and shocks.** `subsistenceNeed.m` sets what each agent must
   spend per quarter (default none); `shockExperiment`, `shockNation`,
   `shockSteps` and `shockFactor` set a farm or all-sector income shock.

## Checking a run

Set `modelParameters.debugChecks = 1` (the toys do) to count, every quarter,
breaches of ten rules the model must keep: staying is always possible (I1),
access codes of held livelihoods are paid (I2), wealth is finite (I3), held
livelihoods exist where they are held (I4), prerequisites are held (I5),
plans are well formed (I6), no agent takes a blocked option (I7), capacity is
never exceeded (I8), experience grows one quarter at a time (I9) and no
option is valued NaN (I10). `summarizeRun` reports the totals, which should
be zero; `debugChecks = 2` stops at the first breach.

`modelParameters.logAgentPaths = 1` adds agent-level logs: the options each
agent faced at each decision, and every aspiration taken up, achieved or
abandoned (see `CHANGES.md`).

## Tests

```matlab
results = runtests('tests');
```

The test files are named after the stage of the 2026 revision that added
them (`testStep1` ... `testStep13`); `CHANGES.md` says what each stage
covers. Reference copies of rewritten functions (`*Reference.m`) check that
rewrites intended to leave results unchanged do so.
