# Changes to MIDAS-Core, November 2026

A review of the core model in November 2026 found and fixed faults in how
agents choose, pay for and value their plans, built a set of design changes,
and added tests. This file lists them. Code comments refer to the labels used
here: **F** faults reported in an external review of the code, **M** further
faults found while fixing them, **D** design decisions, **I** the rule checks
(see README), and **Step N** the stage of the revision in which a change was
made (the tests are named after the stages).

Results are not comparable with runs of earlier versions: several faults
changed behaviour, and the defaults changed (see "Options and defaults").
The Bangladesh calibration was made with the earlier code.

## Summary

- **Choices are now feasible and paid for.** Agents no longer take blocked
  options, always can stay, pay the access costs of what they choose (and of
  the place they choose), and do not enter livelihoods that are full.
  Much of the background migration in earlier runs came from these faults.
- **Valuation.** Each quarter's net amount (income − need − costs + sharing
  in) is valued once with a prospect-theory value function, gains and losses
  both curved at about 0.88 by default, and discounted.
- **Forecasts come only from memory**, aligned with the calendar.
- **Seasonal income must be earned**: a once-a-year harvest pays the share of
  the season the agent worked at that place.
- **Place attachment rebuilt** as one stock per place, grown by living there,
  valued as a home value (off by default).
- **New options**: consumption need, credit tied to sunk costs, inert
  children, shock settings, agent-level logs, rule checks.
- **Tests**: unit tests for every fix, and ten rule checks counted every
  quarter.

## Demographic inputs (30 November 2026)

A test of the data path (a Senegal map from shape files, with population,
mortality and fertility files; `tests/testDemography.m`) found four problems:

| | What was wrong | What the code does now |
|---|---|---|
| Shape-file maps | `createMapFromSHP` and `visualizeMap` used `setpostn` and `setltln`, removed from recent Mapping Toolbox releases, so no shape-file map could be built | The same calculations in `geoCellOf` and `geoCellCenter` |
| Starting sex | The share of men in a region was applied as the share of women | Men are drawn with the region's share of men |
| Age bins in rate tables | Each mortality or fertility rate was placed at its bin's upper age and interpolated between bins: mortality at ages 1-4 came out about 5 times the table's rate (the infant rate leaked in), and fertility ramped up from zero across ages 15-19 | Each row applies across its whole age bin (`ageBinSteps`) |
| Age bins in population files | A bin X_Y was taken to end at age Y, so agents were drawn about a year too young | Bins end at Y + 1 |

With the fixes, simulated deaths and births match the tables within sampling
noise. `agentSummary` now also records each agent's age, sex and time of birth.
The Senegal population extract in `Data/` is corrupted (counts have lost their
decimal points) and should not be used; the test uses a synthetic file,
`tests/data/synthetic_pop_senegal.csv`.

## Inputs that change over time (30 November 2026)

Mortality, fertility and the capacity of each livelihood can now change over
time and differ by region. Without the new columns or options, runs are
identical to before (checked on two toy worlds).

- **Rule.** A table may give values at time points (a `Year` column). Values
  are interpolated linearly between points and held constant before the first
  and after the last (`interpInTime`). A sudden change (a shock) is written as
  two time points a step apart. `simulationStartYear` (default 0) is the year
  of step 1, so tables can use calendar years.
- **Regions.** A `Region` column names a region in the map's
  `regionIDColumn` (default `ADM2_PCODE`), or `all`. A region's own rows
  override the `all` rows; an unknown region is an error.
- **Mortality and fertility** (`readRateTable`). The same files as before,
  with optional `Year` and `Region` columns.
- **Capacity** (`capacityFile`, `readCapacityTable`). Columns `Livelihood`
  (number or name), `Share` (capacity as a share of a place's working-age
  residents), optional `Year` and `Region`. Livelihoods the table omits keep
  the capacity set in `createUtilityLayers`. With
  `capacityFollowsPopulation` = 1, capacity also follows each place's
  working-age population each quarter (`capacityAt`).
- **Layoffs** (`applyLayoffs`). When a hard-capped livelihood (skilled work,
  school) shrinks below the number holding it, the excess holders lose it at
  the start of the quarter. `layoffRule` chooses who: `random` (default) or
  `seniority` (least experience in that livelihood goes first). Outputs gain
  `layoffs` and `capacity` (place × livelihood × step) when a capacity
  schedule is used.

Base incomes were already free to change by place and quarter: the
application sets them in `createUtilityLayers`.

Tests: `tests/testTimeVarying.m`.

## No toolboxes needed (30 November 2026)

Building a world no longer needs the Image Processing or Statistics and
Machine Learning toolboxes (MATLAB installations on clusters often lack
them): region borders, used only to draw the map, come from `mapBorders`;
distances between places are computed directly; random picks use `randi`,
as `datasample` did, so runs are unchanged. Shape-file maps still need the
Mapping Toolbox (`shaperead`).

## Applying before moving; decision and move logs (3 December 2026)

Experiments with many more movers than the toys found most moves were short
hops between neighbouring places to chase school or Skilled places, and that
about 70% of them arrived to find the place already taken: agents rank plans
on last quarter's openings, many chase the same places in the same quarter,
and live occupancy is checked only on arrival (D7). Most such moves were
later reversed.

- **`confirmCappedEntry`** (default 1 from 3 December 2026; 0 restores the
  check on arrival). An agent applies before acting: its affordable plans everywhere are tried best first,
  and the first whose newly entered capped livelihoods all have a free place
  now is taken (`confirmedChoice`); a plan needing a full place is passed over
  before any move or payment. In 100 paired replicates of a 16-place,
  600-agent world it cut annual migration from 37% to 12% of agents, removed
  refused arrivals, cut moves between rural places by about 90%, and raised
  wealth.
- **Measurement only** (each tested to leave runs unchanged):
  `logDecisions` classifies every decision (`logDecision`: voluntary
  mobility, involuntary immobility, staying by choice, change in place,
  nothing better; upskilling flags) and `summarizeRun` reports counts by
  place, year, memory, home value, wealth and age, and per-agent histories
  (which strategies each agent used, transitions between them);
  `logMoves` records each move's expected and realised income and whether
  entry was refused on arrival; `snapshotSteps` records every living agent's
  state at chosen steps (`agentSnapshot`).
- **`farmPayoutQuarters`** (toys): farm income paid in 1 (Q4, default), 2 or
  all 4 quarters, the year's total unchanged.

Tests: `tests/testDecisionLog.m`.

## Parents pay for schooling (7 December 2026)

Experiments found that waiving a school fee entirely raised schooling far
more than any lower fee did: youth with no wealth of their own, often in debt
from their consumption needs, could not pay even a token fee under the credit
rule (a young agent has paid no access costs, so it can borrow nothing). In
reality parents pay. MIDAS has no households, so parents are named rather
than modelled as a family that decides together.

- **`parentSchoolSupport`** (default 1 from 7 December 2026; 0: children pay
  their own, as before). Each child gets a mother (the agent who gave birth)
  and a named father, a random adult man where the child lives, from the
  mother's network if there is one (`assignParents`). Children alive at the
  start get an adult woman and man from their place. Parents need not live
  together or with the child.
- For a child younger than `parentSupportAge` (25), the access costs of
  training livelihoods (school) are paid by its parents: the father pays the
  child's `fatherCostShare` (drawn per child: `fatherCostShareMean` 0.5,
  `fatherCostShareSD` 0.25) and the mother the rest, each only if the credit
  rule lets them; if one cannot or has died, the other pays it all if they
  can; if neither can, the child pays (`schoolCostSplit`). A child's family
  pays at all with probability `parentSupportWillingness` (1). The child's
  choice values costs its parents would pay as costing it nothing. Other
  costs (land, moving) are always the agent's own.
- Parents pay whenever they can; they do not weigh the payment against their
  own plans. Joint family decisions could be built on these links later.
- `agentSummary` gains `motherID`, `fatherID`, `paidForChildren` (school costs
  paid for one's children) and `schoolPaidByParents`.
- `educationCost` may be one value per place (e.g. fees waived in some places).

Tests: `tests/testParentSupport.m`.

## Faults fixed

| | What was wrong | What the code does now |
|---|---|---|
| F1 | With every option blocked, an agent took a −Inf option and could move | Stays when no place has a finite value; ties broken among finite values only |
| F2 | Forecast seasons misaligned with the calendar | Forecast period 1 is this quarter (D8); seasons aligned; memory window applied |
| F3, F3b | The chosen plan's access codes were trimmed away, so access was never paid; costs read from the wrong candidate | Each candidate's own codes (`candidateAccessCodes`), paid once |
| F4 | Credit demanded a cushion growing with investment | Borrow up to `creditMultiplier` × access costs already paid (D6) |
| F5 | The current plan could be dropped, so staying was not always possible | At home the current plan is always a candidate (D4) |
| F6 | Initial plans had no footer, so durations were written into livelihood columns | Plans are structs of stages (D9) |
| F7 | Congestion used one capacity for all places | Each place's own capacity |
| F8 | Capacity checked against last quarter's counts | Live counts as agents decide (D7) |
| F9 | Children held livelihoods; newborns' livelihoods ignored location | Location filter (D5); `childrenInert` |
| F10 | Sharing gave NaN wealth when network strengths were 0, hidden by `omitnan` | Nothing shared then (M14) |
| F11 | A stayer could lose a held livelihood when capacity was full | Capacity checked only on new entries |
| F12 | A try/catch hid failures in the capacity mask | Removed |
| F13 | The trapped flag depended on the order places were checked | Set once, after all places |
| F14 | Codes paid were the best-sorted place's, not the chosen one's | The chosen place's |
| F15 | The back-cast compared savings with a cost-table index | Real entry costs per place (`layerEntryCosts`) |
| F16 | Saving time could be wrong, Inf or NaN; stage lengths did not sum to the horizon | Saving time from the real shortfall; `normalizePlanDurations` |
| F17 | The recalculated selectable set ignored the one passed in | Intersected |
| F18–F20 | Demography rows mixed file and map order; the male total was overwritten | File order, mapped to regions once |
| F21 | Plan keys (`bi2de`) collided above 53 livelihoods and needed a toolbox | Keys from the whole plan (`planKey`, D3) |
| F22 | Outputs over 2 GB could not be saved | Saved with `-v7.3` |
| M1 | The income estimate in `createPortfolio` read the wrong place | The evaluated place |
| M2 | Experience grew only in decision quarters | Every quarter, for every living agent (D2) |
| M3 | Duplicate plans judged on the first stage | On the whole plan |
| M4 | This quarter's unpaid income read as 0 in forecasts | Never used |
| M5 | Attachment could lower a place's value when the value was negative | `placeAttachmentAdditive` option |
| M6 | The Override folder was shadowed by Core | Removed |
| M7 | Back-cast proportion 0/0 | 0 |
| M8 | No selectable livelihood gave a malformed plan | A valid empty plan |
| M9 | Fill-up always took the lowest-numbered livelihood | Random draw |
| M10 | Income floor wrong when uncrowded or at zero capacity | Uncrowded pays base; capacity 0 pays 0 |
| M11 | A mover lost sight of home when its value was negative | Anchor places always re-evaluated (`keepAnchorLocations`) |
| M12 | Random draws and starting plans ignored prerequisites | Prerequisites stacked or completed |
| M13 | rValue ≥ 1 gave NaN values | rValue bounded to [0, 1 − ε] (I10) |
| M14 | Sharing over fully decayed links gave NaN wealth | Those links skipped |
| M15 | Options valued as if entry were certain | Weighted by the chance of getting in |

## Design decisions

| | Decision | What the code does |
|---|---|---|
| D1 | How later plan stages are charged | First stage's costs now; an aspiration's costs discounted to the quarter it starts |
| D2 | Who gains experience | Every living agent, every quarter |
| D3 | When two candidates are the same | Only when the whole plan matches |
| D4 | Staying must always be possible | Current plan always a candidate at home, charged only unpaid codes, never credit-blocked |
| D5 | Which livelihoods exist where | `layerAvailable` filters starts, newborns, draws and candidates |
| D6 | Credit | Borrow up to `creditMultiplier` × access costs paid; blocks new spending only |
| D7 | Capacity counts | Live counts as agents decide; expectations a quarter behind |
| D8 | Forecast timing | Period 1 is the quarter being decided |
| D9 | Plan structure | Plans are structs of stages: layers, duration, aspiration flag, location |
| D10 | Consumption | `subsistenceNeed` hook; wealth changes by income − need − shared out; plans valued net of need |
| D11 | Seasonal income must be earned | Effort accrues by place; a payout pays the share of the season worked there |
| D12 | Plans across places | Not built; `plan.location` is reserved for it |

## Other changes

- **Prospect-theory valuation** (`prospectValue`). Gains x^α, losses
  −λ(−x)^β, α = 1 − rValue, β = `lossCurvature`, λ = `prospectLoss`, applied
  to each quarter's net amount and discounted. Earlier, costs and need were
  valued apart from income.
- **Forecasts from memory** (`forecastIncome`). The forecast is pieced
  together from remembered years (drawn whole, starting in the same season),
  then same-season quarters, then any remembered quarter, then 0, so
  multi-year structure survives. `forecastWholeYearsInMemory = 0` reproduces
  the earlier forecast exactly.
- **Cheaper aspiration forecasts** (`aspirationForecast`): aspirations are
  valued from the seasonal mean of what is remembered at each place.
- **Random learning in runs**: a run of 1 to `randomLearnMaxLength`
  consecutive quarters of one livelihood at one place.
- **Place attachment** (`updateAttachment`, `homeValue`; Step 10). One stock
  per place: A ← A + g·e·(1 − A) − d·A, where e is 1 at the place the agent
  lives, plus `socialAttachmentWeight` × the share of its network ties there.
  g and d come from half-lives (`attachHalfLifeYears`, 5;
  `forgetHalfLifeYears`, 20). Attachment starts at the birth or starting
  place and is valued as `homeValue` × A per quarter inside the plan's value.
  `placeAttachmentModel = 'legacy'` keeps the original multiplier.
- **Agent-level logs** (Step 12, `logAgentPaths`): per decision, the share
  of plans considered that were feasible, how many livelihoods, places and
  aspirations were open, how many blocked options beat the choice, and the
  gain over the current plan; an aspiration log; one row per agent in
  `summarizeRun`. Logging leaves the run unchanged.
- **Shock settings** (Step 13): `shockNation`, `shockSteps`, `shockFactor`;
  the defaults reproduce the original shock.
- **Children inert**: children hold no livelihood and only observe until
  the decision age.
- **Speed**: sharing-in worked out once per decision; vectorised season
  multiplier, anchor places and seasonal holding (each checked identical to
  the loop it replaced). Run time grows linearly with the number of agents;
  with more places, valuing aspirations and forecasts at every known place
  is the largest cost.
- **Removed**: the `Override_Core_MIDAS_Code` folder and the population-wide
  aspiration values (`aspirationValues`, `aspirationalPortfolio`), no longer
  used.

## Options and defaults

Every new behaviour has a switch in `readParameters.m`. Setting it to its
earlier value restores the earlier behaviour for that item (not the faults).

| Parameter | Default | Earlier behaviour |
|---|---|---|
| `earnedSeasonalIncome` | 1 | 0: whoever holds a seasonal livelihood at payout is paid in full |
| `keepAnchorLocations` / `maxAnchorLocations` | 1 / 1 | 0: places left are seen again only by random draw |
| `childrenInert` | 1 | 0: children given livelihoods at birth |
| `simulationStartYear` | 0 | — (year of step 1, for tables with a Year column) |
| `regionIDColumn` | `ADM2_PCODE` | Same column, fixed in the code |
| `capacityFile` | [] (capacity from `createUtilityLayers`) | — |
| `capacityFollowsPopulation` | 0 | — |
| `layoffRule` | `random` | — (no layoffs: capacity did not change) |
| `subsistenceCost` | 0 (no consumption) | — |
| `creditMultiplier` | 0.3 (× access costs paid) | Same number, old cushion rule |
| `forecastWholeYearsInMemory` | 1 | 0: whole years from any past quarter |
| `aspirationForecastMethod` | `'seasonalMean'` | `'full'` |
| `randomLearnMaxLength` | 6 quarters | Single quarters |
| `placeAttachmentAdditive` | 0 | — |
| `placeAttachmentModel` | `'exposure'` (used when `placeAttachmentFlag = 1`) | `'legacy'` |
| `attachHalfLifeYears` / `forgetHalfLifeYears` | 5 / 20 | — |
| `socialAttachmentWeight` | 0 | — |
| `homeValueMean` / `SD` | 0.5 / 0 | — |
| `lossCurvatureMean` / `SD` | 0.88 / 0 | NaN: same as gain curvature |
| `rValueMean` / `rValueSD` | 0.12 / 0.1 (gain curvature about 0.88) | 0.85 / 0.2 |
| `rValueEpsilon` | 0.01 | Unbounded |
| `aspirationOptimismMean` / `SD` | 1 / 0 (value at the best known place) | — |
| `shockNation` / `shockSteps` / `shockFactor` | 1 / 41:52 / 0.1 | — |
| `debugChecks` | 0 (1 counts rule breaches, 2 stops) | — |
| `logAgentPaths` | 0 | — |
| `confirmCappedEntry` | 1 | 0: capped places checked on arrival (D7) |
| `logDecisions` / `logMoves` / `snapshotSteps` | 0 / 0 / [] | — (measurement only) |
| `farmPayoutQuarters` | 1 | — |
| `parentSchoolSupport` / `parentSupportAge` | 1 / 25 years | 0: children pay their own school costs |
| `fatherCostShareMean` / `SD` | 0.5 / 0.25 | — |
| `parentSupportWillingness` | 1 | — |

`prospectLossMean` stays 2.418. Capacities are set per place as shares
(`capacityShare`).

## Known limits

Not changed, and left for later: plans that move between places (D12),
households, wealth-driven migration and costs of switching livelihoods.
Building a world from an application's data is tested with a synthetic
Senegal population (`tests/testDemography.m`); applications should still
check their own data with the rule checks on.
