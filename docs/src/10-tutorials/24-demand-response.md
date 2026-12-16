# [Demand Response: Shifting with Recovery](@id demand-response-tutorial)

This tutorial enables the initial demand-response (DR) method on a consumer. It allows demand to increase or decrease within each modeled time block, subject to a per-block limit, and requires shifted energy to net to zero within each recovery window. For the mathematical formulation, see [Demand Response (Shifting with Recovery)](@ref demand-response-formulation); for the input parameters, see [Demand Response](@ref demand-response-how-to).

## Load an example system

The small Tiny test system is used here to keep the example reproducible. The model data are loaded into an in-memory DuckDB connection; the updates below affect only this connection.

```@example demand-response
import TulipaEnergyModel as TEM
import TulipaIO as TIO
using DBInterface
using DuckDB
using JuMP

input_dir = normpath(joinpath(@__DIR__, "../../../test/inputs/Tiny"))
connection = DBInterface.connect(DuckDB.DB)
TIO.read_csv_folder(connection, input_dir)
TEM.populate_with_defaults!(connection)
```

## Enable demand response

Set the method on a consumer asset, then configure its flexibility fraction, recovery-window length, and optional cost for the relevant milestone year. Here, `dr_window_blocks = 2` means two consecutive DR blocks, not a fixed two-hour duration.

```@example demand-response
DuckDB.query(connection, """
    UPDATE asset
    SET demand_response_method = 'shifting_with_recovery'
    WHERE asset = 'demand'
""")

DuckDB.query(connection, """
    UPDATE asset_milestone
    SET dr_max_shift_fraction = 0.2,
        dr_window_blocks = 2,
        dr_transaction_cost = 0.0
    WHERE asset = 'demand' AND milestone_year = 2030
""")
```

## Build, solve, and inspect

Create and solve the model as usual. The solution tables report the upward and downward deviations for each DR block.

```@example demand-response
energy_problem = TEM.EnergyProblem(connection)
TEM.create_model!(energy_problem)
TEM.solve_model!(energy_problem)
TEM.save_solution!(energy_problem)

dr_solution = collect(DuckDB.query(connection, """
    SELECT
        increase.time_block_start,
        increase.time_block_end,
        increase.solution AS demand_increase,
        decrease.solution AS demand_decrease,
        COALESCE(increase.solution, 0.0) - COALESCE(decrease.solution, 0.0) AS net_change
    FROM var_dr_demand_increase AS increase
    INNER JOIN var_dr_demand_decrease AS decrease
        ON increase.asset = decrease.asset
        AND increase.milestone_year = decrease.milestone_year
        AND increase.rep_period = decrease.rep_period
        AND increase.time_block_start = decrease.time_block_start
        AND increase.time_block_end = decrease.time_block_end
    WHERE increase.asset = 'demand'
    ORDER BY increase.milestone_year, increase.rep_period, increase.time_block_start
"""))
dr_solution
```

Each displayed deviation is a block-level power change. The recovery equality weights it by block duration, so energy increases and decreases balance within each window. Windows end at representative-period boundaries; any final remainder is its own shorter, fully balanced window rather than being added to the preceding window.

## Add saturation limits

Level 2 keeps the same shifts and recovery windows, while limiting cumulative net shifting within each window. The two fractions are independent and are measured against that window's baseline demand volume.

```@example demand-response
saturation_connection = DuckDB.DBInterface.connect(DuckDB.DB)
TIO.read_csv_folder(saturation_connection, input_dir)
TEM.populate_with_defaults!(saturation_connection)

DuckDB.query(saturation_connection, """
    UPDATE asset
    SET demand_response_method = 'shifting_with_recovery_and_saturation'
    WHERE asset = 'demand'
""")

DuckDB.query(saturation_connection, """
    UPDATE asset_milestone
    SET dr_max_shift_fraction = 0.2,
        dr_window_blocks = 2,
        dr_transaction_cost = 0.0,
        dr_saturation_up_fraction = 0.1,
        dr_saturation_down_fraction = 0.05
    WHERE asset = 'demand' AND milestone_year = 2030
""")

saturation_problem = TEM.EnergyProblem(saturation_connection)
TEM.create_model!(saturation_problem)
TEM.solve_model!(saturation_problem)
TEM.save_solution!(saturation_problem)

collect(DuckDB.query(saturation_connection, """
    SELECT asset, rep_period, window_id, time_block_start, time_block_end, solution
    FROM var_dr_saturation
    WHERE asset = 'demand'
    ORDER BY rep_period, window_id, time_block_start
"""))
```

The saturation state is dimensionless: it accumulates each block's net shifted volume divided by the baseline volume of its recovery window. Positive and negative state limits can differ. The existing recovery equality still requires each window to finish at zero.
