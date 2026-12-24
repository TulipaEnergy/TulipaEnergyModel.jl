@testsnippet ConsRampingSetup begin
    using TulipaBuilder: TulipaBuilder as TB
    using TulipaClustering: TulipaClustering as TC

    function create_ramping_problem(;
        unit_commitment = "none",
        initial_units = 10.0,
        capacity = 100.0,
        min_operating_point = 0.0,
        max_ramp_up = 0.5,
        max_ramp_down = 0.5,
        num_timesteps = 3,
        partition = 1,
        initial_state = (;),
        rolling_horizon = false,
        reverse_ramping_ids = false,
    )
        tulipa = TB.TulipaData()
        TB.add_asset!(tulipa, "demand", :consumer; peak_demand = 1000.0)
        TB.add_asset!(
            tulipa,
            "plant",
            :producer;
            capacity,
            initial_units,
            min_operating_point,
            ramping = true,
            max_ramp_up,
            max_ramp_down,
            unit_commitment,
            unit_commitment_integer = true,
        )
        TB.add_flow!(tulipa, "plant", "demand")
        TB.attach_profile!(tulipa, "plant", :availability, 2030, ones(num_timesteps); scenario = 1)

        connection = TB.create_connection(tulipa, TEM.schema)
        layout = TC.ProfilesTableLayout(; year = :milestone_year, cols_to_crossby = [:scenario])
        TC.cluster!(connection, num_timesteps, 1; layout)
        if partition > 1
            DuckDB.query(
                connection,
                """CREATE OR REPLACE TABLE assets_rep_periods_partitions AS
                   SELECT * FROM (VALUES
                       ('plant', 2030, 1, '$partition', 'uniform')
                   ) AS partitions(asset, milestone_year, rep_period, partition, specification)""",
            )
            DuckDB.query(
                connection,
                """CREATE OR REPLACE TABLE flows_rep_periods_partitions AS
                   SELECT * FROM (VALUES
                       ('plant', 'demand', 2030, 1, '$partition', 'uniform')
                   ) AS partitions(from_asset, to_asset, milestone_year, rep_period, partition, specification)""",
            )
        end
        TEM.populate_with_defaults!(connection)
        for (column, value) in pairs(initial_state)
            DBInterface.execute(
                connection,
                "UPDATE asset_milestone SET $column = ? WHERE asset = 'plant'",
                [value],
            )
        end
        energy_problem = TEM.EnergyProblem(connection)
        if reverse_ramping_ids
            _reverse_ramping_constraint_ids!(connection)
        end
        TEM.create_model!(
            energy_problem;
            rolling_horizon,
            rolling_horizon_window_length = num_timesteps,
        )
        return connection, energy_problem
    end
end

@testitem "Ramping profile coefficients retain concrete types" setup = [CommonSetup] tags =
    [:unit, :constraint, :fast] begin
    profile = TEM.ProfileWithRollingHorizon([0.2, 0.6])
    profiles = TEM.ProfileLookup(Dict(("availability", 2030, 1) => profile), Dict())
    row = (
        profile_name = "availability",
        milestone_year = 2030,
        rep_period = 1,
        time_block_start = 1,
        time_block_end = 2,
        capacity = 100.0,
    )
    rows = [row, merge(row, (profile_name = missing,))]
    coefficients = @inferred TEM._ramping_profile_times_capacity(rows, profiles, Float64)
    @test coefficients ≈ [40.0, 100.0]
    @test (@inferred TEM._ramping_profile_times_capacity(rows[1:0], profiles, Float64)) == Float64[]

    model = JuMP.Model()
    parameters = JuMP.@variable(model, [1:2] in JuMP.Parameter(1.0))
    profile.rolling_horizon_variables = parameters
    coefficients = @inferred TEM._ramping_profile_times_capacity(rows, profiles, JuMP.AffExpr)
    @test JuMP.isequal_canonical(coefficients[1], 50.0 * (parameters[1] + parameters[2]))
    @test JuMP.isequal_canonical(coefficients[2], JuMP.AffExpr(100.0))
    @test isempty(@inferred TEM._ramping_profile_times_capacity(rows[1:0], profiles, JuMP.AffExpr))
    coefficients =
        @inferred TEM._ramping_profile_times_capacity(rows, profiles, Union{Float64,JuMP.AffExpr})
    @test coefficients[1] isa JuMP.AffExpr
    @test coefficients[2] === 100.0

    @test (@inferred TEM._previous_ramping_id((
        time_block_start = 2,
        previous_id = 3,
        cycle_id = 1,
    ),)) == 3
    @test (@inferred TEM._previous_ramping_id((
        time_block_start = 1,
        previous_id = missing,
        cycle_id = 1,
    ),)) == 1
end

@testitem "Non-UC rolling ramping preserves parameter coefficients" setup =
    [CommonSetup, ConsRampingSetup] tags = [:unit, :constraint, :fast] begin
    connection, energy_problem = create_ramping_problem(; rolling_horizon = true)
    model = energy_problem.model
    table_name = :max_ramp_without_unit_commitment_aggregated_vintage_method
    outgoing = energy_problem.constraints[table_name].expressions[:outgoing]
    profile_name = only(
        DuckDB.query(
            connection,
            "SELECT profile_name FROM assets_profiles WHERE asset = 'plant' AND profile_type = 'availability'",
        ),
    ).profile_name
    availability =
        energy_problem.profiles.rep_period[(profile_name, 2030, 1)].rolling_horizon_variables[2]
    limit = JuMP.QuadExpr(500.0 * availability)
    @test _verify_constraint_using_id(
        model,
        :max_ramp_up_without_unit_commitment_aggregated_vintage_method,
        2,
        JuMP.@build_constraint(outgoing[2] - outgoing[1] <= limit),
    )
    @test _verify_constraint_using_id(
        model,
        :max_ramp_down_without_unit_commitment_aggregated_vintage_method,
        2,
        JuMP.@build_constraint(outgoing[2] - outgoing[1] >= -limit),
    )
end

@testitem "UC initial-state coverage: rolling first-block logic and ramping" setup =
    [CommonSetup, ConsRampingSetup] tags = [:unit, :constraint, :fast] begin
    _, energy_problem = create_ramping_problem(;
        unit_commitment = "3var",
        initial_units = 2.0,
        capacity = 200.0,
        min_operating_point = 0.25,
        max_ramp_up = 0.1,
        max_ramp_down = 0.2,
        initial_state = (
            initial_units_on = 1.0,
            initial_units_on_duration = 1.0,
            initial_units_off_duration = 1.0,
            initial_output_flow = 100.0,
        ),
        rolling_horizon = true,
    )
    model = energy_problem.model
    variables = energy_problem.variables
    cons = energy_problem.constraints[:max_ramp_with_unit_commitment]
    units_on = cons.expressions[:units_on]
    flow_above_min = cons.expressions[:flow_above_min_operating_point]
    initial_units_on = only(variables[:param_initial_units_on].container)
    initial_flow = only(variables[:param_initial_flow_above_min_operating_point].container)
    initial_capacity = only(variables[:param_initial_profile_times_capacity].container)
    profile_name = only(
        DuckDB.query(
            energy_problem.db_connection,
            "SELECT profile_name FROM assets_profiles WHERE asset = 'plant' AND profile_type = 'availability'",
        ),
    ).profile_name
    availability =
        energy_problem.profiles.rep_period[(profile_name, 2030, 1)].rolling_horizon_variables[1]

    @test JuMP.parameter_value(initial_units_on) == 1.0
    @test JuMP.parameter_value(initial_flow) == 50.0
    @test JuMP.parameter_value(initial_capacity) == 200.0
    @test isempty(model[:unit_commitment_terminal_condition])
    @test _verify_constraint_using_id(
        model,
        :unit_commitment_logic,
        1,
        JuMP.@build_constraint(
            variables[:units_on].container[1] - initial_units_on ==
            variables[:start_up].container[1] - variables[:shut_down].container[1]
        ),
    )

    for (name, expected) in (
        (
            :max_ramp_up_with_unit_commitment,
            JuMP.@build_constraint(
                flow_above_min[1] - initial_flow <= 20.0 * availability * units_on[1]
            ),
        ),
        (
            :max_ramp_down_with_unit_commitment,
            JuMP.@build_constraint(
                flow_above_min[1] - initial_flow >= -40.0 * availability * initial_units_on
            ),
        ),
        (
            :max_output_flow_during_start_up,
            JuMP.@build_constraint(
                flow_above_min[1] <= availability * (20.0 * units_on[1] + 130.0 * initial_units_on)
            ),
        ),
        (
            :max_output_flow_during_shut_down,
            JuMP.@build_constraint(
                initial_flow <= initial_capacity * (0.2 * initial_units_on + 0.55 * units_on[1])
            ),
        ),
    )
        observed = JuMP.constraint_object(model[name][1])
        @test JuMP.moi_function(observed.func) ≈ JuMP.moi_function(expected.func)
        @test _is_set_approx(observed.set, expected.set)
    end

    initial_value = TEM._unit_commitment_initial_value(
        1.0,
        variables[:param_initial_units_on].container,
        1,
        true,
    )
    @test JuMP.isequal_canonical(initial_value, JuMP.AffExpr(0.0, initial_units_on => 1.0))
    JuMP.set_parameter_value(initial_units_on, 0.5)
    @test JuMP.value(JuMP.parameter_value, initial_value) == 0.5
end

@testitem "Non-UC ramping scales with available units" setup = [CommonSetup, ConsRampingSetup] tags =
    [:unit, :constraint, :fast] begin
    connection, energy_problem = create_ramping_problem()
    model = energy_problem.model

    rows =
        energy_problem.constraints[:max_ramp_without_unit_commitment_aggregated_vintage_method].indices
    @test length(collect(rows)) == 3
    @test isempty(
        collect(
            DuckDB.query(
                connection,
                """SELECT id FROM cons_max_ramp_without_unit_commitment_compact_vintage_method""",
            ),
        ),
    )

    up_constraints = model[:max_ramp_up_without_unit_commitment_aggregated_vintage_method]
    down_constraints = model[:max_ramp_down_without_unit_commitment_aggregated_vintage_method]
    @test JuMP.constraint_object(up_constraints[2]).set.upper ≈ 500.0
    @test JuMP.constraint_object(down_constraints[2]).set.lower ≈ -500.0
end

@testitem "UC assets are excluded from non-UC ramping" setup = [CommonSetup, ConsRampingSetup] tags =
    [:unit, :constraint, :fast] begin
    connection, energy_problem =
        create_ramping_problem(; unit_commitment = "basic", initial_units = 1.0)
    @test isempty(
        collect(
            DuckDB.query(
                connection,
                """SELECT id FROM cons_max_ramp_without_unit_commitment_aggregated_vintage_method""",
            ),
        ),
    )
    @test length(collect(energy_problem.constraints[:max_ramp_with_unit_commitment].indices)) == 3
end

@testitem "Clustered UC ramping limits start-up and shut-down output" setup =
    [CommonSetup, ConsRampingSetup] tags = [:unit, :constraint, :fast] begin
    _, energy_problem = create_ramping_problem(;
        unit_commitment = "basic",
        initial_units = 2.0,
        capacity = 200.0,
        min_operating_point = 0.75,
        max_ramp_up = 0.1,
        max_ramp_down = 0.1,
    )
    model = energy_problem.model
    cons = energy_problem.constraints[:max_ramp_with_unit_commitment]
    units_on = cons.expressions[:units_on]
    flow_above_min = cons.expressions[:flow_above_min_operating_point]

    expected_start_up = JuMP.@build_constraint(
        flow_above_min[2] <= 200.0 * (0.1 * units_on[2] + 0.15 * units_on[1])
    )
    @test _verify_constraint_using_id(model, :max_output_flow_during_start_up, 2, expected_start_up)

    expected_shut_down = JuMP.@build_constraint(
        flow_above_min[1] <= 200.0 * (0.1 * units_on[1] + 0.15 * units_on[2])
    )
    @test _verify_constraint_using_id(
        model,
        :max_output_flow_during_shut_down,
        2,
        expected_shut_down,
    )
end

@testitem "Ramping constraints use the previous time block when ids are not in time order" setup =
    [CommonSetup, ConsRampingSetup] tags = [:unit, :constraint, :fast] begin
    # DuckDB may assign the constraint ids in any order, e.g., when it creates the tables in
    # parallel, so the previous time block must not be taken as `id - 1`.
    function ids_per_time_block(connection, table_name)
        return Dict(
            Int(row.time_block_start) => Int(row.id) for
            row in DuckDB.query(connection, "SELECT id, time_block_start FROM cons_$table_name")
        )
    end

    # - Without unit commitment
    connection, energy_problem = create_ramping_problem(; reverse_ramping_ids = true)
    model = energy_problem.model
    table_name = :max_ramp_without_unit_commitment_aggregated_vintage_method
    ids = ids_per_time_block(connection, table_name)
    @test ids[1] > ids[2] > ids[3]
    outgoing = energy_problem.constraints[table_name].expressions[:outgoing]

    @test _verify_constraint_using_id(
        model,
        :max_ramp_up_without_unit_commitment_aggregated_vintage_method,
        ids[2],
        JuMP.@build_constraint(outgoing[ids[2]] - outgoing[ids[1]] <= 500.0),
    )
    @test _verify_constraint_using_id(
        model,
        :max_ramp_down_without_unit_commitment_aggregated_vintage_method,
        ids[3],
        JuMP.@build_constraint(outgoing[ids[3]] - outgoing[ids[2]] >= -500.0),
    )
    # The first time block has no previous time block
    first_block_cons = JuMP.constraint_object(
        model[:max_ramp_up_without_unit_commitment_aggregated_vintage_method][ids[1]],
    )
    @test isempty(JuMP.linear_terms(first_block_cons.func))

    # - With unit commitment
    connection, energy_problem = create_ramping_problem(;
        unit_commitment = "basic",
        initial_units = 2.0,
        capacity = 200.0,
        min_operating_point = 0.75,
        max_ramp_up = 0.1,
        max_ramp_down = 0.1,
        reverse_ramping_ids = true,
    )
    model = energy_problem.model
    table_name = :max_ramp_with_unit_commitment
    ids = ids_per_time_block(connection, table_name)
    @test ids[1] > ids[2] > ids[3]
    cons = energy_problem.constraints[table_name]
    units_on = cons.expressions[:units_on]
    flow_above_min = cons.expressions[:flow_above_min_operating_point]

    @test _verify_constraint_using_id(
        model,
        :max_ramp_up_with_unit_commitment,
        ids[2],
        JuMP.@build_constraint(
            flow_above_min[ids[2]] - flow_above_min[ids[1]] <= 20.0 * units_on[ids[2]]
        ),
    )
    @test _verify_constraint_using_id(
        model,
        :max_ramp_down_with_unit_commitment,
        ids[2],
        JuMP.@build_constraint(
            flow_above_min[ids[2]] - flow_above_min[ids[1]] >= -20.0 * units_on[ids[1]]
        ),
    )
    @test _verify_constraint_using_id(
        model,
        :max_output_flow_during_shut_down,
        ids[2],
        JuMP.@build_constraint(
            flow_above_min[ids[1]] <= 200.0 * (0.1 * units_on[ids[1]] + 0.15 * units_on[ids[2]])
        ),
    )
    # The first time block is linked to the last one (cyclic condition)
    @test _verify_constraint_using_id(
        model,
        :max_output_flow_during_start_up,
        ids[1],
        JuMP.@build_constraint(
            flow_above_min[ids[1]] <= 200.0 * (0.1 * units_on[ids[1]] + 0.15 * units_on[ids[3]])
        ),
    )
end

@testitem "Clustered UC ramping scales and clamps flexible blocks" setup =
    [CommonSetup, ConsRampingSetup] tags = [:unit, :constraint, :fast] begin
    _, energy_problem = create_ramping_problem(;
        unit_commitment = "3var",
        initial_units = 2.0,
        capacity = 200.0,
        min_operating_point = 0.75,
        max_ramp_up = 0.1,
        max_ramp_down = 0.2,
        num_timesteps = 4,
        partition = 2,
    )
    model = energy_problem.model
    cons = energy_problem.constraints[:max_ramp_with_unit_commitment]
    units_on = cons.expressions[:units_on]
    flow_above_min = cons.expressions[:flow_above_min_operating_point]

    expected_start_up = JuMP.@build_constraint(
        flow_above_min[2] <= 200.0 * (0.2 * units_on[2] + 0.05 * units_on[1])
    )
    @test _verify_constraint_using_id(model, :max_output_flow_during_start_up, 2, expected_start_up)

    expected_shut_down = JuMP.@build_constraint(flow_above_min[1] <= 200.0 * 0.25 * units_on[1])
    @test _verify_constraint_using_id(
        model,
        :max_output_flow_during_shut_down,
        2,
        expected_shut_down,
    )
end

@testitem "UC ramping in the first time block uses the initial state" setup =
    [CommonSetup, ConsRampingSetup] tags = [:unit, :constraint, :fast] begin
    # The initial output flow above the minimum operating point is 170 - 0.75 * 200 * 1 = 20
    _, energy_problem = create_ramping_problem(;
        unit_commitment = "basic",
        initial_units = 2.0,
        capacity = 200.0,
        min_operating_point = 0.75,
        max_ramp_up = 0.1,
        max_ramp_down = 0.1,
        initial_state = (initial_units_on = 1.0, initial_output_flow = 170.0),
    )
    model = energy_problem.model
    cons = energy_problem.constraints[:max_ramp_with_unit_commitment]
    units_on = cons.expressions[:units_on]
    flow_above_min = cons.expressions[:flow_above_min_operating_point]

    expected_ramp_up = JuMP.@build_constraint(flow_above_min[1] - 20.0 <= 200.0 * 0.1 * units_on[1])
    @test _verify_constraint_using_id(model, :max_ramp_up_with_unit_commitment, 1, expected_ramp_up)

    expected_ramp_down = JuMP.@build_constraint(flow_above_min[1] - 20.0 >= -200.0 * 0.1 * 1.0)
    @test _verify_constraint_using_id(
        model,
        :max_ramp_down_with_unit_commitment,
        1,
        expected_ramp_down,
    )

    expected_start_up =
        JuMP.@build_constraint(flow_above_min[1] <= 200.0 * (0.1 * units_on[1] + 0.15 * 1.0))
    @test _verify_constraint_using_id(model, :max_output_flow_during_start_up, 1, expected_start_up)

    expected_shut_down = JuMP.@build_constraint(20.0 <= 200.0 * (0.1 * 1.0 + 0.15 * units_on[1]))
    @test _verify_constraint_using_id(
        model,
        :max_output_flow_during_shut_down,
        1,
        expected_shut_down,
    )

    # The other time blocks are not affected by the initial state
    expected_start_up = JuMP.@build_constraint(
        flow_above_min[2] <= 200.0 * (0.1 * units_on[2] + 0.15 * units_on[1])
    )
    @test _verify_constraint_using_id(model, :max_output_flow_during_start_up, 2, expected_start_up)
end

@testitem "UC ramping in the first time block without initial output flow" setup =
    [CommonSetup, ConsRampingSetup] tags = [:unit, :constraint, :fast] begin
    _, energy_problem = create_ramping_problem(;
        unit_commitment = "basic",
        initial_units = 2.0,
        capacity = 200.0,
        min_operating_point = 0.75,
        max_ramp_up = 0.1,
        max_ramp_down = 0.1,
        initial_state = (initial_units_on = 1.0,),
    )
    model = energy_problem.model
    cons = energy_problem.constraints[:max_ramp_with_unit_commitment]
    units_on = cons.expressions[:units_on]
    flow_above_min = cons.expressions[:flow_above_min_operating_point]

    # Only the start-up limit can be defined with the initial units on
    for cons_name in (
        :max_ramp_up_with_unit_commitment,
        :max_ramp_down_with_unit_commitment,
        :max_output_flow_during_shut_down,
    )
        observed_cons = JuMP.constraint_object(model[cons_name][1])
        @test isempty(JuMP.linear_terms(observed_cons.func))
    end
    expected_start_up =
        JuMP.@build_constraint(flow_above_min[1] <= 200.0 * (0.1 * units_on[1] + 0.15 * 1.0))
    @test _verify_constraint_using_id(model, :max_output_flow_during_start_up, 1, expected_start_up)
end

@testitem "Compact-vintage ramping uses available vintages" setup = [CommonSetup] tags =
    [:unit, :constraint, :fast] begin
    connection = _multi_year_fixture()
    DuckDB.query(
        connection,
        """UPDATE asset
           SET ramping = true, max_ramp_up = 0.5, max_ramp_down = 0.5
           WHERE asset IN ('wind', 'ccgt')""",
    )
    DuckDB.query(
        connection,
        """UPDATE profiles_rep_periods
           SET value = CASE profile_name
               WHEN 'availability-wind2020' THEN 0.2
               WHEN 'availability-wind2030' THEN 0.5
           END
           WHERE milestone_year = 2030
               AND profile_name IN ('availability-wind2020', 'availability-wind2030')""",
    )
    TEM.populate_with_defaults!(connection)
    energy_problem = TEM.EnergyProblem(connection)
    # Reversed ids check that the previous time block is not taken as `id - 1`; the ids below are
    # looked up by time block
    _reverse_ramping_constraint_ids!(connection)
    TEM.create_model!(energy_problem)

    model = energy_problem.model
    cons = energy_problem.constraints[:max_ramp_without_unit_commitment_compact_vintage_method]
    investment_id = only(DuckDB.query(
        connection,
        """SELECT id FROM var_assets_investment
           WHERE asset = 'wind' AND milestone_year = 2030""",
    )).id
    decommission_id = only(
        DuckDB.query(
            connection,
            """SELECT id FROM var_assets_decommission
               WHERE asset = 'wind' AND milestone_year = 2030 AND commission_year = 2020""",
        ),
    ).id
    investment = energy_problem.variables[:assets_investment].container[investment_id]
    decommission = energy_problem.variables[:assets_decommission].container[decommission_id]

    for (asset, ramp_limit) in (
        ("wind", JuMP.@expression(model, 0.0006 + 0.0125 * investment - 0.005 * decommission)),
        ("ccgt", 0.4),
    )
        rows = collect(
            DuckDB.query(
                connection,
                """SELECT id, time_block_start, time_block_end
                   FROM cons_max_ramp_without_unit_commitment_compact_vintage_method
                   WHERE asset = '$asset' AND milestone_year = 2030 AND rep_period = 1
                       AND time_block_start IN (1, 2)
                   ORDER BY time_block_start""",
            ),
        )
        previous, current = rows
        @test (previous.time_block_start, previous.time_block_end) == (1, 1)
        @test (current.time_block_start, current.time_block_end) == (2, 2)
        @test cons.coefficients[:min_outgoing_flow_duration][current.id] == 1.0
        outgoing = cons.expressions[:outgoing]
        expected_up =
            JuMP.@build_constraint(outgoing[current.id] - outgoing[previous.id] <= ramp_limit)
        expected_down =
            JuMP.@build_constraint(outgoing[current.id] - outgoing[previous.id] >= -ramp_limit)
        @test _verify_constraint_using_id(
            model,
            :max_ramp_up_without_unit_commitment_compact_vintage_method,
            current.id,
            expected_up,
        )
        @test _verify_constraint_using_id(
            model,
            :max_ramp_down_without_unit_commitment_compact_vintage_method,
            current.id,
            expected_down,
        )
    end
end

@testitem "Compact-vintage rolling ramping retains quadratic investment terms" setup = [CommonSetup] tags =
    [:unit, :constraint, :fast] begin
    connection = _multi_year_fixture()
    DuckDB.query(
        connection,
        """UPDATE asset
           SET ramping = true, max_ramp_up = 0.5, max_ramp_down = 0.5
           WHERE asset = 'wind'""",
    )
    TEM.populate_with_defaults!(connection)
    energy_problem = TEM.EnergyProblem(connection)
    window_length = only(
        DuckDB.query(
            connection,
            "SELECT MAX(num_timesteps) AS num_timesteps FROM rep_periods_data",
        ),
    ).num_timesteps
    TEM.create_model!(
        energy_problem;
        rolling_horizon = true,
        rolling_horizon_window_length = window_length,
    )
    investment_id = only(DuckDB.query(
        connection,
        """SELECT id FROM var_assets_investment
           WHERE asset = 'wind' AND milestone_year = 2030""",
    )).id
    constraint_id = only(
        DuckDB.query(
            connection,
            """SELECT id FROM cons_max_ramp_without_unit_commitment_compact_vintage_method
               WHERE asset = 'wind' AND milestone_year = 2030 AND rep_period = 1
                   AND time_block_start = 2""",
        ),
    ).id
    investment = energy_problem.variables[:assets_investment].container[investment_id]
    availability =
        energy_problem.profiles.rep_period[("availability-wind2030", 2030, 1)].rolling_horizon_variables[2]
    for (name, coefficient) in (
        (:max_ramp_up_without_unit_commitment_compact_vintage_method, -0.025),
        (:max_ramp_down_without_unit_commitment_compact_vintage_method, 0.025),
    )
        constraint = JuMP.constraint_object(energy_problem.model[name][constraint_id])
        @test constraint.func isa JuMP.QuadExpr
        @test JuMP.coefficient(constraint.func, availability, investment) ≈ coefficient
    end
end
