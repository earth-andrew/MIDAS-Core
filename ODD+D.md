# MIDAS ODD+D protocol (2026 core model)

Last updated 30 November 2026.

## About this document

This protocol describes the MIDAS core model as it stands on `main` of this repository after the November 2026 revision. It follows the ODD+D protocol (Müller et al. 2013) and replaces the November 2018 ODD+D (`ODD+D_MIDAS_Nov27_2018.pdf`), which is kept in the repository as the record of the earlier model.

- **What changed since 2018.** Agents now choose multi-stage plans (current livelihoods, saving or training, an aspiration), value each quarter's net amount with a prospect-theory value function, forecast only from what they remember, and face capacity limits, access costs, credit limits and (optionally) consumption needs. Place attachment is rebuilt. `CHANGES.md` lists every change and the switch that restores each earlier behaviour.
- **Core and application.** MIDAS separates the core (`Core_MIDAS_Code/`, the same in every application) from what an application defines (`Application_Specific_MIDAS_Code/`: livelihoods, incomes, costs, capacities, demography, map). This protocol describes the core, and uses the toy world shipped with the code as its reference instance.
- **Reference instance.** Toy A (`tests/toyConfig.m`): 8 places in 2 nations, 200 starting agents, six livelihoods, aspirations on. Where a value is given without qualification it is the default in `readParameters.m` with the Toy A overrides.
- **Labels in brackets** such as (D11) or (M11) are the labels used in `CHANGES.md` and in code comments, so a reader can trace a rule to the code.

## I. Overview

### I.i Purpose

**I.i.a Purpose.** MIDAS simulates how individuals choose livelihoods and places over time: intensifying (fewer activities), diversifying (more activities) and migrating (moving to reach opportunities), as income opportunities vary in space and time. Its focus is how memory, information, risk preferences, costs, capacity limits, aspirations and attachment to place shape who moves, who stays, who is trapped and who benefits. Examples of questions it is built for:

- Under what conditions does investment in rural schooling lead to more resilient rural communities, and who benefits?
- How do the length of people's memory and the length of a shock shape how quickly they respond, and whether responding pays?
- When do moving costs, capacity limits or credit leave people unable to take options they would prefer (involuntary immobility)?
- How do social ties and attachment to place shape cyclical and permanent mobility?

**I.i.b Intended users.** Researchers in livelihoods, migration, adaptation and household risk management, and modellers building a MIDAS application for a particular place.

### I.ii Entities, state variables and scales

**I.ii.a Entities.**

| Entity | What it is |
| --- | --- |
| Agent | An individual person. Agents age, die, have children, learn, decide and earn. |
| Place | The lowest administrative unit of the map (a "city" in the code). Places are nested in higher units (e.g. district, region, nation). Toy A: 2 nations × 2 regions × 2 districts = 8 places. |
| Livelihood (utility layer) | An activity yielding income or other utility at a place: in Toy A unskilled work 1 and 2, skilled work, farm 1 and 2, and school. |
| Access code | Something paid once to enter a livelihood at a place (land, a school place); held codes need not be paid again. |
| Social network | Weighted, undirected ties between agents, through which information and income flow. |

**I.ii.b State variables.**

| Entity | State variables |
| --- | --- |
| Agent | age, sex, place; current plan (stages of livelihoods with durations, possibly ending in an aspiration); livelihoods held now; wealth (may be negative); access codes paid; experience and certifications per livelihood; seasonal effort accrued per place; memory of which incomes it has seen (place × livelihood × quarter); places it knows; belief that it could enter each livelihood at each place; best plans and their values at places it has evaluated; recently left places; network ties and what partners last intended to send; place attachment per place (when on); traits drawn at birth (see Parameters) |
| Place | income of each livelihood each quarter; capacity (expected number of holders) and whether it is a hard cap; whether each livelihood exists there; occupancy; access costs; position in the administrative hierarchy |
| Livelihood | income form and level by place and quarter; time use per quarter; minimum and maximum duration; prerequisites (stacked or completed); which quarters it pays and how much effort a payout needs (seasonal livelihoods) |
| Network tie | strength, decaying each quarter and growing with interaction and with income shared |

**I.ii.c Exogenous drivers.** The base income of each livelihood at each place and quarter (set by the application; optionally scaled by place, `locationLayerScale`, or hit by a shock: `shockExperiment`, `shockNation`, `shockSteps`, `shockFactor`); demographic rates; moving and remittance costs; access costs and capacities.

**I.ii.d Space.** Space is a set of discrete places with an administrative hierarchy and pairwise distances. Distance and the number of administrative borders crossed set moving costs and remittance costs; distance also weights who meets whom. Within a place there is no further spatial structure.

**I.ii.e Resolution and extent.** One time step is one quarter; a year (`cycleLength`) is four quarters, and agents know where they are in the year. Runs start with a spin-up (`spinupTime`, 10 quarters) in which agents learn but do not decide, followed by `numCycles` years (Toy A: 10). The spatial extent is the application's map (Toy A: 8 places, random geometry).

### I.iii Process overview and scheduling

Each quarter, in this order (`midasMainLoop.m`):

1. Network ties decay by `decayPerStep`; live occupancy of every livelihood at every place is counted.
2. Living agents are visited once each, in a new random order. For each agent:
    1. Age by a quarter; survive or die (age-, sex- and place-specific rates).
    2. Update beliefs about openings (fading with the age of the information) and record openings in livelihoods it holds.
    3. Update place attachment (when on).
    4. Women of decision age or older may give birth (age-specific fertility); the child joins the mother's place and network and starts inert.
    5. May meet a new agent and form a tie (weighted by shared ties, distance and shared livelihoods).
    6. May interact with a network partner: both share part of what they know about incomes and openings; the tie strengthens.
    7. May learn at random: runs of past quarters of one livelihood at one place, and some openings.
    8. If past spin-up, of decision age and drawn to decide (`pChoose`): choose a plan and possibly move (`choosePortfolio`). Occupancy is updated at once, so later agents in the same quarter see the places it filled.
3. Income: occupancy is counted, seasonal effort accrues and seasonal payouts are scaled by effort earned (D11), each livelihood's income at each place is set from base income and crowding, and every agent is paid, gains a quarter of experience, meets its consumption need (when set), shares part of the rest with its network, and updates its wealth.
4. Whether each capped livelihood has open places is recorded for the next quarter; outputs are logged.

## II. Design concepts

### II.i Theoretical and empirical background

**II.i.a Concepts.** Livelihoods are portfolios of activities chosen to manage income, risk and time (the sustainable-livelihoods and new-economics-of-labour-migration views of migration as a household or individual strategy). Migration is one way to reach a better portfolio, constrained by costs, information and access. MIDAS (Migration, Intensification, and Diversification as Adaptive Strategies) was introduced by Bell et al. (2019), drawing on the push–pull–mooring theory of migration: the incomes and opportunities of places push and pull, while costs, ties and investments already made hold people where they are. Three further strands are built in and can be switched on or off to attribute outcomes to them: prospect theory for valuing gains and losses (Kahneman & Tversky 1979; Tversky & Kahneman 1992); capabilities and aspirations, through plans that build toward livelihoods not yet open to the agent, first used in MIDAS to model migration and education decisions in Senegal (Choquette-Levy et al. 2026); and place attachment, as a value of being in places one has lived.

**II.i.b Assumptions behind decisions.** Agents are goal-seeking but boundedly rational: they compare a small sample of plans at a small sample of places they know, using forecasts built from their own memory, and pick the best. They do not optimise over all options.

**II.i.c Why this decision model.** Choosing the best portfolio under time limits and a non-linear value function is a knapsack problem; solving it exactly at every decision is impractical in a model that makes millions of decisions. Sampling remembered and new options keeps decisions affordable and gives agents a realistic, path-dependent view of their options. Prospect theory makes losses (income below need, costs paid) weigh more than equal gains and makes agents sensitive to lumpy income such as a once-a-year harvest.

**II.i.d–e Data.** The core takes no data of its own. Applications supply incomes, costs, capacities, demography and maps; the Bangladesh application was empirically calibrated with the earlier version of the model (Bell et al. 2021). The default curvature follows Tversky & Kahneman (1992), about 0.88 on gains and on losses; loss aversion defaults to 2.418 (`prospectLossMean`).

### II.ii Individual decision-making

**II.ii.a Subject and object.** Individuals decide; there are no household decisions. The object is a plan: which livelihoods to hold now and at which place, and what to build toward.

**II.ii.b Objective.** Maximise the discounted sum over the planning horizon (`numPeriodsEvaluate`, 20 quarters) of the prospect-theory value of each quarter's net amount: income, less consumption need and costs paid that quarter, plus expected sharing in from the network, plus the value of being at home when place attachment is on.

**II.ii.c How agents decide.** At each decision (`choosePortfolio`):

1. **Places.** The current place, the best places from earlier decisions (`numBestLocation`, 2), random places the agent knows something about (`numRandomLocation`, 3), the place it left most recently if it has paid access or put in seasonal effort there (anchor, M11), and the place its aspiration points to.
2. **Plans at each place.** At home the current plan; the best plans remembered there (`numBestPortfolio`, 2); and new random plans (`numRandomPortfolio`, 3) drawn from livelihoods the agent knows there, plus livelihoods it knows anywhere but cannot yet take, which can only be aspirations. A plan is a sequence of stages: what to hold now, then (if the plan aims at something not yet open) a saving or training stage, then the aspiration. Identical plans count once.
3. **Feasibility.** A stage keeps only livelihoods that exist at the place, whose completed prerequisites the agent holds and whose stacked prerequisites are in the plan. A plan whose costs would push wealth below the credit limit is excluded, except the current plan at home, so staying is always possible (D4).
4. **Value.** Each plan's net amount per quarter is built from the agent's forecast at that place, each livelihood weighted by the agent's belief that it would get in and by its utility weight; access costs, moving costs and consumption need are subtracted in the quarters they fall; seasonal income counts only in proportion to the effort the plan can put in before the payout (D11). An aspiration is valued at every place where the agent knows its livelihoods, from their seasonal mean incomes, and the plan takes the value at the best such place (`aspirationOptimism` 1) or the average (0).
5. **Choice.** The agent keeps the best plan at each place and moves to the place whose best plan is worth most, breaking ties at random among finite values; if no place has a finite value it stays (F1). It pays moving and access costs, and enters each newly chosen capped livelihood only if a place is open there now; otherwise it goes without it. It is flagged as trapped if an option it could not afford was worth more than the one it took.

**II.ii.d Adaptation.** Every decision starts again from current memory, wealth, certifications and beliefs, so behaviour changes as incomes, information and the agent's own position change. Plans are revisited at every decision; nothing makes an aspiration sticky beyond its value.

**II.ii.e Social norms.** Not represented explicitly.

**II.ii.f Space in decisions.** Moving and access costs depend on the places; forecasts are place-specific; sharing in depends on where partners are; attachment is per place.

**II.ii.g Time in decisions.** Agents know the quarter of the year and keep the seasonal pattern in forecasts. Discounting is per quarter, scaled by age (`ageDiscountRateFactor`). Plans have stages with durations; prerequisites have minimum durations (e.g. school 16 quarters by default, 8 in Toy C).

**II.ii.h Uncertainty.** Incomes are the same for everyone holding a livelihood at a place in a quarter. Agents face uncertainty because they know only part of the income history, forecast from a random sample of what they remember, do not know whether they would get into a capped livelihood, and do not know how crowded a livelihood will be.

### II.iii Learning

**II.iii.a Individual learning.** Agents add to their memory every income they earn, what partners tell them and what they learn at random. Experience accumulates each quarter in each livelihood held and turns into certifications (e.g. completing school) after the minimum duration. Beliefs about openings fade as information ages.

**II.iii.b Collective learning.** Not represented beyond information passing along network ties.

### II.iv Individual sensing

**II.iv.a–b What agents sense.** Their own income, place, wealth and holdings; the incomes they have seen at places (own experience, partners, random learning); whether capped livelihoods they hold or have heard of had open places; and what each network partner last intended to send them.

**II.iv.c Scale.** Any place, but only through own experience, ties or random learning.

**II.iv.d Mechanism.** Explicit: information arrives by earning, by interaction with a partner (each shares a fraction `knowledgeShareFrac`, 0.3, of what the other lacks) and by random learning (runs of 1 to `randomLearnMaxLength`, 6, quarters of one livelihood at one place).

**II.iv.e Costs of information.** Not modelled.

### II.v Individual prediction

**II.v.a Data used.** Only incomes the agent has seen within its memory window, the last `numPeriodsMemory` quarters (16 ± 2).

**II.v.b Internal model.** The forecast for each place is pieced together from memory (`forecastIncome`): whole remembered years starting in the same season are drawn at random and copied as blocks, so the pattern within and between years is kept; gaps are filled from remembered quarters of the same season, then of any season; livelihoods never seen count as 0. Aspirations use the mean remembered income of each season at each place (`aspirationForecast`).

**II.v.c Errors.** Forecasts are samples of a partial memory, so they can be wrong in level and timing, and lag changes such as shocks by up to the memory length.

### II.vi Interaction

**II.vi.a–b Direct and indirect.** Direct: information exchange and income sharing along ties, and new ties formed. Indirect: competition for capped livelihoods (live occupancy) and crowding, which lowers income for everyone holding a livelihood above its capacity at a place.

**II.vi.c Communication.** Partners exchange random fractions of their income knowledge and newer news of openings.

**II.vi.d Network.** Ties form at random, weighted by existing shared ties, distance and shared livelihoods; strengthen with interaction (`interactBump`) and sharing (`shareBump`); and decay each quarter (`decayPerStep`). The network carries information and remittances; with `socialAttachmentWeight` > 0 it also builds attachment to places where ties live.

### II.vii Collectives

None are modelled as entities. Places and network neighbourhoods act as groups only through crowding and information.

### II.viii Heterogeneity

Agents differ in place, age, sex, wealth, memory and experience, and in traits drawn at birth from normal distributions (truncated or redrawn to valid ranges): memory length, planning horizon, discount rate, gain curvature (`rValue`), loss curvature and loss aversion, utility weights, numbers of places and plans considered, interaction and learning rates, sharing fractions, and home value. All agents use the same decision model.

### II.ix Stochasticity

Random: initial place, age and sex; traits; births and deaths; order in which agents act; meeting, interacting and learning; which places and plans are sampled; how forecasts are drawn from memory; ties among equally valued places. MATLAB's random number generator is seeded per run, so a run is reproducible.

### II.x Observation

**II.x.a Collected.** Per quarter: migrations and the origin–destination matrix, population and occupancy by place and livelihood, incomes, wealth, trapped agents. Per agent: plans, moves, income and wealth histories. `summarizeRun` reduces these to standard measures (migration, income, inequality, occupations, trapped share, mobility by time in place). Options: rule checks every quarter (`debugChecks`), and logs of the options each agent faced and of every aspiration taken up, achieved or abandoned (`logAgentPaths`).

**II.x.b Emergent.** Migration flows and their timing, seasonal round trips, concentration in hubs, who is trapped, who reaches skilled work, and the spread of income and wealth.

## III. Details

### III.i Implementation

**III.i.a How.** MATLAB (developed and tested on R2024a); agents are handle objects (`Agent.m`), the network a sparse matrix, and incomes one array of places × livelihoods × quarters, with each agent's memory a logical mask over it. The Parallel Computing Toolbox is optional (several runs in parallel).

**III.i.b Access.** This repository, with a unit-test suite (`tests/`), toy worlds (`tests/toyConfig.m`, `runToy.m`) and `CHANGES.md`. Ten rules are checked every quarter when `debugChecks` = 1 (see README): staying is always possible, held access codes are paid, wealth is finite, held livelihoods exist where held, prerequisites are held, plans are well formed, no blocked option is taken, hard caps are never exceeded, experience grows one quarter at a time, and no option is valued NaN.

### III.ii Initialisation

**III.ii.a Initial state.** The map is built (random, or from shape files), then demography: each starting agent gets a place in proportion to the application's population weights (Toy A: random weights), and a sex and an age from that place's distributions. Traits are drawn (see Parameters). Agents of decision age get a starting plan drawn from livelihoods selectable and available at their place, with its access codes marked paid; younger agents start inert (`childrenInert`). Agents know no incomes at the start. The network starts with about `connectionsMean` (2 ± 2) ties per agent, more likely to agents in nearby places. During spin-up (`spinupTime`, 10 quarters) agents earn, interact and learn but do not decide, so they enter the first decision with some memory.

**III.ii.b Variation.** Initialisation is stochastic; with a fixed seed it is identical.

**III.ii.c Basis.** Population, demographic rates and incomes come from data in an application and are synthetic in the toy worlds; trait distributions come from calibration, experiments or assumption.

### III.iii Input data

Applications may supply time-varying base incomes for each livelihood at each place (scenarios, shocks), population tables, age- and sex-specific survival and fertility, age-specific preference scalings (`agePreferencesFile`), moving and remittance costs, and map shape files. The toy worlds use none of these except the age-preference file; their incomes are set in `createUtilityLayers.m` (unskilled 1, 2 and skilled pay 10, 20, 30 a year spread over four quarters; farm 1 and 2 pay 10 and 20 a year in the fourth quarter only; school pays nothing).

### III.iv Submodels

Each submodel names the function that implements it.

**1. Livelihood income** (`updateHistory`, `createUtilityLayers`). Each quarter the income of livelihood *l* at place *i* is its base income *b*, reduced when more agents hold it than the place's capacity *N* (`nExpected`, set from population × `capacityShare`):

```math
y_{i,l,t} = b_{i,l,t}\,\frac{mN}{\max\bigl(0,\; n - mN\bigr)\,k + mN}
```

with *n* the number of holders (seasonal payouts count holders by the share of the season they worked), *k* = `utility_k` (4) and *m* = `utility_m` (1). Uncrowded livelihoods pay base exactly; a livelihood with capacity 0 pays nothing (M10). Skilled work and school are hard caps: agents can enter only while a place is open.

**2. Seasonal income must be earned** (D11; `seasonalSetup`, `accrueSeason`, `seasonMultiplier`; `earnedSeasonalIncome` = 1). A seasonal livelihood (farming in Toy A: works quarters 2–3, pays in quarter 4) accrues effort at a place while held there. A payout pays min(1, effort put in / effort required) of the full amount, and the season starts again. Plans are valued the same way: a payout counts in proportion to the effort the plan can put in before it.

**3. Plan generation** (`createPortfolio`, `trainingTracker`, `makePlan`). A random plan draws livelihoods until the agent's time in each quarter is used up (`utilityTimeConstraints`), adding stacked prerequisites (farm 2 brings farm 1). If a drawn livelihood is not yet open to the agent (e.g. skilled work without school), the plan becomes an aspiration plan: a first stage holding a selectable prerequisite (school) for its required duration, then, if the agent could not afford the aspiration's access costs from wealth plus income by then, a saving stage of other selectable livelihoods, then the aspiration to the end of the horizon. If every drawn livelihood is open, the plan's first stage lasts the longest minimum duration among them and it may name an aspiration the stage leads to. Stage durations always sum to the horizon (`normalizePlanDurations`). When an aspiration becomes reachable, the agent is offered a plan with it at the place it aimed for.

**4. Forecasts** (`forecastIncome`, `aspirationForecast`, `knownRecentIncome`). For a place, the agent's forecast over its horizon is assembled from incomes it has seen in its memory window: whole remembered years starting in the same season are drawn at random and copied as blocks; remaining gaps are filled from remembered quarters of the same season (blocks of up to a year), then any remembered quarter; livelihoods never seen there count as 0. Aspirations use each season's mean remembered income at each place. The saving check in plan generation uses the most recent remembered year at that place.

**5. Plan value** (`choosePortfolio`, `prospectValue`). For a plan at place *i*, the net amount in quarter *t* of the horizon is

```math
x_t = \sum_l w_{i,l}\, s_{l,t}\, \hat{y}_{i,l,t} \;-\; c_t \;-\; \text{need}_{i,t} \;+\; \text{sharedIn} \;+\; h\,A_i
```

where *ŷ* is the forecast, *s* the seasonal share earned (item 2), *w* = utility weight (`bList`) × belief of getting in (`expectedProbOpening`), *c* the moving and access costs paid in that quarter (the first stage's costs and the moving cost in quarter 1, later stages' costs in the quarter each starts), need the consumption need, sharedIn what partners are expected to send, and *h A* the home value (item 9). The plan's value is

```math
V = \sum_{t=1}^{T} \frac{v(x_t)}{(1 + r\,f(\text{age}))^{t-1}}, \qquad v(x) = \begin{cases} x^{\alpha} & x \ge 0 \\ -\lambda(-x)^{\beta} & x < 0 \end{cases}
```

with α = 1 − `rValue` (0.12 ± 0.1, so α ≈ 0.88), β = `lossCurvature` (0.88), λ = `prospectLoss` (2.418), *r* = `discountRate` and *f* an age scaling. The reference point is zero net amount: covering needs and costs.

**6. Choice, moving and entry** (`choosePortfolio`, `exceedsCredit`, `candidateAccessCodes`). Described in II.ii.c. Moving costs depend on the number of administrative borders crossed (`movingAdminCosts`; Toy A: 5 to another place in the same region, 10 to another region in the same nation, 20 to another nation) plus an optional distance cost. Each access code is paid once.

**7. Credit and consumption** (D6, D10; `exceedsCredit`, `subsistenceNeed`, `settleIncome`). A plan with new costs is out of reach if paying them would take wealth below −`creditMultiplier` (0.3) × the access costs the agent has already paid; plans with no new costs are never blocked. Each quarter an agent's wealth changes by income − need − what it shares out; need is `subsistenceCost` per quarter (0 by default; an application can make it depend on place, age or time).

**8. Networks, sharing and learning** (`interact`, `chooseNewLink`, main loop). Agents share `incomeShareFraction` (0.303) of income above need, split across ties by strength; a transfer goes ahead only if its cost (fee plus rate, by administrative distance) is below `shareCostThreshold` (0.3) of the amount. Ties decay by 0.002 a quarter and grow by 0.01 per interaction and 0.001 per transfer. Interaction (probability `interactMean`, 0.8, from age `ageLearn`) and random learning (probability 1, `randomLearnCountMean` 5 draws a quarter) add to memory as in II.iv.

**9. Place attachment** (Step 10; `updateAttachment`, `homeValue`; on with `placeAttachmentFlag` = 1). Each agent holds a stock *A<sub>i</sub>* in [0, 1] for each place, updated each quarter by

```math
A_i \leftarrow A_i + g\,e_i\,(1 - A_i) - d\,A_i
```

where exposure *e<sub>i</sub>* is 1 at the place the agent lives plus `socialAttachmentWeight` × the share of its tie strength at place *i* (0 by default). *g* and *d* come from half-lives: `attachHalfLifeYears` (5) to reach half attachment, `forgetHalfLifeYears` (20) to halve it. *A* starts at 1 at the birth or starting place. Attachment enters plan value as a home value *h A<sub>i</sub>* per quarter (`homeValueMean`, 0.5, in income units). The original multiplier is kept as `placeAttachmentModel = 'legacy'`.

**10. Demography** (main loop, `buildDemography`). Survival and fertility are annual rates by age, sex and place, converted to quarterly. A newborn joins its mother's place and network, starts inert (holds no livelihood) until `ageDecision` (15), and learns from `ageLearn` (10).

**11. Experience and certification** (`gainExperience`, `selectableFlag`, `enforcePrereqs`). Every living agent gains a quarter of experience in each livelihood it holds each quarter; experience of at least the livelihood's minimum duration certifies it (school 16 quarters by default). Completed prerequisites (school for skilled work, unskilled 1 for unskilled 2) must be certified; stacked ones (farm 1 under farm 2) must be held alongside.

**12. Shocks** (`createUtilityLayers`). With `shockExperiment` = 1, base income of the farm livelihoods in nation `shockNation` is multiplied by `shockFactor` (0.1) in quarters `shockSteps` (41–52); with 2, all livelihoods there.

## Parameters

Defaults from `readParameters.m`; Toy A values where `tests/toyConfig.m` overrides them. Agent traits are drawn per agent from a normal distribution with the mean and SD shown, truncated or redrawn to valid ranges. Times are in quarters unless stated.

**Agent traits**

| Parameter | Meaning | Default (mean ± SD) | Toy A |
| --- | --- | --- | --- |
| `numPeriodsMemory` | Memory window | 16 ± 2 | |
| `numPeriodsEvaluate` | Planning horizon | 20 ± 0 | |
| `discountRate` | Discount rate per quarter | 0.24 ± 0 | |
| `rValue` | 1 − gain curvature | 0.12 ± 0.1, in [0, 0.99] | |
| `lossCurvature` | Loss curvature β | 0.88 ± 0 | |
| `prospectLoss` | Loss aversion λ | 2.418 ± 0 | |
| `bList` | Utility weight of each utility form | 0.5 ± 0.2 | |
| `aspirationOptimism` | Value aspirations at best place (1) or average (0) | 1 ± 0 | |
| `wealth` | Starting wealth | 0 ± 0 | 20 ± 10 |
| `numBestLocation` / `numRandomLocation` | Places revisited / sampled per decision | 2 / 3 | |
| `numBestPortfolio` / `numRandomPortfolio` | Plans revisited / drawn per place | 2 / 3 | |
| `choose` | Probability of deciding in a quarter | 1 | |
| `interact` | Probability of interacting with a partner | 0.8 | |
| `meetNew` | Probability of forming a new tie | 0.1 | |
| `randomLearn` / `randomLearnCount` | Probability / number of random learning draws | 1 / 5 | |
| `knowledgeShareFrac` | Share of new knowledge passed in an interaction | 0.3 | |
| `incomeShareFraction` | Share of income above need shared | 0.303 | |
| `shareCostThreshold` | Largest transfer cost as share of amount | 0.3 | |
| `informedExpectedProbJoinLayer` / `uninformedMaxExpectedProbJoinLayer` | Belief of getting in, with fresh / no information | 1 / 0.4 | |
| `expectationDecay` | Fading of information on openings | 0.1 | |
| `homeValue` | Value of being fully at home, per quarter | 0.5 ± 0 | (attachment off) |

**World and rules**

| Parameter | Meaning | Default | Toy A |
| --- | --- | --- | --- |
| `numAgents` | Starting agents | 500 | 200 |
| `numDivisionMean` | Units per administrative level | [2 3 3] ± [0 1 1] | [2 2 2] ± 0 (8 places) |
| `cycleLength` | Quarters per year | 4 | |
| `spinupTime` | Quarters before decisions start | 10 | |
| `numCycles` | Years simulated | 20 | 10 |
| `ageDecision` / `ageLearn` | Age at which agents decide / learn | 15 / 10 | |
| `aspirationsFlag` | Plans may build toward livelihoods not yet open | 1 | 1 (Toy B: 0) |
| `capacityShare` | Capacity per livelihood, share of place population | 0.4 0.15 0.05 0.4 0.2 0.1 | |
| `utility_k` / `utility_m` | Crowding penalty / capacity multiple | 4 / 1 | |
| `smallFarmCost` / `largeFarmCost` / `educationCost` | Access costs of farm 1 / farm 2 / school | 10 / 20 / 0 | 10 / 20 / 5 |
| `schoolLength` | Length of school, quarters | 16 | |
| `movingAdminCosts` | Moving cost by border crossed (none, place, region, nation) | 0 0 0 0 | 0 5 10 20 |
| `creditMultiplier` | Borrowing limit, × access costs paid | 0.3 | |
| `subsistenceCost` | Consumption need per quarter | 0 | |
| `earnedSeasonalIncome` | Seasonal payouts must be earned (D11) | 1 | |
| `keepAnchorLocations` / `maxAnchorLocations` | Keep recently left places in view (M11) | 1 / 1 | |
| `childrenInert` | Children hold no livelihood | 1 | |
| `forecastWholeYearsInMemory` | Draw whole years only from memory | 1 | |
| `aspirationForecastMethod` | Forecast for aspirations | seasonalMean | |
| `randomLearnMaxLength` | Longest run learned at random | 6 | |
| `placeAttachmentFlag` / `placeAttachmentModel` | Place attachment on / model | 0 / exposure | |
| `attachHalfLifeYears` / `forgetHalfLifeYears` | Attachment half-lives, years | 5 / 20 | |
| `socialAttachmentWeight` | Attachment from ties' places | 0 | |
| `shockExperiment` / `shockNation` / `shockSteps` / `shockFactor` | Income shock | 0 / 1 / 41–52 / 0.1 | |
| `decayPerStep` / `interactBump` / `shareBump` | Tie decay and growth | 0.002 / 0.01 / 0.001 | |
| `connectionsMean` | Starting ties per agent | 2 ± 2 | |
| `debugChecks` / `logAgentPaths` | Rule checks / agent logs | 0 / 0 | 1 / 0 |

## References

- Bell, A. R., Calvo-Hernandez, C. & Oppenheimer, M. (2019). Migration, intensification, and diversification as adaptive strategies. *Socio-Environmental Systems Modelling* 1: 16102. https://doi.org/10.18174/sesmo.2019a16102
- Bell, A. R., Wrathall, D. J., Mueller, V., Chen, J., Oppenheimer, M., et al. (2021). Migration towards Bangladesh coastlines projected to increase with sea-level rise through 2100. *Environmental Research Letters* 16(2): 024045. https://doi.org/10.1088/1748-9326/abdc5b
- Choquette-Levy, N., Cottier, F., Diouf, N. C., Boukary, A. G., Petit, V., Piguet, E., Sall, S., Visée, C., de Sherbinin, A. & Bell, A. R. (2026). Aspirations in a warming world: modeling migration and education decisions under climate risk in Senegal. *Global Environmental Change* 100: 103215. https://doi.org/10.1016/j.gloenvcha.2026.103215
- Grimm, V., Railsback, S. F., Vincenot, C. E., et al. (2020). The ODD protocol for describing agent-based and other simulation models: a second update to improve clarity, replication, and structural realism. *Journal of Artificial Societies and Social Simulation* 23(2): 7.
- Kahneman, D. & Tversky, A. (1979). Prospect theory: an analysis of decision under risk. *Econometrica* 47(2): 263–291.
- Müller, B., Bohn, F., Dreßler, G., et al. (2013). Describing human decisions in agent-based models – ODD+D, an extension of the ODD protocol. *Environmental Modelling & Software* 48: 37–48.
- Tversky, A. & Kahneman, D. (1992). Advances in prospect theory: cumulative representation of uncertainty. *Journal of Risk and Uncertainty* 5(4): 297–323.
