@testsnippet DemandResponseSetup begin
    function _dr_tiny_fixture(; max_shift_fraction = 0.2, shifting_cost = 0.0, window_blocks = 2)
        dir = joinpath(INPUT_FOLDER, "Tiny")
        connection = DBInterface.connect(DuckDB.DB)
        _read_csv_folder(connection, dir)
        DuckDB.query(
            connection,
            "UPDATE asset
             SET demand_response_method = 'simple'
             WHERE asset = 'demand'",
        )
        DuckDB.query(
            connection,
            "UPDATE asset_milestone
             SET dr_max_shift_fraction = $max_shift_fraction,
                 dr_shifting_cost = $shifting_cost,
                 dr_window_blocks = $window_blocks
             WHERE asset = 'demand'",
        )
        return connection
    end

    # Its three-timestep flow partition exercises block-based DR indexing.
    function _dr_variable_resolution_fixture(;
        max_shift_fraction = 0.3,
        shifting_cost = 0.0,
        window_blocks = 2,
    )
        dir = joinpath(INPUT_FOLDER, "Variable Resolution")
        connection = DBInterface.connect(DuckDB.DB)
        _read_csv_folder(connection, dir)
        DuckDB.query(
            connection,
            "UPDATE asset
             SET demand_response_method = 'simple'
             WHERE asset = 'demand'",
        )
        DuckDB.query(
            connection,
            "UPDATE asset_milestone
             SET dr_max_shift_fraction = $max_shift_fraction,
                 dr_shifting_cost = $shifting_cost,
                 dr_window_blocks = $window_blocks
             WHERE asset = 'demand'",
        )
        return connection
    end
end

@testitem "Demand response disabled leaves the model unchanged" setup =
    [CommonSetup, DemandResponseSetup] tags = [:integration, :fast] begin
    dir = joinpath(INPUT_FOLDER, "Tiny")
    baseline_connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(baseline_connection, dir)
    baseline = TulipaEnergyModel.EnergyProblem(baseline_connection)
    TulipaEnergyModel.create_model!(baseline)
    TulipaEnergyModel.solve_model!(baseline)

    n_dr =
        only(DuckDB.query(baseline_connection, "SELECT COUNT(*) AS n FROM var_dr_demand_increase")).n
    @test n_dr == 0
    costs = baseline.expressions[:demand_response_shifting_cost_per_scenario].expressions[:cost]
    @test iszero(only(costs))
    @test iszero(baseline.model[:demand_response_shifting_cost])
    @test baseline.objective_value !== nothing
end

@testitem "Demand response variables and windows are created" setup =
    [CommonSetup, DemandResponseSetup] tags = [:integration, :fast] begin
    connection = _dr_tiny_fixture(; window_blocks = 2)
    energy_problem = TulipaEnergyModel.EnergyProblem(connection)

    n_inc = only(DuckDB.query(connection, "SELECT COUNT(*) AS n FROM var_dr_demand_increase")).n
    n_dec = only(DuckDB.query(connection, "SELECT COUNT(*) AS n FROM var_dr_demand_decrease")).n
    n_saturation = only(DuckDB.query(connection, "SELECT COUNT(*) AS n FROM var_dr_saturation")).n
    @test n_inc > 0
    @test n_inc == n_dec
    @test n_saturation == 0

    n_windows = only(DuckDB.query(connection, "SELECT COUNT(*) AS n FROM cons_dr_window_balance")).n
    expected_windows = only(
        DuckDB.query(
            connection,
            "WITH counts AS (
                SELECT asset, milestone_year, rep_period, COUNT(*) AS n_blocks
                FROM var_dr_demand_increase
                GROUP BY asset, milestone_year, rep_period
            )
            SELECT SUM(CEIL(n_blocks::DOUBLE / 2)) AS n FROM counts",
        ),
    ).n
    @test n_windows == expected_windows
end

@testitem "Demand response solves and net-zero window recovery holds" setup =
    [CommonSetup, DemandResponseSetup] tags = [:integration, :fast] begin
    connection = _dr_tiny_fixture(; max_shift_fraction = 0.3, window_blocks = 2)
    energy_problem = TulipaEnergyModel.EnergyProblem(connection)
    TulipaEnergyModel.create_model!(energy_problem)
    TulipaEnergyModel.solve_model!(energy_problem)
    @test JuMP.termination_status(energy_problem.model) == JuMP.MOI.OPTIMAL

    for cons in energy_problem.model[:dr_window_balance]
        @test JuMP.normalized_rhs(cons) == 0.0
        @test JuMP.value(cons) ≈ 0.0 atol = 1e-8
    end
end

@testitem "Demand response with flexibility does not increase cost" setup =
    [CommonSetup, DemandResponseSetup] tags = [:integration, :fast] begin
    dir = joinpath(INPUT_FOLDER, "Tiny")
    baseline_connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(baseline_connection, dir)
    baseline = TulipaEnergyModel.EnergyProblem(baseline_connection)
    TulipaEnergyModel.create_model!(baseline)
    TulipaEnergyModel.solve_model!(baseline)

    connection = _dr_tiny_fixture(; max_shift_fraction = 0.3, shifting_cost = 0.0)
    energy_problem = TulipaEnergyModel.EnergyProblem(connection)
    TulipaEnergyModel.create_model!(energy_problem)
    TulipaEnergyModel.solve_model!(energy_problem)

    @test energy_problem.objective_value <= baseline.objective_value + 1e-6
end

@testitem "Validation rejects demand response on non-consumer assets" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        "UPDATE asset
         SET demand_response_method = 'simple'
         WHERE asset = 'ccgt'",
    )
    error_messages = TEM._validate_demand_response!(String[], connection)
    @test length(error_messages) > 0
    @test any(occursin("consumer", msg) for msg in error_messages)
end

@testitem "Validation rejects out-of-range demand response parameters" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        "UPDATE asset
         SET demand_response_method = 'simple'
         WHERE asset = 'demand'",
    )
    DuckDB.query(
        connection,
        "UPDATE asset_milestone
         SET dr_max_shift_fraction = 1.5, dr_window_blocks = 0
         WHERE asset = 'demand'",
    )
    error_messages = TEM._validate_demand_response!(String[], connection)
    @test length(error_messages) > 0
end

@testitem "Saturation mode requires valid up and down fractions" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        "UPDATE asset
         SET demand_response_method = 'saturation'
         WHERE asset = 'demand'",
    )

    error_messages = TEM._validate_demand_response!(String[], connection)
    @test any(occursin("dr_saturation_up_fraction", message) for message in error_messages)
    @test any(occursin("dr_saturation_down_fraction", message) for message in error_messages)

    DuckDB.query(
        connection,
        "UPDATE asset_milestone
         SET dr_max_shift_fraction = 0.2,
             dr_saturation_up_fraction = 0.1,
             dr_saturation_down_fraction = 0.05
         WHERE asset = 'demand'",
    )
    @test isempty(TEM._validate_demand_response!(String[], connection))

    DuckDB.query(
        connection,
        "UPDATE asset_milestone SET dr_saturation_up_fraction = 0.11 WHERE asset = 'demand'",
    )
    error_messages = TEM._validate_demand_response!(String[], connection)
    @test any(occursin("cannot exceed half", message) for message in error_messages)

    DuckDB.query(
        connection,
        "UPDATE asset_milestone
         SET dr_saturation_up_fraction = 0.08,
             dr_saturation_down_fraction = 0.11
         WHERE asset = 'demand'",
    )
    error_messages = TEM._validate_demand_response!(String[], connection)
    @test any(occursin("dr_saturation_down_fraction", message) for message in error_messages)
    @test any(occursin("cannot exceed half", message) for message in error_messages)

    DuckDB.query(
        connection,
        "UPDATE asset_milestone SET dr_saturation_up_fraction = 1.1 WHERE asset = 'demand'",
    )
    error_messages = TEM._validate_demand_response!(String[], connection)
    @test any(occursin("should be between 0 and 1", message) for message in error_messages)
end

@testitem "Demand response shifting cost has a small default" setup = [CommonSetup] tags =
    [:unit, :data_preparation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        "UPDATE asset_milestone SET dr_shifting_cost = NULL WHERE asset = 'demand'",
    )

    TEM.populate_with_defaults!(connection)
    cost = only(
        DuckDB.query(
            connection,
            "SELECT dr_shifting_cost FROM asset_milestone WHERE asset = 'demand'",
        ),
    ).dr_shifting_cost
    @test cost ≈ 1e-9
end

@testitem "Saturation mode bounds normalized cumulative shifting" setup =
    [CommonSetup, DemandResponseSetup] tags = [:integration, :fast] begin
    connection = _dr_tiny_fixture(; max_shift_fraction = 0.3, window_blocks = 2)
    DuckDB.query(
        connection,
        "UPDATE asset
         SET demand_response_method = 'saturation'
         WHERE asset = 'demand'",
    )
    DuckDB.query(
        connection,
        "UPDATE asset_milestone
         SET dr_saturation_up_fraction = 0.1, dr_saturation_down_fraction = 0.05
         WHERE asset = 'demand'",
    )

    energy_problem = TulipaEnergyModel.EnergyProblem(connection)
    n_states = only(DuckDB.query(connection, "SELECT COUNT(*) AS n FROM var_dr_saturation")).n
    n_state_constraints =
        only(DuckDB.query(connection, "SELECT COUNT(*) AS n FROM cons_dr_saturation")).n
    @test n_states > 0
    @test n_state_constraints == n_states

    TulipaEnergyModel.create_model!(energy_problem)
    saturation_variables = energy_problem.variables[:dr_saturation].container
    @test length(saturation_variables) == n_states
    saturation_names = [
        JuMP.name(variable) for variable in JuMP.all_variables(energy_problem.model) if
        startswith(JuMP.name(variable), "dr_saturation[")
    ]
    @test length(saturation_names) == n_states
    @test length(unique(saturation_names)) == n_states
    for saturation_variable in saturation_variables
        @test JuMP.lower_bound(saturation_variable) ≈ -0.05
        @test JuMP.upper_bound(saturation_variable) ≈ 0.1
    end

    increase_variables = energy_problem.variables[:dr_demand_increase].container
    decrease_variables = energy_problem.variables[:dr_demand_decrease].container
    saturation_constraints = energy_problem.model[:dr_saturation]
    transition_rows = DuckDB.query(
        connection,
        "SELECT saturation_id, increase_id, decrease_id,
                    previous_saturation_id, block_duration, window_id
             FROM cons_dr_saturation
             ORDER BY id",
    )
    transitions = collect(transition_rows)
    @test length(saturation_constraints) == length(transitions)

    window_scales = Dict{Int,Float64}()
    for (constraint, row) in zip(saturation_constraints, transitions)
        constraint_function = JuMP.constraint_object(constraint).func
        @test JuMP.coefficient(constraint_function, saturation_variables[row.saturation_id]) ≈ 1.0
        if !ismissing(row.previous_saturation_id)
            @test JuMP.coefficient(
                constraint_function,
                saturation_variables[row.previous_saturation_id],
            ) ≈ -1.0
        end

        increase_coefficient =
            JuMP.coefficient(constraint_function, increase_variables[row.increase_id])
        decrease_coefficient =
            JuMP.coefficient(constraint_function, decrease_variables[row.decrease_id])
        @test increase_coefficient < 0.0
        @test decrease_coefficient ≈ -increase_coefficient

        window_scale = -increase_coefficient / row.block_duration
        if haskey(window_scales, row.window_id)
            @test window_scale ≈ window_scales[row.window_id]
        else
            window_scales[row.window_id] = window_scale
        end
    end

    TulipaEnergyModel.solve_model!(energy_problem)
    @test JuMP.termination_status(energy_problem.model) == JuMP.MOI.OPTIMAL
    TulipaEnergyModel.save_solution!(energy_problem)
    @test all(
        -0.05 - 1e-6 <= row.solution <= 0.1 + 1e-6 for
        row in DuckDB.query(connection, "SELECT solution FROM var_dr_saturation")
    )
end

@testitem "Saturation zero baseline keeps the normalized state at zero" setup =
    [CommonSetup, DemandResponseSetup] tags = [:integration, :fast] begin
    connection = _dr_tiny_fixture(; max_shift_fraction = 0.3, window_blocks = 2)
    DuckDB.query(
        connection,
        "UPDATE asset
         SET demand_response_method = 'saturation'
         WHERE asset = 'demand'",
    )
    DuckDB.query(
        connection,
        "UPDATE asset_milestone
         SET peak_demand = 0.0,
             dr_saturation_up_fraction = 0.1,
             dr_saturation_down_fraction = 0.05
         WHERE asset = 'demand'",
    )

    energy_problem = TulipaEnergyModel.EnergyProblem(connection)
    TulipaEnergyModel.create_model!(energy_problem)
    saturation_variables = energy_problem.variables[:dr_saturation].container
    increase_variables = energy_problem.variables[:dr_demand_increase].container
    decrease_variables = energy_problem.variables[:dr_demand_decrease].container
    transitions = collect(
        DuckDB.query(
            connection,
            "SELECT saturation_id, increase_id, decrease_id, block_duration
             FROM cons_dr_saturation
             ORDER BY id",
        ),
    )
    saturation_constraints = energy_problem.model[:dr_saturation]

    @test length(saturation_constraints) == length(transitions)
    for (constraint, row) in zip(saturation_constraints, transitions)
        constraint_function = JuMP.constraint_object(constraint).func
        @test JuMP.coefficient(constraint_function, increase_variables[row.increase_id]) ≈
              -row.block_duration
        @test JuMP.coefficient(constraint_function, decrease_variables[row.decrease_id]) ≈
              row.block_duration
    end

    TulipaEnergyModel.solve_model!(energy_problem)
    @test JuMP.termination_status(energy_problem.model) == JuMP.MOI.OPTIMAL
    TulipaEnergyModel.save_solution!(energy_problem)
    @test all(
        iszero(row.solution) for
        row in DuckDB.query(connection, "SELECT solution FROM var_dr_saturation")
    )
end

@testitem "DR variable resolution: blocks follow flow partition, not raw timesteps" setup =
    [CommonSetup, DemandResponseSetup] tags = [:integration, :fast] begin
    connection = _dr_variable_resolution_fixture(; window_blocks = 1)
    TulipaEnergyModel.EnergyProblem(connection)

    rows = collect(
        DuckDB.query(
            connection,
            "SELECT time_block_start, time_block_end,
                    time_block_end - time_block_start + 1 AS block_len
             FROM var_dr_demand_increase
             ORDER BY time_block_start",
        ),
    )

    @test length(rows) == 2
    @test rows[1].time_block_start == 1
    @test rows[1].time_block_end == 3
    @test rows[1].block_len == 3
    @test rows[2].time_block_start == 4
    @test rows[2].time_block_end == 6
    @test rows[2].block_len == 3
end

@testitem "DR variable resolution: window_blocks counts blocks, not hours" setup =
    [CommonSetup, DemandResponseSetup] tags = [:integration, :fast] begin
    connection = _dr_variable_resolution_fixture(; window_blocks = 2)
    TulipaEnergyModel.EnergyProblem(connection)

    windows = collect(DuckDB.query(
        connection,
        "SELECT time_block_start, time_block_end
         FROM cons_dr_window_balance
         ORDER BY time_block_start",
    ))

    @test length(windows) == 1
    @test windows[1].time_block_start == 1
    @test windows[1].time_block_end == 6
end

@testitem "DR variable resolution: final recovery window keeps its remainder blocks" setup =
    [CommonSetup, DemandResponseSetup] tags = [:integration, :fast] begin
    connection = _dr_variable_resolution_fixture(; max_shift_fraction = 0.3, window_blocks = 2)
    DuckDB.query(
        connection,
        "UPDATE flows_rep_periods_partitions
         SET specification = 'explicit', partition = '2;2;2'
         WHERE from_asset = 'balance' AND to_asset = 'demand'",
    )
    energy_problem = TulipaEnergyModel.EnergyProblem(connection)

    windows = collect(DuckDB.query(
        connection,
        "SELECT time_block_start, time_block_end
         FROM cons_dr_window_balance
         ORDER BY time_block_start",
    ))
    @test length(windows) == 2
    @test (windows[1].time_block_start, windows[1].time_block_end) == (1, 4)
    @test (windows[2].time_block_start, windows[2].time_block_end) == (5, 6)

    TulipaEnergyModel.create_model!(energy_problem)
    TulipaEnergyModel.solve_model!(energy_problem)
    @test JuMP.termination_status(energy_problem.model) == JuMP.MOI.OPTIMAL
    TulipaEnergyModel.save_solution!(energy_problem)

    net_by_window = collect(
        DuckDB.query(
            connection,
            "SELECT w.window_id,
                SUM((COALESCE(i.solution, 0.0) - COALESCE(d.solution, 0.0))
                    * (i.time_block_end - i.time_block_start + 1)) AS net_mwh
         FROM cons_dr_window_balance AS w
         JOIN var_dr_demand_increase AS i
           ON i.asset = w.asset AND i.milestone_year = w.milestone_year
          AND i.rep_period = w.rep_period
          AND i.time_block_start >= w.time_block_start
          AND i.time_block_end <= w.time_block_end
         JOIN var_dr_demand_decrease AS d
           ON d.asset = i.asset AND d.milestone_year = i.milestone_year
          AND d.rep_period = i.rep_period
          AND d.time_block_start = i.time_block_start
          AND d.time_block_end = i.time_block_end
         GROUP BY w.window_id
         ORDER BY w.window_id",
        ),
    )
    @test length(net_by_window) == 2
    @test all(abs(row.net_mwh) < 1e-6 for row in net_by_window)
end

@testitem "DR recovery windows do not cross representative periods" setup = [CommonSetup] tags =
    [:integration, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "TwoStage-StochOpt RPs per Scenario"))
    DuckDB.query(
        connection,
        "UPDATE asset
         SET demand_response_method = 'simple'
         WHERE asset = 'e_demand'",
    )
    DuckDB.query(
        connection,
        "UPDATE asset_milestone
         SET dr_max_shift_fraction = 0.2,
             dr_window_blocks = 2,
             dr_shifting_cost = 0.0
         WHERE asset = 'e_demand'",
    )
    TulipaEnergyModel.EnergyProblem(connection)

    windows_by_rep_period = collect(
        DuckDB.query(
            connection,
            "WITH dr_blocks AS (
            SELECT asset, milestone_year, rep_period, COUNT(*) AS n_blocks
            FROM var_dr_demand_increase
            WHERE asset = 'e_demand'
            GROUP BY asset, milestone_year, rep_period
         ), dr_windows AS (
            SELECT asset, milestone_year, rep_period, COUNT(*) AS n_windows,
                   MIN(time_block_start) AS first_start,
                   MAX(time_block_end) AS final_end
            FROM cons_dr_window_balance
            WHERE asset = 'e_demand'
            GROUP BY asset, milestone_year, rep_period
         )
         SELECT
            blocks.milestone_year,
            blocks.rep_period,
            blocks.n_blocks,
            windows.n_windows,
            windows.first_start,
            windows.final_end,
            rep_periods_data.num_timesteps
         FROM dr_blocks AS blocks
         INNER JOIN dr_windows AS windows
            ON blocks.asset = windows.asset
            AND blocks.milestone_year = windows.milestone_year
            AND blocks.rep_period = windows.rep_period
         INNER JOIN rep_periods_data
            ON blocks.milestone_year = rep_periods_data.milestone_year
            AND blocks.rep_period = rep_periods_data.rep_period
         ORDER BY blocks.milestone_year, blocks.rep_period",
        ),
    )

    @test length(windows_by_rep_period) > 1
    for row in windows_by_rep_period
        @test row.n_windows == ceil(Int, row.n_blocks / 2)
        @test row.first_start == 1
        @test row.final_end == row.num_timesteps
    end
end

@testitem "DR uniform partition remainder closes at the RP boundary" setup = [CommonSetup] tags =
    [:integration, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Power-flow"))
    DuckDB.query(
        connection,
        "UPDATE asset
         SET demand_response_method = 'simple'
         WHERE asset = 'demand'",
    )
    DuckDB.query(
        connection,
        "UPDATE asset_milestone
         SET dr_max_shift_fraction = 0.2,
             dr_window_blocks = 3,
             dr_shifting_cost = 0.0
         WHERE asset = 'demand'",
    )
    DuckDB.query(
        connection,
        "UPDATE flows_rep_periods_partitions
         SET specification = 'uniform', partition = '5'
         WHERE to_asset = 'demand'",
    )
    TulipaEnergyModel.EnergyProblem(connection)

    blocks = collect(DuckDB.query(
        connection,
        "SELECT time_block_start, time_block_end
         FROM var_dr_demand_increase
         WHERE asset = 'demand' AND rep_period = 1
         ORDER BY time_block_start",
    ))
    @test [(row.time_block_start, row.time_block_end) for row in blocks] == [(1, 5), (6, 10), (11, 15), (16, 24)]

    windows = collect(DuckDB.query(
        connection,
        "SELECT time_block_start, time_block_end
         FROM cons_dr_window_balance
         WHERE asset = 'demand' AND rep_period = 1
         ORDER BY time_block_start",
    ))
    @test [(row.time_block_start, row.time_block_end) for row in windows] == [(1, 15), (16, 24)]
end

@testitem "DR variable resolution: window balance uses block duration as weight" setup =
    [CommonSetup, DemandResponseSetup] tags = [:integration, :fast] begin
    connection = _dr_variable_resolution_fixture(; max_shift_fraction = 0.3, window_blocks = 2)
    DuckDB.query(
        connection,
        "UPDATE flows_rep_periods_partitions
         SET specification = 'math', partition = '1x2+1x4'
         WHERE from_asset = 'balance' AND to_asset = 'demand'
             AND milestone_year = 2030 AND rep_period = 1",
    )
    energy_problem = TulipaEnergyModel.EnergyProblem(connection)
    TulipaEnergyModel.create_model!(energy_problem)
    TulipaEnergyModel.solve_model!(energy_problem)

    @test JuMP.termination_status(energy_problem.model) == JuMP.MOI.OPTIMAL

    blocks = collect(
        DuckDB.query(
            connection,
            "SELECT increase.id AS increase_id, decrease.id AS decrease_id,
                    increase.time_block_start, increase.time_block_end,
                    increase.time_block_end - increase.time_block_start + 1 AS duration
             FROM var_dr_demand_increase AS increase
             JOIN var_dr_demand_decrease AS decrease
               ON increase.asset = decrease.asset
              AND increase.milestone_year = decrease.milestone_year
              AND increase.rep_period = decrease.rep_period
              AND increase.time_block_start = decrease.time_block_start
              AND increase.time_block_end = decrease.time_block_end
             WHERE increase.asset = 'demand'
             ORDER BY increase.time_block_start",
        ),
    )
    @test [row.duration for row in blocks] == [2, 4]
    recovery_constraint = only(energy_problem.model[:dr_window_balance])
    recovery_function = JuMP.constraint_object(recovery_constraint).func
    for row in blocks
        @test JuMP.coefficient(
            recovery_function,
            energy_problem.variables[:dr_demand_increase].container[row.increase_id],
        ) ≈ row.duration
        @test JuMP.coefficient(
            recovery_function,
            energy_problem.variables[:dr_demand_decrease].container[row.decrease_id],
        ) ≈ -row.duration
    end

    for cons in energy_problem.model[:dr_window_balance]
        @test JuMP.normalized_rhs(cons) == 0.0
    end

    TulipaEnergyModel.save_solution!(energy_problem)
    net_by_window = collect(
        DuckDB.query(
            connection,
            "SELECT w.window_id,
                SUM((COALESCE(i.solution, 0.0) - COALESCE(d.solution, 0.0))
                    * (i.time_block_end - i.time_block_start + 1)) AS net_mwh
         FROM cons_dr_window_balance AS w
         JOIN var_dr_demand_increase AS i
           ON i.asset = w.asset AND i.milestone_year = w.milestone_year
          AND i.rep_period = w.rep_period
          AND i.time_block_start >= w.time_block_start
          AND i.time_block_end   <= w.time_block_end
                 JOIN var_dr_demand_decrease AS d
                     ON d.asset = i.asset AND d.milestone_year = i.milestone_year
                    AND d.rep_period = i.rep_period
                    AND d.time_block_start = i.time_block_start
                    AND d.time_block_end = i.time_block_end
         GROUP BY w.window_id",
        ),
    )

    for row in net_by_window
        @test abs(row.net_mwh) < 1e-6
    end
end

@testitem "DR variable resolution: enabling DR does not increase cost" setup =
    [CommonSetup, DemandResponseSetup] tags = [:integration, :fast] begin
    dir = joinpath(INPUT_FOLDER, "Variable Resolution")
    baseline_connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(baseline_connection, dir)
    baseline = TulipaEnergyModel.EnergyProblem(baseline_connection)
    TulipaEnergyModel.create_model!(baseline)
    TulipaEnergyModel.solve_model!(baseline)

    connection = _dr_variable_resolution_fixture(; max_shift_fraction = 0.3, shifting_cost = 0.0)
    energy_problem = TulipaEnergyModel.EnergyProblem(connection)
    TulipaEnergyModel.create_model!(energy_problem)
    TulipaEnergyModel.solve_model!(energy_problem)

    @test energy_problem.objective_value <= baseline.objective_value + 1e-6
end
