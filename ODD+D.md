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
| Agent | age, sex, place; current plan (stages of livelihoods with durations, possibly ending in an aspiration); livelihoods held now; wealth (may be negative); access codes paid; experience and certifications per livelihood; seasonal effort accrued per place; memory of which incomes it has seen (place × livelihood × quarter); places it knows; belief that it could enter each livelihood at each place; best plans and their values at places it has evaluated; recently left places; network ties and what partners last intended to send; place attachment per place (when on); mother and named father, the father's share of school costs and whether the family will pay for schooling (`parentSchoolSupport`); traits drawn at birth (see Parameters) |
| Place | income of each livelihood each quarter; capacity (expected number of holders) and whether it is a hard cap; whether each livelihood exists there; occupancy; access costs; position in the administrative hierarchy |
| Livelihood | income form and level by place and quarter; time use per quarter; minimum and maximum duration; prerequisites (stacked or completed); which quarters it pays and how much effort a payout needs (seasonal livelihoods) |
| Network tie | strength, decaying each quarter and growing with interaction and with income shared |

**I.ii.c Exogenous drivers.** The base income of each livelihood at each place and quarter (set by the application; optionally scaled by place, `locationLayerScale`, or hit by a shock: `shockExperiment`, `shockNation`, `shockSteps`, `shockFactor`); demographic rates; moving and remittance costs; access costs and capacities.

**I.ii.d Space.** Space is a set of discrete places with an administrative hierarchy and pairwise distances. Distance and the number of administrative borders crossed set moving costs and remittance costs; distance also weights who meets whom. Within a place there is no further spatial structure.

**I.ii.e Resolution and extent.** The time step is set by the application: a day or week (as for wages), a season (as for harvests) or any other unit. Agents know where they are in a cycle of `cycleLength` steps (a year), and incomes are paid every `incomeInterval` steps. Interacting, meeting new people, learning at random and deciding are not tied to every step: each agent does each of them with its own probability per step (`pInteract`, `pMeetNew`, `pRandomLearn`, `pChoose`), so some agents talk or reconsider often and others seldom. This lets one model hold weekly commuting, seasonal migration and long-term moves. The toy worlds, and this document's examples, use quarters (four a year) with income paid every quarter. Runs start with a spin-up (`spinupTime`, 10 steps) in which agents learn but do not decide, followed by `numCycles` cycles (Toy A: 10 years). The spatial resolution and extent are those of the application's map (Toy A: 8 places, random geometry).

### I.iii Process overview and scheduling

Each quarter, in this order (`midasMainLoop.m`):

1. Network ties decay by `decayPerStep`. When capacity changes over time (a capacity table, or capacity following population), this quarter's capacity is set and, where a hard-capped livelihood now has more holders than places, the excess are laid off (Submodel 1). Live occupancy of every livelihood at every place is counted.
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

![Process overview: each step, every agent acts in turn, then everyone is paid](figures/odd-process-overview.png)

*Figure 1. Process overview, one time step. Deciding is the only step that can move an agent; income is paid to everyone after all agents have acted.*

## II. Design concepts

### II.i Theoretical and empirical background

**II.i.a Concepts.** Livelihoods are portfolios of activities chosen to manage income, risk and time (the sustainable-livelihoods and new-economics-of-labour-migration views of migration as a household or individual strategy). Migration is one way to reach a better portfolio, constrained by costs, information and access. MIDAS (Migration, Intensification, and Diversification as Adaptive Strategies) was introduced by Bell et al. (2019), drawing on the push–pull–mooring theory of migration: the incomes and opportunities of places push and pull, while costs, ties and investments already made hold people where they are. Three further strands are built in and can be switched on or off to attribute outcomes to them: prospect theory for valuing gains and losses (Kahneman & Tversky 1979; Tversky & Kahneman 1992); capabilities and aspirations, through plans that build toward livelihoods not yet open to the agent, first used in MIDAS to model migration and education decisions in Senegal (Choquette-Levy et al. 2026); and place attachment, as a value of being in places one has lived.

**II.i.b Assumptions behind decisions.** Each rests on a body of decision research:

- **Pushes, pulls and moorings.** Livelihood decisions, of which migration is one, respond to declining opportunity where the agent is (pushes), better opportunity elsewhere (pulls), and investments and ties that cannot easily move with the agent (moorings) (Moon 1995; Stimson & McCrea 2004). In MIDAS the moorings are access costs already paid, seasonal effort put in, network ties and, when on, place attachment.
- **Bounded rationality.** Agents compare only a few competing options at a time, drawn from what they remember and what they happen to learn (Rubinstein 1998; Kahneman 2003).
- **Diversification as risk management.** Faced with two income streams of the same total, a risk-averse agent prefers the steadier one, so spreading time over activities whose incomes do not move together can reduce risk (Feder 1980; Bert et al. 2011; Hong 2015; Dave et al. 2010). In the 2018 model this came from constant relative risk aversion; it now comes from valuing each quarter's net amount with a concave gain curve, so a plan whose income is spread across the year is worth more than one paying the same total in a single quarter.
- **Losses loom larger than gains.** A shortfall below need or a cost paid weighs about 2.4 times an equal gain, and both gains and losses show diminishing sensitivity, as in prospect theory (Kahneman & Tversky 1979; Tversky & Kahneman 1992; Kahneman 2003; Schlüter et al. 2017).
- **Aspirations and capabilities.** What people aim for, and whether they can reach it, shapes choices now: agents may build toward a livelihood they cannot yet enter, through schooling and saving, if its value justifies the cost and the wait (Choquette-Levy et al. 2026).
- **Attachment to place.** Time lived in a place builds a value of being there that is not income, and it fades slowly after leaving.

**II.i.c Why this decision model.** It was chosen so that:

1. Migration emerges as one adaptive strategy alongside diversification and intensification, rather than being coded in as a separate or stage-wise decision.
2. Seasonal diversification, seasonal and circular migration, commuting and permanent moves can all arise in the same model, from the same rule.
3. Factors besides income, such as assets, family ties, place attachment and the pursuit of education, can shape decisions where data on their relative value exist.
4. Agents can plan: build toward livelihoods they cannot enter yet, through training and saving, so that investments such as schooling have consequences that play out over years.

Finding the best portfolio under time limits and a non-linear value function is a knapsack problem; solving it exactly at every decision is impractical in a model that makes millions of decisions. Sampling remembered and new options keeps decisions affordable and gives agents a realistic, path-dependent view of what is open to them.

**II.i.d Data.** The core takes no data of its own; this document describes the framework, and each application documents its own data. In general, livelihood incomes should come from primary data or secondary sources such as censuses and living-standards surveys. The relative value of livelihoods that yield use value or other non-income benefits, and of place attachment, should come from experiments such as discrete choice experiments. The Bangladesh application was empirically calibrated with the earlier version of the model (Bell et al. 2021). The default curvature follows Tversky & Kahneman (1992), about 0.88 on gains and on losses; loss aversion defaults to 2.418 (`prospectLossMean`).

**II.i.e Aggregation.** The scale at which secondary data are available, most often income from censuses or representative surveys at state, district or county level, usually sets the spatial resolution of an application.

### II.ii Individual decision-making

**II.ii.a Subject and object.** Individuals decide; there are no household decisions. The object is a plan: which livelihoods to hold now and at which place, and what to build toward.

**II.ii.b Objective.** Maximise the discounted sum over the planning horizon (`numPeriodsEvaluate`, 20 quarters) of the prospect-theory value of each quarter's net amount: income, less consumption need and costs paid that quarter, plus expected sharing in from the network, plus the value of being at home when place attachment is on.

**II.ii.c How agents decide.** At each decision (`choosePortfolio`):

1. **Places.** The current place, the best places from earlier decisions (`numBestLocation`, 2), random places the agent knows something about (`numRandomLocation`, 3), the place it left most recently if it has paid access or put in seasonal effort there (anchor, M11), and the place its aspiration points to.
2. **Plans at each place.** At home the current plan; the best plans remembered there (`numBestPortfolio`, 2); and new random plans (`numRandomPortfolio`, 3) drawn from livelihoods the agent knows there, plus livelihoods it knows anywhere but cannot yet take, which can only be aspirations. A plan is a sequence of stages: what to hold now, then (if the plan aims at something not yet open) a saving or training stage, then the aspiration. Identical plans count once.
3. **Feasibility.** A stage keeps only livelihoods that exist at the place, whose completed prerequisites the agent holds and whose stacked prerequisites are in the plan. A plan whose costs would push wealth below the credit limit is excluded, except the current plan at home, so staying is always possible (D4).
4. **Value.** Each plan's net amount per quarter is built from the agent's forecast at that place, each livelihood weighted by the agent's belief that it would get in and by its utility weight; access costs, moving costs and consumption need are subtracted in the quarters they fall; seasonal income counts only in proportion to the effort the plan can put in before the payout (D11). An aspiration is valued at every place where the agent knows its livelihoods, from their seasonal mean incomes, and the plan takes the value at the best such place (`aspirationOptimism` 1) or the average (0).
5. **Choice.** The agent keeps the best plan at each place and moves to the place whose best plan is worth most, breaking ties at random among finite values; if no place has a finite value it stays (F1). It applies before acting: its affordable plans everywhere are tried best first, and the first whose newly entered capped livelihoods (school, Skilled) all have a free place now is taken, so a plan needing a full place is passed over before any move or payment (`confirmCappedEntry` = 1, the default). The agent still ranks plans on its beliefs about openings; only the plan it would act on is checked. It then pays moving and access costs. With `confirmCappedEntry` = 0 (the behaviour before December 2026) it acts on its best plan and finds out on arrival: a newly chosen capped livelihood with no place open goes without. It is flagged as trapped if an option it could not afford was worth more than the one it took.

![Livelihood decision: an agent compares a few plans at a few places and takes the best it can afford](figures/odd-livelihood-decision.png)

*Figure 2. The livelihood decision (`choosePortfolio`). The same rule produces staying, diversifying, training toward an aspiration and moving: which one wins depends on what the agent remembers, can afford and can enter.*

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

None are modelled as entities. Places and network neighbourhoods act as groups only through crowding and information. Parents are linked to their children only to pay for schooling (`parentSchoolSupport`): there are no households and no joint decisions.

### II.viii Heterogeneity

Agents differ in place, age, sex, wealth, memory and experience, and in traits drawn at birth from normal distributions (truncated or redrawn to valid ranges): memory length, planning horizon, discount rate, gain curvature (`rValue`), loss curvature and loss aversion, utility weights, numbers of places and plans considered, interaction and learning rates, sharing fractions, and home value. All agents use the same decision model.

### II.ix Stochasticity

Random: initial place, age and sex; traits; births and deaths; order in which agents act; meeting, interacting and learning; which places and plans are sampled; how forecasts are drawn from memory; ties among equally valued places. MATLAB's random number generator is seeded per run, so a run is reproducible.

### II.x Observation

**II.x.a Collected.** Per quarter: migrations and the origin–destination matrix, population and occupancy by place and livelihood, incomes, wealth, trapped agents. Per agent: plans, moves, income and wealth histories. `summarizeRun` reduces these to standard measures (migration, income, inequality, occupations, trapped share, mobility by time in place). Options: rule checks every quarter (`debugChecks`), and logs of the options each agent faced and of every aspiration taken up, achieved or abandoned (`logAgentPaths`); every decision classified as voluntary mobility, involuntary immobility (a better option elsewhere was unaffordable), staying by choice (another place would have been better without the value of home), change in place or nothing better, with upskilling flags and per-agent histories (`logDecisions`); every move with its expected and realised income and whether entry was refused on arrival (`logMoves`); and each living agent's state at chosen steps (`snapshotSteps`).

**II.x.b Emergent.** Migration flows and their timing, seasonal round trips, concentration in hubs, who is trapped, who reaches skilled work, and the spread of income and wealth.

## III. Details

### III.i Implementation

**III.i.a How.** MATLAB (developed and tested on R2024a); agents are handle objects (`Agent.m`), the network a sparse matrix, and incomes one array of places × livelihoods × quarters, with each agent's memory a logical mask over it. The Parallel Computing Toolbox is optional (several runs in parallel).

**III.i.b Access.** This repository, with a unit-test suite (`tests/`), toy worlds (`tests/toyConfig.m`, `runToy.m`) and `CHANGES.md`. Ten rules are checked every quarter when `debugChecks` = 1 (see README): staying is always possible, held access codes are paid, wealth is finite, held livelihoods exist where held, prerequisites are held, plans are well formed, no blocked option is taken, hard caps are never exceeded, experience grows one quarter at a time, and no option is valued NaN.

### III.ii Initialisation

**III.ii.a Initial state.** The map is built (random, or from shape files), then demography: each starting agent gets a place in proportion to the application's population weights (Toy A: random weights), and a sex and an age from that place's distributions. Traits are drawn (see Parameters). Agents of decision age get a starting plan drawn from livelihoods selectable and available at their place, with its access codes marked paid; younger agents start inert (`childrenInert`). With `parentSchoolSupport`, agents younger than `parentSupportAge` are given a mother and a father from the adult women and men of their place (`assignParents`). Agents know no incomes at the start. The network starts with about `connectionsMean` (2 ± 2) ties per agent, more likely to agents in nearby places. During spin-up (`spinupTime`, 10 quarters) agents earn, interact and learn but do not decide, so they enter the first decision with some memory.

**III.ii.b Variation.** Initialisation is stochastic; with a fixed seed it is identical.

**III.ii.c Basis.** Population, demographic rates and incomes come from data in an application and are synthetic in the toy worlds; trait distributions come from calibration, experiments or assumption.

### III.iii Input data

Applications may supply time-varying base incomes for each livelihood at each place (scenarios, shocks), population tables, age- and sex-specific survival and fertility (optionally by year and region), capacity of each livelihood as a share of working-age residents (optionally by year and region; `capacityFile`), age-specific preference scalings (`agePreferencesFile`), moving and remittance costs, and map shape files. Tables with a `Year` column are interpolated linearly between time points and held constant outside them; a shock is written as two adjacent time points. `simulationStartYear` (0) is the year of step 1. A `Region` column names a region in `regionIDColumn` or `all`, and a region's own rows override `all`. The toy worlds use none of these except the age-preference file; their incomes are set in `createUtilityLayers.m` (unskilled 1, 2 and skilled pay 10, 20, 30 a year spread over four quarters; farm 1 and 2 pay 10 and 20 a year in the fourth quarter only; school pays nothing).

### III.iv Submodels

Each submodel names the function that implements it.

**1. Livelihood income** (`updateHistory`, `createUtilityLayers`). Each quarter the income of livelihood *l* at place *i* is its base income *b*, reduced when more agents hold it than the place's capacity *N* (`nExpected`, set from population × `capacityShare`):

```math
y_{i,l,t} = b_{i,l,t}\,\frac{mN}{\max\bigl(0,\; n - mN\bigr)\,k + mN}
```

with *n* the number of holders (seasonal payouts count holders by the share of the season they worked), *k* = `utility_k` (4) and *m* = `utility_m` (1). Uncrowded livelihoods pay base exactly; a livelihood with capacity 0 pays nothing (M10). Skilled work and school are hard caps: agents can enter only while a place is open. Capacity can change over time: from a capacity table (*N* = share × working-age residents, by year and region) and/or in proportion to each place's working-age population (`capacityFollowsPopulation`). When a hard-capped livelihood shrinks below its holders, the excess holders lose it at the start of the quarter, chosen at random or, with `layoffRule = 'seniority'`, least experience first.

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

*Utility forms.* Livelihoods may yield income or other kinds of utility (use value, an asset's services). Each livelihood has a form, and each agent a weight on each form (`bList`, 0.5 ± 0.2), so the same livelihood can be worth more to one agent than another. In the toy worlds every livelihood is income.

*Belief of getting in.* For livelihood *l* at place *i*, an agent believes it would get in with weight

```math
p_{i,l} = p_A\,o_{i,l}\,(1 - \phi)^{\,t - t_{i,l}} + p_B\,u, \qquad u \sim U(0,1)
```

where *o* is 1 if the latest news the agent has (its own, or passed on by a partner) said a place was open, *t* − *t<sub>i,l</sub>* is the age of that news, φ = `expectationDecay` (0.1), *p<sub>A</sub>* = `informedExpectedProbJoinLayer` (1), *p<sub>B</sub>* = `uninformedMaxExpectedProbJoinLayer` (0.4), and *u* is redrawn each step. Fresh news of an opening gives a weight near 1 to 1.4; no news gives a weight between 0 and 0.4. Livelihoods with no hard cap count as open whenever the agent has news of them.

**6. Choice, moving and entry** (`choosePortfolio`, `exceedsCredit`, `candidateAccessCodes`). Described in II.ii.c. Moving costs depend on the number of administrative borders crossed (`movingAdminCosts`; Toy A: 5 to another place in the same region, 10 to another region in the same nation, 20 to another nation) plus an optional distance cost. Each access code is paid once.

**7. Credit and consumption** (D6, D10; `exceedsCredit`, `subsistenceNeed`, `settleIncome`). A plan with new costs is out of reach if paying them would take wealth below −`creditMultiplier` (0.3) × the access costs the agent has already paid; plans with no new costs are never blocked. With `parentSchoolSupport` (on by default), the school access costs of an agent younger than `parentSupportAge` are paid by its parents: the father pays the child's drawn share and the mother the rest, each only if this credit rule lets them; if one cannot or has died the other pays it all if they can; otherwise the child pays (`schoolCostSplit`). The child's choice counts costs its parents would pay as costing it nothing. Each quarter an agent's wealth changes by income − need − what it shares out; need is `subsistenceCost` per quarter (0 by default; an application can make it depend on place, age or time).

**8. Networks, sharing and learning** (`interact`, `chooseNewLink`, main loop).

*New ties.* When agent *i* meets someone new (probability `meetNewMean`, 0.1, per step), every living agent *j* not already tied to *i* gets a score

```math
S_{ij} = w_N\,\tilde{C}_{ij} + w_D\,\bigl(1 - \tilde{d}_{ij}^{\,\gamma}\bigr) + w_L\,\tilde{L}_{ij}
```

where *C* is the summed strength of the ties they share, *d* the distance between their places, *L* the number of livelihoods they share if they live in the same place, each scaled to [0, 1] by its maximum; the weights are *w<sub>N</sub>* = `weightNetworkLink` (5), *w<sub>D</sub>* = `weightLocation` (3), *w<sub>L</sub>* = `weightSameLayer` (3), and γ = `distancePolynomial`. The new partner is drawn with probability proportional to *S*, and the tie starts with a random strength in [0, 1].

*Interaction.* With probability `interactMean` (0.8) per step, from age `ageLearn`, an agent picks a living partner at random. Each passes on each piece of income knowledge the other lacks with probability `knowledgeShareFrac` (0.3), and likewise its newer news of openings; the tie strengthens by `interactBump` (0.01).

*Sharing.* Each step an agent shares `incomeShareFraction` (0.303) of income above need, split across ties by strength. A transfer goes ahead only if its cost (fee plus rate, by administrative distance) is below `shareCostThreshold` (0.3) of the amount; each transfer strengthens the tie by `shareBump` (0.001). All ties decay by `decayPerStep` (0.002) a step.

*Random learning.* With probability `randomLearnMean` (1) per step, an agent learns `randomLearnCountMean` (5) runs of 1 to `randomLearnMaxLength` (6) past steps of one livelihood at one place, and the open or full status of 5 livelihood–place pairs.

**9. Place attachment** (Step 10; `updateAttachment`, `homeValue`; on with `placeAttachmentFlag` = 1). Each agent holds a stock *A<sub>i</sub>* in [0, 1] for each place, updated each quarter by

```math
A_i \leftarrow A_i + g\,e_i\,(1 - A_i) - d\,A_i
```

where exposure *e<sub>i</sub>* is 1 at the place the agent lives plus `socialAttachmentWeight` × the share of its tie strength at place *i* (0 by default). *g* and *d* come from half-lives: `attachHalfLifeYears` (5) to reach half attachment, `forgetHalfLifeYears` (20) to halve it. *A* starts at 1 at the birth or starting place. Attachment enters plan value as a home value *h A<sub>i</sub>* per quarter (`homeValueMean`, 0.5, in income units). The original multiplier is kept as `placeAttachmentModel = 'legacy'`.

**10. Demography** (main loop, `buildDemography`). Survival and fertility are annual rates by age, sex and place, converted to quarterly. Each table row applies across its whole age bin; rates may change over time and by region (III.iii). A newborn joins its mother's place and network, starts inert (holds no livelihood) until `ageDecision` (15), and learns from `ageLearn` (10).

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
| `capacityFile` | Capacity table (shares of working-age residents) | none | |
| `capacityFollowsPopulation` | Capacity follows working-age population | 0 | |
| `layoffRule` | Who loses a shrinking capped livelihood | random | seniority |
| `simulationStartYear` | Year of step 1, for tables with a Year column | 0 | |
| `smallFarmCost` / `largeFarmCost` / `educationCost` | Access costs of farm 1 / farm 2 / school | 10 / 20 / 0 | 10 / 20 / 5 |
| `schoolLength` | Length of school, quarters | 16 | |
| `movingAdminCosts` | Moving cost by border crossed (none, place, region, nation) | 0 0 0 0 | 0 5 10 20 |
| `creditMultiplier` | Borrowing limit, × access costs paid | 0.3 | |
| `parentSchoolSupport` / `parentSupportAge` | Parents pay for children's schooling / until this age (years) | 1 / 25 | |
| `fatherCostShareMean` / `SD` | Father's share of a child's school costs (drawn per child) | 0.5 / 0.25 | |
| `parentSupportWillingness` | Probability a family pays for schooling at all | 1 | |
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
| `logDecisions` / `logMoves` / `snapshotSteps` | Decision, move and snapshot logs (measurement only) | 0 / 0 / [] | |
| `confirmCappedEntry` | Apply for capped livelihoods before moving | 1 | 0 (check on arrival) |
| `farmPayoutQuarters` | Quarters farm income is paid in (toys; same annual total) | 1 | |

## References

- Bell, A. R., Calvo-Hernandez, C. & Oppenheimer, M. (2019). Migration, intensification, and diversification as adaptive strategies. *Socio-Environmental Systems Modelling* 1: 16102. https://doi.org/10.18174/sesmo.2019a16102
- Bell, A. R., Wrathall, D. J., Mueller, V., Chen, J., Oppenheimer, M., et al. (2021). Migration towards Bangladesh coastlines projected to increase with sea-level rise through 2100. *Environmental Research Letters* 16(2): 024045. https://doi.org/10.1088/1748-9326/abdc5b
- Bert, F. E., Podestá, G. P., Rovere, S. L., et al. (2011). An agent based model to simulate structural and land use changes in agricultural systems of the Argentine pampas. *Ecological Modelling* 222(19): 3486–3499.
- Choquette-Levy, N., Cottier, F., Diouf, N. C., Boukary, A. G., Petit, V., Piguet, E., Sall, S., Visée, C., de Sherbinin, A. & Bell, A. R. (2026). Aspirations in a warming world: modeling migration and education decisions under climate risk in Senegal. *Global Environmental Change* 100: 103215. https://doi.org/10.1016/j.gloenvcha.2026.103215
- Dave, C., Eckel, C., Johnson, C. & Rojas, C. (2010). Eliciting risk preferences: when is simple better? *Journal of Risk and Uncertainty* 41(3): 219–243.
- Feder, G. (1980). Farm size, risk aversion and the adoption of new technology under uncertainty. *Oxford Economic Papers* 32(2): 263–283.
- Grimm, V., Railsback, S. F., Vincenot, C. E., et al. (2020). The ODD protocol for describing agent-based and other simulation models: a second update to improve clarity, replication, and structural realism. *Journal of Artificial Societies and Social Simulation* 23(2): 7.
- Hong, G. (2015). Examining the role of amenities in migration decisions: a structural estimation approach. *Papers in Regional Science* 95(4).
- Kahneman, D. (2003). Maps of bounded rationality: psychology for behavioral economics. *American Economic Review* 93(5): 1449–1475.
- Kahneman, D. & Tversky, A. (1979). Prospect theory: an analysis of decision under risk. *Econometrica* 47(2): 263–291.
- Moon, B. (1995). Paradigms in migration research: exploring "moorings" as a schema. *Progress in Human Geography* 19(4): 504–524.
- Müller, B., Bohn, F., Dreßler, G., et al. (2013). Describing human decisions in agent-based models – ODD+D, an extension of the ODD protocol. *Environmental Modelling & Software* 48: 37–48.
- Rubinstein, A. (1998). *Modeling Bounded Rationality*. MIT Press, Cambridge, MA.
- Schlüter, M., Baeza, A., Dressler, G., et al. (2017). A framework for mapping and comparing behavioural theories in models of social-ecological systems. *Ecological Economics* 131: 21–35.
- Stimson, R. J. & McCrea, R. (2004). A push–pull framework for modelling the relocation of retirees to a retirement village: the Australian experience. *Environment and Planning A* 36(8): 1451–1470.
- Tversky, A. & Kahneman, D. (1992). Advances in prospect theory: cumulative representation of uncertainty. *Journal of Risk and Uncertainty* 5(4): 297–323.
