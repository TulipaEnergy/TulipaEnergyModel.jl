
"""
    update_rolling_horizon_profiles!(profiles, window_start, window_end)

Update the profile parameters to use the window window_start:window_end.
"""
function update_rolling_horizon_profiles!(profiles, window_start, window_end)
    for (_, profile_object) in profiles.rep_period
        profile_length = length(profile_object.values)
        JuMP.set_parameter_value.(
            profile_object.rolling_horizon_variables,
            profile_object.values[mod1.(window_start:window_end, profile_length)],
        )
    end

    return
end

"""
    update_initial_storage_level!(
        param_initial_storage_level,
        available_energy_capacity,
        connection,
        move_forward,
    )

Update the initial_storage_level parameter in p.u. using the new storage level at
`time_block_end=move_forward` and the solved available energy capacity.
"""
function update_initial_storage_level!(
    param_initial_storage_level::TulipaVariable,
    available_energy_capacity,
    connection,
    move_forward,
)
    # Match the parameter with the variable
    # Select the variable solution
    # Filter by time_block_end = $move_forward
    # Order by parameter id
    # This should result in a new value for the initial value in the same order
    # as when it was created
    new_initial_storage_level = [
        begin
            energy_capacity =
                JuMP.value(available_energy_capacity[row.available_energy_capacity_id::Int])
            if iszero(energy_capacity)
                0.0
            else
                clamp(row.solution::Float64 / energy_capacity, 0.0, 1.0)
            end
        end for row in DuckDB.query(
            connection,
            """
            SELECT
                param.id,
                param.available_energy_capacity_id,
                var.solution
            FROM param_initial_storage_level AS param
            LEFT JOIN var_storage_level_intra_rep_period AS var
                ON param.asset = var.asset
                AND param.milestone_year = var.milestone_year
                AND param.rep_period = var.rep_period
            WHERE var.time_block_end = $move_forward
            ORDER BY param.id
            """,
        )
    ]
    return JuMP.set_parameter_value.(
        param_initial_storage_level.container,
        new_initial_storage_level,
    )
end

"""
    update_scalar_parameters!(variables, expressions, constraints, connection, move_forward)

Update scalar parameters, i.e., the ones that have an initial value that changes
between windows.

This must be called before any other parameter (e.g., the profiles) is updated, because the
solution of the previous window is no longer available after a parameter changes.
"""
function update_scalar_parameters!(variables, expressions, constraints, connection, move_forward)
    available_energy_capacity =
        expressions[:available_energy_capacity_aggregated_vintage_method].expressions[:energy_capacity]

    # The new values are computed before updating any parameter, see the docstring
    new_initial_units_on = _get_new_initial_units_on(connection, move_forward)
    new_start_up_history = _get_new_unit_commitment_history(
        variables[:param_start_up_history],
        "param_start_up_history",
        "var_start_up",
        connection,
        move_forward,
    )
    new_shut_down_history = _get_new_unit_commitment_history(
        variables[:param_shut_down_history],
        "param_shut_down_history",
        "var_shut_down",
        connection,
        move_forward,
    )
    new_initial_flow = _get_new_initial_flow_above_min_operating_point(
        constraints[:max_ramp_with_unit_commitment].expressions[:flow_above_min_operating_point],
        connection,
        move_forward,
    )
    new_initial_capacity = _get_new_initial_profile_times_capacity(
        constraints[:max_ramp_with_unit_commitment].expressions[:profile_times_capacity],
        connection,
        move_forward,
    )

    update_initial_storage_level!(
        variables[:param_initial_storage_level],
        available_energy_capacity,
        connection,
        move_forward,
    )
    for (param_name, new_values) in (
        (:param_initial_units_on, new_initial_units_on),
        (:param_start_up_history, new_start_up_history),
        (:param_shut_down_history, new_shut_down_history),
        (:param_initial_flow_above_min_operating_point, new_initial_flow),
        (:param_initial_profile_times_capacity, new_initial_capacity),
    )
        JuMP.set_parameter_value.(variables[param_name].container, new_values)
    end

    return
end

"""
    _get_new_initial_units_on(connection, move_forward)

Return the new values of the `param_initial_units_on` parameters (ordered by id), i.e., the solution of
the units on at `time_block_end = move_forward`. The solution is rounded for integer unit commitment.
"""
function _get_new_initial_units_on(connection, move_forward)
    return [
        begin
            solution = row.solution::Float64
            if row.unit_commitment_integer::Bool
                round(solution)
            else
                max(solution, 0.0)
            end
        end for row in DuckDB.query(
            connection,
            """
            SELECT
                param.id,
                var.solution,
                var.unit_commitment_integer
            FROM param_initial_units_on AS param
            LEFT JOIN var_units_on AS var
                ON param.asset = var.asset
                AND param.milestone_year = var.milestone_year
                AND param.rep_period = var.rep_period
                AND var.time_block_end = $move_forward
            ORDER BY param.id
            """,
        )
    ]
end

"""
    _get_new_unit_commitment_history(param, param_table_name, var_table_name, connection, move_forward)

Return the new values of the history parameters `param` in `param_table_name` (ordered by id).
The new history at lag `ℓ` is the solution of the variable in `var_table_name` at
`time_block_start = move_forward + 1 - ℓ` if `ℓ ≤ move_forward`, and the old history at lag `ℓ - move_forward`
otherwise. Lags that are not the start of a time block are 0.
"""
function _get_new_unit_commitment_history(
    param::TulipaVariable,
    param_table_name,
    var_table_name,
    connection,
    move_forward,
)
    return [
        if !ismissing(row.previous_param_id)
            JuMP.parameter_value(param.container[row.previous_param_id::Int])
        elseif !ismissing(row.solution)
            max(row.solution::Float64, 0.0)
        else
            0.0
        end for row in DuckDB.query(
            connection,
            """
            SELECT
                param.id,
                var.solution,
                previous_param.id AS previous_param_id
            FROM $param_table_name AS param
            LEFT JOIN $var_table_name AS var
                ON param.asset = var.asset
                AND param.milestone_year = var.milestone_year
                AND param.rep_period = var.rep_period
                AND var.time_block_start = $move_forward + 1 - param.lag
            LEFT JOIN $param_table_name AS previous_param
                ON param.asset = previous_param.asset
                AND param.milestone_year = previous_param.milestone_year
                AND param.rep_period = previous_param.rep_period
                AND previous_param.lag = param.lag - $move_forward
            ORDER BY param.id
            """,
        )
    ]
end

"""
    _get_new_initial_flow_above_min_operating_point(flow_above_min_operating_point, connection, move_forward)

Return the new values of the `param_initial_flow_above_min_operating_point` parameters (ordered by id), i.e.,
the value of the flow above the minimum operating point at `time_block_end = move_forward`.
"""
function _get_new_initial_flow_above_min_operating_point(
    flow_above_min_operating_point,
    connection,
    move_forward,
)
    return [
        JuMP.value(flow_above_min_operating_point[row.cons_id::Int]) for row in DuckDB.query(
            connection,
            """
            SELECT
                param.id,
                cons.id AS cons_id
            FROM param_initial_flow_above_min_operating_point AS param
            LEFT JOIN cons_max_ramp_with_unit_commitment AS cons
                ON param.asset = cons.asset
                AND param.milestone_year = cons.milestone_year
                AND param.rep_period = cons.rep_period
                AND cons.time_block_end = $move_forward
            ORDER BY param.id
            """,
        )
    ]
end

"""
    _get_new_initial_profile_times_capacity(profile_times_capacity, connection, move_forward)

Return the new values of `param_initial_profile_times_capacity` (ordered by id), i.e., the
mean availability times per-unit capacity in the block ending at `move_forward`.
Evaluate these expressions before updating any rolling horizon parameters.
"""
function _get_new_initial_profile_times_capacity(profile_times_capacity, connection, move_forward)
    return [
        JuMP.value(profile_times_capacity[row.cons_id::Int]) for row in DuckDB.query(
            connection,
            """
            SELECT
                param.id,
                cons.id AS cons_id
            FROM param_initial_profile_times_capacity AS param
            LEFT JOIN cons_max_ramp_with_unit_commitment AS cons
                ON param.asset = cons.asset
                AND param.milestone_year = cons.milestone_year
                AND param.rep_period = cons.rep_period
                AND cons.time_block_end = $move_forward
            ORDER BY param.id
            """,
        )
    ]
end
