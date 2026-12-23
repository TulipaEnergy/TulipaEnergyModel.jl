@testsnippet RollingHorizonSaveSetup begin
    connection = DBInterface.connect(DuckDB.DB)
    horizon_length = 10
    opt_window_length = 6
    move_forward = 4
    columns = [:asset, :time_block_start, :time_block_end, :solution]

    _create_table_for_tests(
        connection,
        "initial_solution",
        [("battery", t, t, -t) for t in 1:horizon_length],
        columns,
    )
    _create_table_for_tests(
        connection,
        "var_test",
        [("battery", t, t, 100 + t) for t in 1:opt_window_length],
        columns,
    )
    DuckDB.execute(
        connection,
        "CREATE OR REPLACE TEMP TABLE full_var_test AS FROM initial_solution",
    )
end

@testitem "Saving rolling horizon results within the horizon" setup =
    [CommonSetup, RollingHorizonSaveSetup] tags = [:rolling_horizon, :unit, :fast] begin
    for (window_start, expected) in (
        (3, [-1, -2, 101, 102, 103, 104, -7, -8, -9, -10]),
        (7, [-1, -2, -3, -4, -5, -6, 101, 102, 103, 104]),
    )
        DuckDB.execute(connection, "UPDATE full_var_test SET solution = -time_block_start")

        TEM.save_solution_of_one_table_into_full_table!(
            connection,
            "var_test",
            "full_var_test.asset = var_test.asset",
            "solution",
            horizon_length,
            window_start,
            move_forward,
        )

        result = DataFrame(
            DuckDB.query(
                connection,
                "SELECT solution FROM full_var_test ORDER BY time_block_start",
            ),
        )
        @test result.solution == expected
    end
end

@testitem "Saving rolling horizon results beyond the horizon" setup =
    [CommonSetup, RollingHorizonSaveSetup] tags = [:rolling_horizon, :unit, :fast] begin
    TEM.save_solution_of_one_table_into_full_table!(
        connection,
        "var_test",
        "full_var_test.asset = var_test.asset",
        "solution",
        horizon_length,
        9,
        move_forward,
    )

    result = DataFrame(
        DuckDB.query(connection, "SELECT solution FROM full_var_test ORDER BY time_block_start"),
    )
    @test result.solution == [-1, -2, -3, -4, -5, -6, -7, -8, 101, 102]
end

@testitem "add_rolling_horizon_parameters created Parameters" setup = [CommonSetup] tags =
    [:rolling_horizon, :unit] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Rolling Horizon"))
    energy_problem = EnergyProblem(connection)

    # These Parameters are not there initially
    create_model!(energy_problem; rolling_horizon = false, rolling_horizon_window_length = 24)
    @test all(
        length(p.rolling_horizon_variables) == 0 for p in values(energy_problem.profiles.rep_period)
    )

    # With rolling horizon
    window_length = 24
    TEM.add_rolling_horizon_parameters!(
        energy_problem.db_connection,
        energy_problem.model,
        energy_problem.variables,
        energy_problem.profiles,
        window_length,
    )
    @test all(
        length(p.rolling_horizon_variables) == window_length for
        p in values(energy_problem.profiles.rep_period)
    )
end

@testitem "Verify tables created by rolling horizon" setup = [CommonSetup] tags =
    [:rolling_horizon, :unit] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Rolling Horizon"))

    # Not hardcoding these as they might change when the input changes
    move_forward = 24
    opt_window_length = move_forward * 2
    horizon_length = TEM.get_single_element_from_query_and_ensure_its_only_one(
        DuckDB.query(connection, "SELECT max(timestep) FROM profiles_rep_periods"),
    )
    energy_problem = run_rolling_horizon(connection, move_forward, opt_window_length)

    # Table rolling_horizon_window
    @test "rolling_horizon_window" in
          [row.table_name for row in DuckDB.query(connection, "FROM duckdb_tables()")]

    number_of_windows = ceil(Int, horizon_length / move_forward)
    df_rolling_horizon_window = DataFrame(DuckDB.query(connection, "FROM rolling_horizon_window"))
    @test maximum(df_rolling_horizon_window.id) == number_of_windows
    @test sum(df_rolling_horizon_window.move_forward) == horizon_length
end

@testitem "Rolling horizon requires an initial level for non-seasonal storage" setup = [CommonSetup] tags =
    [:rolling_horizon, :unit, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Rolling Horizon"))
    DuckDB.query(
        connection,
        "UPDATE asset_milestone SET initial_storage_level = NULL WHERE asset = 'battery'",
    )

    error = try
        TEM.run_rolling_horizon(connection, 24, 48; show_log = :none)
        nothing
    catch exception
        exception
    end
    @test error isa ArgumentError
    @test occursin("battery (2030)", sprint(showerror, error))
end

@testitem "Rolling horizon rejects demand response" setup = [CommonSetup] tags =
    [:rolling_horizon, :unit, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Rolling Horizon"))
    DuckDB.query(
        connection,
        "UPDATE asset
         SET demand_response_method = 'simple'
         WHERE asset = 'demand'",
    )

    error = try
        TEM.run_rolling_horizon(connection, 24, 48; show_log = :none)
        nothing
    catch exception
        exception
    end
    @test error isa ArgumentError
    @test occursin("does not currently support demand response", sprint(showerror, error))
    @test occursin("demand", sprint(showerror, error))
end

@testitem "If the optimisation window is very large, the first rolling solution is the same as no-horizon" setup =
    [CommonSetup] tags = [:rolling_horizon, :unit] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Rolling Horizon"))

    horizon_length = TEM.get_single_element_from_query_and_ensure_its_only_one(
        DuckDB.query(connection, "SELECT max(timestep) FROM profiles_rep_periods"),
    )
    opt_window_length = horizon_length
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    expected_objective = energy_problem.objective_value

    for move_forward in [div(horizon_length, k) for k in (2, 3, 4, 6, 12, 24)]
        energy_problem =
            run_rolling_horizon(connection, move_forward, opt_window_length; show_log = :none)
        df_rolling_horizon_window =
            DataFrame(DuckDB.query(connection, "FROM rolling_horizon_window"))
        @test df_rolling_horizon_window.objective_value[1] == expected_objective # The first solution should be the full problem
    end
end

@testitem "Correctness of rolling_solution_var_flow" setup = [CommonSetup] tags =
    [:rolling_horizon, :unit] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Rolling Horizon"))

    horizon_length = TEM.get_single_element_from_query_and_ensure_its_only_one(
        DuckDB.query(connection, "SELECT max(timestep) FROM profiles_rep_periods"),
    )
    move_forward = 24
    opt_window_length = horizon_length
    energy_problem = run_rolling_horizon(
        connection,
        move_forward,
        opt_window_length;
        save_rolling_solution = true,
    )
    number_of_windows = ceil(Int, horizon_length / move_forward)

    @test "rolling_solution_var_flow" in
          [row.table_name for row in DuckDB.query(connection, "FROM duckdb_tables()")]

    df_rolsol_var_flow = DataFrame(DuckDB.query(connection, "FROM rolling_solution_var_flow"))
    # All window_ids are there
    @test sort(unique(df_rolsol_var_flow.window_id)) == 1:number_of_windows
    # All variable ids are there
    number_of_flows = TEM.get_num_rows(connection, "flow")
    expected_number_of_var_flow = move_forward * number_of_flows * number_of_windows # 1 milestone_year, 1 rp
    @test sort(unique(df_rolsol_var_flow.var_id)) == 1:expected_number_of_var_flow
end

@testitem "Test infeasible rolling horizon nice end" setup = [CommonSetup] tags =
    [:rolling_horizon, :unit] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Rolling Horizon"))

    DuckDB.execute( # Make it infeasible
        connection,
        "UPDATE asset_milestone SET peak_demand = 1500",
    )
    @test_logs (:warn, "Model status different from optimal") match_mode = :any TEM.run_rolling_horizon(
        connection,
        24,
        48,
        show_log = :none,
    )
    energy_problem = TEM.run_rolling_horizon(connection, 24, 48; show_log = :none)
    @test energy_problem.termination_status == JuMP.INFEASIBLE
end

# Test validation of time resolution (uniform and resolutions are divisors of move_forward)
@testitem "Test that opt_window_length must be divisible by all time resolutions and that they are uniform" setup =
    [CommonSetup] tags = [:rolling_horizon, :unit] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Rolling Horizon"))

    # First, it should allow more complex resolutions
    DuckDB.query(
        connection,
        "CREATE OR REPLACE TABLE assets_rep_periods_partitions (
            asset TEXT,
            specification TEXT,
            partition TEXT,
            milestone_year INT,
            rep_period INT
        );
        INSERT INTO assets_rep_periods_partitions (asset, specification, partition, milestone_year, rep_period)
            VALUES
                ('solar',   'uniform', '2', 2030, 1),
                ('thermal', 'uniform', '3', 2030, 1),
                ('battery', 'uniform', '4', 2030, 1),
                ('demand',  'uniform', '6', 2030, 1),
        ",
    )
    energy_problem = TEM.run_rolling_horizon(connection, 24, 48; show_log = :none)

    # It should fail when opt_window_length is not a multiple of any of these
    DuckDB.query(
        connection,
        "UPDATE assets_rep_periods_partitions SET partition='5' WHERE asset='battery'
        ",
    )
    @test_throws AssertionError TEM.run_rolling_horizon(connection, 24, 48; show_log = :none)

    # Working again with different move_forward and opt_window_length that are divisible by 5
    TEM.run_rolling_horizon(connection, 12 * 5, 24 * 5; show_log = :none)

    # It should fail when partition is not uniform
    DuckDB.query(
        connection,
        "UPDATE assets_rep_periods_partitions SET partition='4', specification='math' WHERE asset='battery'
        ",
    )
    @test_throws AssertionError TEM.run_rolling_horizon(connection, 24, 48; show_log = :none)
end

# Test optionality of the full rolling_solution_var_* tables
@testitem "Test option save_rolling_solution" setup = [CommonSetup] tags = [:rolling_horizon, :unit] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Rolling Horizon"))

    TEM.run_rolling_horizon(connection, 24, 48; show_log = :none, save_rolling_solution = false)
    tables = [row.table_name for row in DuckDB.query(connection, "FROM duckdb_tables")]
    @test !("rolling_solution_var_flow" in tables)
    TEM.run_rolling_horizon(connection, 24, 48; show_log = :none, save_rolling_solution = true)
    tables = [row.table_name for row in DuckDB.query(connection, "FROM duckdb_tables")]
    @test "rolling_solution_var_flow" in tables
end

@testitem "Test internal rolling_horizon_energy_problem" setup = [CommonSetup] tags =
    [:rolling_horizon, :unit] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Rolling Horizon"))

    # There is no internal rolling_horizon_energy_problem when we're not running rolling_horizon
    energy_problem = TEM.run_scenario(connection; show_log = :none)
    @test isnothing(energy_problem.rolling_horizon_energy_problem)
    @test !isnan(energy_problem.objective_value)

    # Now there will be one
    energy_problem = TEM.run_rolling_horizon(connection, 24, 48; show_log = :none)
    @test energy_problem.rolling_horizon_energy_problem isa EnergyProblem
    @test isnan(energy_problem.objective_value)
    @test !isnan(energy_problem.rolling_horizon_energy_problem.objective_value)
end

@testitem "Test exporting output of rolling horizon to CSV works" setup = [CommonSetup] tags =
    [:integration, :io, :rolling_horizon] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Rolling Horizon"))
    output_folder = mktempdir()
    TulipaEnergyModel.run_rolling_horizon(connection, 24, 48; output_folder, show_log = :none)
    for filename in (
        "var_flow.csv",
        "cons_balance_consumer.csv",
        "cons_capacity_incoming_aggregated_vintage_method.csv",
    )
        @test isfile(joinpath(output_folder, filename))
    end
end

@testitem "Test duals of rolling horizon" setup = [CommonSetup] tags = [:fast, :rolling_horizon] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Rolling Horizon"))

    temp_ep = EnergyProblem(connection)
    expected_number_cons = TEM.get_single_element_from_query_and_ensure_its_only_one(
        DuckDB.query(connection, "SELECT COUNT(*) FROM cons_balance_consumer"),
    )

    move_forward = 24
    opt_window_length = 48

    # Without duals
    TulipaEnergyModel.run_rolling_horizon(
        connection,
        move_forward,
        opt_window_length;
        compute_duals = false,
        show_log = :none,
    )
    columns = [
        row.column_name for row in DuckDB.query(
            connection,
            "FROM duckdb_columns WHERE table_name = 'cons_balance_consumer'",
        )
    ]
    @test "solution_balance_consumer" in columns
    @test !("dual_balance_consumer" in columns)

    solution_balance_consumer = [
        row.solution_balance_consumer for row in DuckDB.query(
            connection,
            "SELECT solution_balance_consumer FROM cons_balance_consumer ORDER BY id",
        )
    ]
    @test length(solution_balance_consumer) == expected_number_cons
    @test !any(ismissing.(solution_balance_consumer))
    @test !any(isnan.(solution_balance_consumer))

    # With duals
    TulipaEnergyModel.run_rolling_horizon(
        connection,
        move_forward,
        opt_window_length;
        compute_duals = true,
        show_log = :none,
    )
    @test "dual_balance_consumer" in [
        row.column_name for row in DuckDB.query(
            connection,
            """
            FROM duckdb_columns WHERE table_name = 'cons_balance_consumer'
            """,
        )
    ]

    dual_balance_consumer = [
        row.dual_balance_consumer for row in DuckDB.query(
            connection,
            """
            SELECT id, dual_balance_consumer FROM cons_balance_consumer ORDER BY id
            """,
        )
    ]
    @test !any(isnan.(dual_balance_consumer)) # None of then are NaN
    @test !any(ismissing.(dual_balance_consumer)) # None of then are missing
    @test !any(isnothing.(dual_balance_consumer)) # None of then are nothing
    @test length(dual_balance_consumer) == expected_number_cons
end

@testsnippet RollingHorizonUnitCommitmentSetup begin
    # The thermal asset becomes a 3var unit commitment asset that is initially on.
    function _rolling_horizon_unit_commitment_connection(;
        initial_state = true,
        unit_commitment_integer = true,
    )
        connection = DBInterface.connect(DuckDB.DB)
        _read_csv_folder(connection, joinpath(INPUT_FOLDER, "Rolling Horizon"))
        DBInterface.execute(
            connection,
            """
            UPDATE asset
            SET unit_commitment = '3var',
                unit_commitment_integer = ?,
                min_operating_point = 0.2,
                minimum_up_time = 6,
                minimum_down_time = 6
            WHERE asset = 'thermal'
            """,
            [unit_commitment_integer],
        )
        if initial_state
            DuckDB.query(
                connection,
                """
                UPDATE asset_milestone
                SET initial_units_on = 1,
                    initial_units_on_duration = 2,
                    initial_units_off_duration = 0
                WHERE asset = 'thermal'
                """,
            )
        end
        return connection
    end

    function _solved_rolling_horizon_unit_commitment_problem(; unit_commitment_integer = true)
        connection = _rolling_horizon_unit_commitment_connection(; unit_commitment_integer)
        horizon_length = TEM.get_single_element_from_query_and_ensure_its_only_one(
            DuckDB.query(connection, "SELECT max(timestep) FROM profiles_rep_periods"),
        )
        energy_problem = TEM.EnergyProblem(connection)
        TEM.create_model!(
            energy_problem;
            rolling_horizon = true,
            rolling_horizon_window_length = horizon_length,
        )
        TEM.update_rolling_horizon_profiles!(energy_problem.profiles, 1, horizon_length)
        TEM.solve_model!(energy_problem)
        JuMP.assert_is_solved_and_feasible(energy_problem.model)
        TEM.save_solution!(energy_problem; compute_duals = false)
        return energy_problem
    end
end

@testitem "UC initial-state coverage: relaxed and integer units-on carry-over" setup =
    [CommonSetup, RollingHorizonUnitCommitmentSetup] tags = [:rolling_horizon, :unit] begin
    for (integer, cases) in
        ((false, ((0.375, 0.375), (-1e-8, 0.0))), (true, ((1.0 - 1e-8, 1.0), (1e-8, 0.0))))
        energy_problem =
            _solved_rolling_horizon_unit_commitment_problem(; unit_commitment_integer = integer)
        connection = energy_problem.db_connection
        @test length(energy_problem.variables[:param_initial_units_on].container) == 1
        # Controlled saved values isolate the carry-over transformation from solver tolerances.
        for (solution, expected) in cases
            DBInterface.execute(
                connection,
                """UPDATE var_units_on SET solution = ?
                   WHERE asset = 'thermal' AND milestone_year = 2030
                       AND rep_period = 1 AND time_block_end = 2""",
                [solution],
            )
            @test TEM._get_new_initial_units_on(connection, 2) == [expected]
        end
    end
end

@testitem "UC initial-state coverage: retaining history across a short advance" setup =
    [CommonSetup, RollingHorizonUnitCommitmentSetup] tags = [:rolling_horizon, :unit] begin
    energy_problem =
        _solved_rolling_horizon_unit_commitment_problem(; unit_commitment_integer = false)
    connection = energy_problem.db_connection
    new_histories = Dict{Symbol,Vector{Float64}}()
    for (param_name, var_name, old_history, solution, expected) in (
        (
            :param_start_up_history,
            "var_start_up",
            [0.1, 0.2, 0.3, 0.4, 0.5],
            [0.6, 0.7],
            [0.7, 0.6, 0.1, 0.2, 0.3],
        ),
        (
            :param_shut_down_history,
            "var_shut_down",
            [0.5, 0.4, 0.3, 0.2, 0.1],
            [0.8, 0.9],
            [0.9, 0.8, 0.5, 0.4, 0.3],
        ),
    )
        param = energy_problem.variables[param_name]
        rows = collect(DuckDB.query(connection, "SELECT id, lag FROM $param_name ORDER BY id"))
        @test [row.lag for row in rows] == collect(1:5)
        JuMP.set_parameter_value.(param.container, old_history)
        for timestep in 1:2
            DBInterface.execute(
                connection,
                """UPDATE $var_name SET solution = ?
                   WHERE asset = 'thermal' AND milestone_year = 2030
                       AND rep_period = 1 AND time_block_start = ?""",
                [solution[timestep], timestep],
            )
        end
        new_histories[param_name] =
            TEM._get_new_unit_commitment_history(param, string(param_name), var_name, connection, 2)
        @test new_histories[param_name] == expected
        @test JuMP.parameter_value.(param.container) == old_history
    end
    for (name, new_values) in new_histories
        param = energy_problem.variables[name]
        JuMP.set_parameter_value.(param.container, new_values)
        @test JuMP.parameter_value.(param.container) == new_values
    end
end

@testitem "Rolling horizon requires an initial state for unit commitment" setup =
    [CommonSetup, RollingHorizonUnitCommitmentSetup] tags = [:rolling_horizon, :unit, :fast] begin
    connection = _rolling_horizon_unit_commitment_connection(; initial_state = false)

    error = try
        TEM.run_rolling_horizon(connection, 24, 48; show_log = :none)
        nothing
    catch exception
        exception
    end
    @test error isa ArgumentError
    @test occursin("thermal (2030)", sprint(showerror, error))
end

@testitem "Rolling horizon carries the unit commitment state between windows" setup =
    [CommonSetup, RollingHorizonUnitCommitmentSetup] tags = [:rolling_horizon, :unit] begin
    connection = _rolling_horizon_unit_commitment_connection()
    horizon_length = TEM.get_single_element_from_query_and_ensure_its_only_one(
        DuckDB.query(connection, "SELECT max(timestep) FROM profiles_rep_periods"),
    )
    energy_problem = TEM.run_scenario(connection; show_log = :none)
    expected_objective = energy_problem.objective_value

    # A single window is the same problem as the one without rolling horizon
    TEM.run_rolling_horizon(connection, horizon_length, horizon_length; show_log = :none)
    df_rolling_horizon_window = DataFrame(DuckDB.query(connection, "FROM rolling_horizon_window"))
    @test df_rolling_horizon_window.objective_value[1] ≈ expected_objective

    # The discrete variables fixed to compute the duals of a window must be released in the next one
    move_forward = 24
    energy_problem =
        TEM.run_rolling_horizon(connection, move_forward, 2 * move_forward; show_log = :none)
    @test energy_problem.solved
    @test energy_problem.termination_status == JuMP.OPTIMAL

    get_solution(table_name) = [
        row.solution for row in DuckDB.query(
            connection,
            "SELECT solution FROM $table_name WHERE asset = 'thermal' ORDER BY time_block_start",
        )
    ]
    units_on = get_solution("var_units_on")
    start_up = get_solution("var_start_up")
    shut_down = get_solution("var_shut_down")
    @test length(units_on) == horizon_length

    # The units that are initially on for 2 hours must stay on until the minimum up time of 6 hours
    @test all(units_on[1:4] .≈ 1.0)

    # The stitched solution satisfies the unit commitment logic and the minimum up and down times
    previous_units_on = [1.0; units_on[1:(end-1)]]
    @test units_on .- previous_units_on ≈ start_up .- shut_down atol = 1e-6
    for t in 1:horizon_length
        window = max(1, t-5):t
        @test sum(start_up[window]) <= units_on[t] + 1e-6
        @test sum(shut_down[window]) <= 1.0 - units_on[t] + 1e-6
    end
end

@testsnippet RollingHorizonRampingSetup begin
    using TulipaClustering: TulipaClustering as TC

    function _rolling_horizon_ramping_problem(unit_commitment, with_availability)
        tulipa = TB.TulipaData()
        TB.add_asset!(tulipa, "demand", :consumer; peak_demand = 100.0)
        TB.add_asset!(
            tulipa,
            "plant",
            :producer;
            capacity = 200.0,
            initial_units = 1.0,
            unit_commitment,
            unit_commitment_integer = true,
            min_operating_point = 0.25,
            ramping = true,
            max_ramp_up = 0.5,
            max_ramp_down = 0.1,
        )
        TB.add_flow!(tulipa, "plant", "demand")
        TB.attach_profile!(
            tulipa,
            "demand",
            :demand,
            2030,
            [0.55, 0.55, 0.6, 0.6, 0.7, 0.7, 0.8, 0.8];
            scenario = 1,
        )
        if with_availability
            TB.attach_profile!(
                tulipa,
                "plant",
                :availability,
                2030,
                [0.4, 0.6, 0.7, 0.9, 1.0, 1.0, 0.6, 0.8];
                scenario = 1,
            )
        end
        connection = TB.create_connection(tulipa, TEM.schema)
        layout = TC.ProfilesTableLayout(; year = :milestone_year, cols_to_crossby = [:scenario])
        TC.cluster!(connection, 8, 1; layout)
        TEM.populate_with_defaults!(connection)
        DuckDB.query(
            connection,
            """
            UPDATE asset_milestone
            SET initial_units_on = 1,
                initial_output_flow = 55
            WHERE asset = 'plant';
            CREATE OR REPLACE TABLE assets_rep_periods_partitions AS
            SELECT * FROM (VALUES
                ('plant', 2030, 1, '2', 'uniform')
            ) AS partitions(asset, milestone_year, rep_period, partition, specification);
            CREATE OR REPLACE TABLE flows_rep_periods_partitions AS
            SELECT * FROM (VALUES
                ('plant', 'demand', 2030, 1, '2', 'uniform')
            ) AS partitions(from_asset, to_asset, milestone_year, rep_period, partition, specification);
            """,
        )
        if unit_commitment == "3var"
            DuckDB.query(
                connection,
                """UPDATE asset_milestone
                   SET initial_units_on_duration = 2, initial_units_off_duration = 0
                   WHERE asset = 'plant'""",
            )
        end
        energy_problem = TEM.EnergyProblem(connection)
        TEM.create_model!(energy_problem; rolling_horizon = true, rolling_horizon_window_length = 8)
        TEM.update_rolling_horizon_profiles!(energy_problem.profiles, 1, 8)
        return energy_problem
    end
end

@testitem "Rolling horizon carries available capacity into the shut-down limit" setup =
    [CommonSetup, RollingHorizonRampingSetup] tags = [:rolling_horizon, :constraint] begin
    function parameter_or_zero(variable)
        return JuMP.is_parameter(variable) ? JuMP.parameter_value(variable) : 0.0
    end

    for unit_commitment in ("basic", "3var"), with_availability in (true, false)
        energy_problem = _rolling_horizon_ramping_problem(unit_commitment, with_availability)
        model = energy_problem.model
        variables = energy_problem.variables
        shutdown = JuMP.constraint_object(model[:max_output_flow_during_shut_down][1])
        for (window_start, expected_capacity, expected_flow) in ((3, 100.0, 30.0), (5, 160.0, 20.0))
            TEM.solve_model!(energy_problem)
            JuMP.assert_is_solved_and_feasible(model)
            TEM.save_solution!(energy_problem; compute_duals = false)
            TEM.update_scalar_parameters!(
                variables,
                energy_problem.expressions,
                energy_problem.constraints,
                energy_problem.db_connection,
                2,
            )
            capacity = with_availability ? expected_capacity : 200.0
            flow = with_availability ? expected_flow : (window_start == 3 ? 5.0 : 10.0)
            initial_flow = only(variables[:param_initial_flow_above_min_operating_point].container)
            @test JuMP.parameter_value(initial_flow) ≈ flow
            # With all current units off, 30 MW must exceed the 20 MW shut-down limit.
            @test JuMP.value(parameter_or_zero, shutdown.func) - shutdown.set.upper ≈
                  flow - 0.2 * capacity
            TEM.update_rolling_horizon_profiles!(
                energy_problem.profiles,
                window_start,
                window_start + 7,
            )
            @test JuMP.parameter_value(initial_flow) ≈ flow
            @test JuMP.value(parameter_or_zero, shutdown.func) - shutdown.set.upper ≈
                  flow - 0.2 * capacity
        end
    end
end

@testitem "undo_fix_discrete_variables! releases the variables fixed to compute the duals" setup =
    [CommonSetup, RollingHorizonUnitCommitmentSetup] tags = [:rolling_horizon, :unit, :fast] begin
    connection = _rolling_horizon_unit_commitment_connection()
    energy_problem = TEM.EnergyProblem(connection)
    TEM.create_model!(energy_problem)
    TEM.solve_model!(energy_problem)
    model = energy_problem.model
    units_on = energy_problem.variables[:units_on].container

    TEM.compute_dual_variables!(model)
    @test all(JuMP.is_fixed.(units_on))
    @test !any(JuMP.is_integer.(units_on))
    @test JuMP.has_duals(model)

    TEM.undo_fix_discrete_variables!(model)
    @test !any(JuMP.is_fixed.(units_on))
    @test all(JuMP.is_integer.(units_on))
    @test !haskey(model.ext, :undo_fix_discrete_variables)

    # Calling it again without a fixing is a no-op
    @test isnothing(TEM.undo_fix_discrete_variables!(model))
end
