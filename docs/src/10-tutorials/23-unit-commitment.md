# [Unit Commitment](@id unit-commitment-tutorial)

Unit commitment decides not only how much an asset produces, but which individual units are operating. It is useful when a generator has a minimum stable output, a no-load cost, minimum up and down times, or a maximum time it can stay on.

In this tutorial you will:

1. Compare `none`, `basic`, and `3var` unit commitment on one hourly week.
2. Inspect `units_on`, `start_up`, and `shut_down`.
3. Limit how long the units can stay on with a maximum up time.
4. Start the week from a given commitment state.
5. Coarsen the resolution of unit commitment variables and measure the resulting size and accuracy tradeoff.

For the formulation, see [Unit Commitment Constraints](@ref uc-constraints). The configuration parameters are described in [Unit Commitment constraints](@ref unit-commitment-setup), and the resolution details are covered in [Flexible Time Resolution in the Unit Commitment and Ramping Constraints](@ref flex-time-res-uc).

## The energy system

This case is based on the energy system from the [Basics tutorial](@ref basic-example), with a single 168-hour week selected from the original hourly profiles.

| Asset                 | Units | Capacity per unit | Minimum operating point | UC method |
| --------------------- | ----: | ----------------: | ----------------------: | --------- |
| `ccgt`                | 4     | 0.2 GW            | 40%                     | `3var`    |
| `ocgt`                | 2     | 0.05 GW           | 20%                     | `3var`    |
| `wind`, `solar`, `ens`| 1     |Existing capacities| 0%                      | `none`    |

The `ccgt` and `ocgt` capacities are unchanged in aggregate: four 0.2 GW units provide 0.8 GW and two 0.05 GW units provide 0.1 GW. Their `units_on_cost` values represent the cost of keeping one unit online for one hour.

```@example unit-commitment
import TulipaIO as TIO
import TulipaEnergyModel as TEM
using DuckDB
using DataFrames
using JuMP
using Plots

input_dir = joinpath(@__DIR__, "my-awesome-energy-system/tutorial-uc")

function load_uc_connection()
    connection = DBInterface.connect(DuckDB.DB)
    TIO.read_csv_folder(connection, input_dir)
    return connection
end

connection = load_uc_connection()
asset_data = TIO.get_table(connection, "asset")
select(
    asset_data,
    :asset,
    :type,
    :capacity,
    :unit_commitment,
    :min_operating_point,
    :minimum_down_time,
    :minimum_up_time,
    :maximum_up_time,
)
```

The default data contains the 3-variable formulation for the 'ccgt', 'ocgt'. These two thermal assets are the only assets with unit commitment. The `maximum_up_time` column is empty, so the units can stay on for as long as needed.

For the unit commitment modelling it is also important to consider different cost components, such as the `units_on_cost`, `shut_down_cost`, and `start_up_cost`, which influence the optimal commitment schedule of the thermal units. Let's have a look at these cost parameters in the asset milestone file.

```@example unit-commitment
asset_milestone = filter(
    row -> row.asset in ("ccgt", "ocgt"),
    TIO.get_table(connection, "asset_milestone"),
)
select(
    asset_milestone,
    :asset,
    :milestone_year,
    :units_on_cost,
    :shut_down_cost,
    :start_up_cost
)
```

## Part 1: hourly unit commitment

The helper below creates a fresh model for each comparison. Fresh connections are important because `run_scenario` creates internal tables and writes solution values into the connection.

```@example unit-commitment
function run_uc_case(
    unit_commitment;
    minimum_up_time = nothing,
    minimum_down_time = nothing,
    maximum_up_time = nothing,
    ccgt_initial_state = (;),
    asset_partition = 1,
    flow_partition = nothing,
)
    connection = load_uc_connection()
    DuckDB.query(connection, """
        UPDATE asset
        SET unit_commitment = '$unit_commitment'
        WHERE asset IN ('ccgt', 'ocgt')
    """)
    if !isnothing(minimum_up_time)
        DuckDB.query(connection, """
            UPDATE asset
            SET minimum_up_time = $minimum_up_time
            WHERE asset IN ('ccgt', 'ocgt')
        """)
    end

    if !isnothing(minimum_down_time)
        DuckDB.query(connection, """
            UPDATE asset
            SET minimum_down_time = $minimum_down_time
            WHERE asset IN ('ccgt', 'ocgt')
        """)
    end

    if !isnothing(maximum_up_time)
        DuckDB.query(connection, """
            UPDATE asset
            SET maximum_up_time = $maximum_up_time
            WHERE asset IN ('ccgt', 'ocgt')
        """)
    end

    if unit_commitment == "none"
        DuckDB.query(connection, """
            UPDATE asset
            SET min_operating_point = 0.0,
            WHERE asset IN ('ccgt', 'ocgt')
        """)
    end

    if unit_commitment in ("none", "basic")
        DuckDB.query(connection, """
            UPDATE asset_milestone
            SET shut_down_cost = NULL,
                start_up_cost = NULL
            WHERE asset IN ('ccgt', 'ocgt')
        """)
    end

    if asset_partition > 1
        DuckDB.query(connection, """
            CREATE OR REPLACE TABLE assets_rep_periods_partitions AS
            SELECT * FROM (VALUES
                ('ccgt', 2030, 1, '$asset_partition', 'uniform'),
                ('ocgt', 2030, 1, '$asset_partition', 'uniform')
            ) AS partitions(asset, milestone_year, rep_period, partition, specification)
        """)
    end

    if !isnothing(flow_partition)
        DuckDB.query(connection, """
            CREATE OR REPLACE TABLE flows_rep_periods_partitions AS
            SELECT * FROM (VALUES
                ('ccgt', 'e_demand', 2030, 1, '$flow_partition', 'uniform'),
                ('ocgt', 'e_demand', 2030, 1, '$flow_partition', 'uniform')
            ) AS partitions(from_asset, to_asset, milestone_year, rep_period, partition, specification)
        """)
    end

    for (column, value) in pairs(ccgt_initial_state)
        DuckDB.query(connection, """
            UPDATE asset_milestone
            SET $column = $value
            WHERE asset = 'ccgt'
        """)
    end

    TEM.populate_with_defaults!(connection)
    energy_problem = nothing
    model_build_time = @elapsed begin
        energy_problem = TEM.EnergyProblem(connection; show_log = :none)
        TEM.create_model!(energy_problem; show_log = :none)
    end
    TEM.solve_model!(energy_problem)
    solver_time = JuMP.solve_time(energy_problem.model)
    TEM.save_solution!(energy_problem)
    timings = (; model_build_time, solver_time)
    return connection, energy_problem, timings
end

function plot_ccgt_dispatch_and_commitment(connection; show_commitment = true)
    ccgt_flow = filter(
        row -> row.from_asset == "ccgt" && row.to_asset == "e_demand",
        TIO.get_table(connection, "var_flow"),
    )
    p = plot(
        ccgt_flow.time_block_start,
        ccgt_flow.solution;
        label = "ccgt output",
        xlabel = "Hour",
        ylabel = "GW",
        xlims = (1, 168),
        legend = :topright,
    )

    if show_commitment
        ccgt_units_on = filter(
            row -> row.asset == "ccgt",
            TIO.get_table(connection, "var_units_on"),
        )
        plot!(
            p,
            ccgt_units_on.time_block_start,
            200 .* ccgt_units_on.solution;
            fillrange = 0.4 .* 200 .* ccgt_units_on.solution,
            fillalpha = 0.2,
            label = "ccgt capacity band",
        )
    end

    return p
end
```

### No unit commitment

With `unit_commitment = "none"`, the model dispatches the available capacity economically. It does not create `units_on`, `start_up`, or `shut_down` variables.

```@example unit-commitment
none_connection, none_problem, _ = run_uc_case("none")
(none_objective = none_problem.objective_value,
 variables = JuMP.num_variables(none_problem.model),
 constraints = JuMP.num_constraints(none_problem.model; count_variable_in_set_constraints = false))
```

Let's have a look at the dispatch and commitment of the `ccgt` units without unit commitment variables and constraints.

```@example unit-commitment
plot_ccgt_dispatch_and_commitment(none_connection; show_commitment = false)
```

There is no unit-commitment, so there is no `units_on`, `start_up`, or `shut_down` variables, just the output flow of the `ccgt` units.

!!! info "Must-run assets"
    `none` can still be combined with a positive `min_operating_point` to represent a must-run asset. That creates a minimum-output constraint, but it does not create commitment variables.

### Basic unit commitment

The `basic` formulation adds `units_on`. Output is bounded below by the minimum operating point and above by the capacity of the units that are on.

```@example unit-commitment
basic_connection, basic_problem, _ = run_uc_case("basic")
(basic_objective = basic_problem.objective_value,
 variables = JuMP.num_variables(basic_problem.model),
 constraints = JuMP.num_constraints(basic_problem.model; count_variable_in_set_constraints = false))
```

By adding the `units_on` variables, the model can now represent the commitment state of each unit explicitly and the cost of being online through the parameter `units_on_cost`. Therefore the cost and number of variables and constraints increase compared to the `none` formulation.

The `ccgt` output and its commitment state can be plotted together. The shaded interval is the feasible output band for the committed units.

```@example unit-commitment
plot_ccgt_dispatch_and_commitment(basic_connection)
```

### Three-variable unit commitment

The `3var` formulation adds `start_up` and `shut_down` and links them to changes in `units_on`. It also enforces minimum up and down times.

First use one-hour minimum times. This isolates the difference between the variable sets: the objective is higher since the model now accounts for start-up and shut-down costs.

```@example unit-commitment
threevar_hourly_connection, threevar_hourly_problem, _ = run_uc_case(
    "3var";
    minimum_up_time = 1,
    minimum_down_time = 1,
)
(threevar_hourly_objective = threevar_hourly_problem.objective_value,
 variables = JuMP.num_variables(threevar_hourly_problem.model),
 constraints = JuMP.num_constraints(threevar_hourly_problem.model; count_variable_in_set_constraints = false)
)
```

The cost increases when accounting for start-up and shut-down costs, as reflected in the higher objective value for the `3var` formulation compared to the `basic` formulation. The number of variables and constraints also increases due to the additional transition variables and minimum up/down-time constraints.

Let's have a look at the dispatch and commitment of the `ccgt` units again in this case:

```@example unit-commitment
plot_ccgt_dispatch_and_commitment(threevar_hourly_connection)
```

Since there is a cost on start-up and shut-down, the model will try to minimize the number of transitions, leading to fewer on/off cycles for the `ccgt` units.

Now use the tutorial defaults: `ccgt` has a 12-hour minimum up time and 8-hour minimum down time, while `ocgt` keeps 1-hour limits:

```@example unit-commitment
threevar_connection, threevar_problem, _ = run_uc_case(
    "3var";
)
(threevar_objective = threevar_problem.objective_value,
 variables = JuMP.num_variables(threevar_problem.model),
 constraints = JuMP.num_constraints(threevar_problem.model; count_variable_in_set_constraints = false)
)
```

Once again, the model tries to minimize the number of transitions while respecting the minimum up and down times. but, due to the minimum-time restrictions, it may not always be able to switch units exactly when it would be optimal if the units were allowed to switch freely.

Let's check again the dispatch and commitment of the `ccgt` units under the new minimum up and down time constraints.

```@example unit-commitment
plot_ccgt_dispatch_and_commitment(threevar_connection)
```

The minimum-time restrictions reduce the number of switching opportunities. Compare the commitment and transition variables:

```@example unit-commitment
start_up = TIO.get_table(threevar_connection, "var_start_up")
shut_down = TIO.get_table(threevar_connection, "var_shut_down")
ccgt_units_on = filter(row -> row.asset == "ccgt", TIO.get_table(threevar_connection, "var_units_on"))
ccgt_start_up = filter(row -> row.asset == "ccgt", start_up)
ccgt_shut_down = filter(row -> row.asset == "ccgt", shut_down)

plot(
    ccgt_units_on.time_block_start,
    ccgt_units_on.solution;
    seriestype = :steppost,
    label = "units on",
    xlabel = "Hour",
    ylabel = "Units",
    xlims = (1, 168),
)
scatter!(
    ccgt_start_up.time_block_start,
    ccgt_start_up.solution;
    label = "start-up",
    marker = :utriangle,
)
scatter!(
    ccgt_shut_down.time_block_start,
    ccgt_shut_down.solution;
    label = "shut-down",
    marker = :dtriangle,
)
```

### Maximum up time

The optional `maximum_up_time` parameter limits how long a unit can stay on after it starts: a unit can only be on if it started within the last `maximum_up_time` hours. Since the column is empty in the tutorial data, the previous models do not have any maximum up time constraints:

```@example unit-commitment
length(threevar_problem.model[:maximum_up_time])
```

Now limit both thermal assets to 24 hours of continuous operation. The value must be greater than or equal to the minimum up time, which is 12 hours for `ccgt`; otherwise the data validation fails.

```@example unit-commitment
maxup_connection, maxup_problem, _ = run_uc_case(
    "3var";
    maximum_up_time = 24,
)
(maxup_objective = maxup_problem.objective_value,
 maximum_up_time_constraints = length(maxup_problem.model[:maximum_up_time]),
 variables = JuMP.num_variables(maxup_problem.model),
 constraints = JuMP.num_constraints(maxup_problem.model; count_variable_in_set_constraints = false)
)
```

The model has the same variables and one extra constraint for each hourly block of `ccgt` and `ocgt`. The objective increases because units that ran for more than a day must now be shut down and started again. Compare the number of `ccgt` start-ups with and without the limit:

```@example unit-commitment
ccgt_units_on_maxup = filter(row -> row.asset == "ccgt", TIO.get_table(maxup_connection, "var_units_on"))
ccgt_start_up_maxup = filter(row -> row.asset == "ccgt", TIO.get_table(maxup_connection, "var_start_up"))
(start_ups_without_limit = round(Int, sum(ccgt_start_up.solution)),
 start_ups_with_24h_limit = round(Int, sum(ccgt_start_up_maxup.solution)))
```

The number of units on changes only slightly, because the model can keep the same number of units on by shutting down one unit and starting another one. The constraint limits how long each unit stays on, not how many units are on:

```@example unit-commitment
plot(
    ccgt_units_on.time_block_start,
    ccgt_units_on.solution;
    seriestype = :steppost,
    label = "units on (no maximum up time)",
    xlabel = "Hour",
    ylabel = "Units",
    xlims = (1, 168),
)
plot!(
    ccgt_units_on_maxup.time_block_start,
    ccgt_units_on_maxup.solution;
    seriestype = :steppost,
    label = "units on (24 h maximum up time)",
)
scatter!(
    ccgt_start_up_maxup.time_block_start,
    ccgt_start_up_maxup.solution;
    label = "start-up (24 h maximum up time)",
    marker = :utriangle,
)
```

!!! warning "Maximum up time with several units"
    The `ccgt` asset has four units, so the constraint applies to the total number of start-ups and units on rather than tracking individual units. The single-unit convex-hull result concerns the isolated temporal commitment constraints, not the full model with dispatch, ramping, or investment decisions. See the [maximum up time constraint](@ref maximum-up-time-constraint) for the assumptions.

The unit commitment cases can be compared using the objective and model size:

```@example unit-commitment
comparison = DataFrame(
    mode = ["none", "basic", "3var (1h up/down)", "3var (tutorial defaults)", "3var (24h maximum up time)"],
    objective = [
        none_problem.objective_value,
        basic_problem.objective_value,
        threevar_hourly_problem.objective_value,
        threevar_problem.objective_value,
        maxup_problem.objective_value,
    ],
    variables = [
        JuMP.num_variables(none_problem.model),
        JuMP.num_variables(basic_problem.model),
        JuMP.num_variables(threevar_hourly_problem.model),
        JuMP.num_variables(threevar_problem.model),
        JuMP.num_variables(maxup_problem.model),
    ],
    structural_constraints = [
        JuMP.num_constraints(p.model; count_variable_in_set_constraints = false) for p in
        (none_problem, basic_problem, threevar_hourly_problem, threevar_problem, maxup_problem)
    ],
)
comparison
```

`none` is the least restrictive model. `basic` adds commitment and minimum-output logic, while `3var` adds transition variables and minimum up/down-time logic. The maximum up time adds constraints, but no variables, to the `3var` model.

### Initial state

The tutorial data does not define an initial state, so the commitment of the first hour is linked to the last hour of the week (cyclic condition), and only the change between these two hours counts as a start-up or shut-down. The optional [initial state](@ref unit-commitment-initial-state-setup) columns of `asset_milestone` fix the commitment before the first hour instead. Assume that two `ccgt` units have been on for 4 hours and the other two have been off for 2 hours:

```@example unit-commitment
initial_connection, initial_problem, _ = run_uc_case(
    "3var";
    ccgt_initial_state = (
        initial_units_on = 2,
        initial_units_on_duration = 4,
        initial_units_off_duration = 2,
    ),
)
(initial_state_objective = initial_problem.objective_value,
 cyclic_objective = threevar_problem.objective_value)
```

With the 12-hour minimum up time, the two initially-on units must stay on during the first 8 hours, and with the 8-hour minimum down time, the two initially-off units must stay off during the first 6 hours. The last hour must also have at least two units on, so the model cannot benefit from ending the week with fewer units on than at its start.

```@example unit-commitment
ccgt_units_on_initial = filter(row -> row.asset == "ccgt", TIO.get_table(initial_connection, "var_units_on"))
plot(
    ccgt_units_on.time_block_start,
    ccgt_units_on.solution;
    seriestype = :steppost,
    label = "units on (cyclic condition)",
    xlabel = "Hour",
    ylabel = "Units",
    xlims = (1, 48),
)
plot!(
    ccgt_units_on_initial.time_block_start,
    ccgt_units_on_initial.solution;
    seriestype = :steppost,
    label = "units on (initial state)",
)
```

## Part 2: coarser commitment resolution

The resolution of `units_on`, `start_up`, and `shut_down` is controlled by `assets_rep_periods_partitions`. A partition of `4` means that one commitment variable represents a four-hour block. This can reduce the number of integer variables substantially.

The output-flow resolution is separate. If the flow remains hourly, the model can still dispatch hourly while the commitment state changes only every four hours. Coarsening both the commitment variables and the thermal output flows reduces the model further, but can change the dispatch more noticeably.

We use the hourly 3var case as the reference and measure the objective gap:

```@example unit-commitment
hourly_reference = threevar_problem.objective_value
partitions = [1, 2, 3, 4]

function partition_sweep(; coarsen_flows = false)
    rows = NamedTuple[]
    for partition in partitions
        connection, problem, timings = run_uc_case(
            "3var";
            asset_partition = partition,
            flow_partition = coarsen_flows ? partition : nothing,
        )
        push!(rows, (
            partition,
            objective = problem.objective_value,
            objective_gap = 100 * (problem.objective_value / hourly_reference - 1),
            variables = JuMP.num_variables(problem.model),
            structural_constraints = JuMP.num_constraints(
                problem.model;
                count_variable_in_set_constraints = false,
            ),
            units_on_rows = DataFrames.nrow(TIO.get_table(connection, "var_units_on")),
            model_build_time = timings.model_build_time,
            solver_time = timings.solver_time,
        ))
    end
    return DataFrame(rows)
end

asset_partition_results = partition_sweep()
flow_partition_results = partition_sweep(; coarsen_flows = true)
```

The first sweep changes only the commitment resolution. The second also coarsens the two thermal output flows. Compare the results:

```@example unit-commitment
rename(copy(asset_partition_results), :objective_gap => Symbol("objective gap (%)"))
```

```@example unit-commitment
rename(copy(flow_partition_results), :objective_gap => Symbol("objective gap (%)"))
```

Select the largest partition whose objective gap remains below 1%:

```@example unit-commitment
acceptable = filter(:objective_gap => gap -> gap <= 1.0, asset_partition_results)
selected_partition = maximum(acceptable.partition)
selected_partition
```

For this case, the asset-only sweep selects partition 2. The exact value is data-dependent: a partition that is acceptable for one demand and availability profile may be too coarse for another.

```@example unit-commitment
plot(
    asset_partition_results.partition,
    asset_partition_results.objective_gap;
    marker = :circle,
    label = "Output flows: hourly",
    xlabel = "Partition (hours)",
    ylabel = "Objective gap (%)",
)
plot!(
    flow_partition_results.partition,
    flow_partition_results.objective_gap;
    marker = :diamond,
    label = "Output flows: same as UC partition",
)
hline!([1.0]; linestyle = :dash, label = "1% objective gap vs fully hourly model")
```

A coarser partition reduces integer variables and structural constraints, but it restricts when a unit can change state. Always compare against a sufficiently resolved reference and choose the coarsest partition that preserves the accuracy needed for the study.

The same sweep also illustrates the scalability trade-off. Model-build time measures the creation of `EnergyProblem` and the JuMP model. Solver time is reported by the optimizer and excludes model creation and solution extraction.

```@example unit-commitment
timing_plot = plot(; layout = (2, 1), size = (800, 700), link = :x)
for (results, label, marker) in (
    (asset_partition_results, "Output flows: hourly", :circle),
    (flow_partition_results, "Output flows: same as UC partition", :diamond),
)
    plot!(
        timing_plot[1],
        results.partition,
        results.model_build_time;
        marker,
        label,
        ylabel = "Model-build time (s)",
    )
    plot!(
        timing_plot[2],
        results.partition,
        results.solver_time;
        marker,
        label,
        xlabel = "Partition (hours)",
        ylabel = "Solver time (s)",
    )
end
timing_plot
```

These timings are illustrative and machine-dependent. The earlier examples warm up the model-building code before the sweep, while `JuMP.solve_time` reports time inside the optimizer and excludes Julia compilation.

!!! tip
    The 1% objective-gap threshold is measured against the fully hourly model and is a decision criterion for this tutorial case, not a universal guarantee. Validate the selected resolution for the scenarios, assets, and objective components in your own model.

!!! info "Try it yourself"
    1. Change `minimum_up_time` and `minimum_down_time` and repeat the partition sweep.
    2. Set `unit_commitment_integer = false` for the thermal assets and compare the relaxed model size and objective.
    3. Add ramping and inspect how the flow resolution affects the ramping constraints.
    4. Run `run_uc_case("3var"; maximum_up_time = 6)` and read the data validation error: the maximum up time of `ccgt` is lower than its minimum up time.
    5. Combine `maximum_up_time` with a coarser `asset_partition` and check how the maximum up time window is rounded up to whole commitment blocks.
