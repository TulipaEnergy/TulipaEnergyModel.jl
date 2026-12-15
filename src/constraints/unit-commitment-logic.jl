"""
    add_uc_logic_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints;
        rolling_horizon = false,
    )

Adds the unit commitment logic constraint (i.e., start up - shut down = units_on difference) to the model.

In the first time block, the previous units on are the `initial_units_on` of the asset, if it is defined.
Otherwise, the units on of the last time block of the representative period are used (cyclic condition).
In the rolling horizon, the initial units on are a parameter that is updated between windows.

When `initial_units_on > 0` and `rolling_horizon = false`, the terminal condition `units_on[last] ≥ initial_units_on`
is also added to the model and stored in `model[:unit_commitment_terminal_condition]`.
"""
function add_uc_logic_constraints!(
    connection,
    model,
    variables,
    expressions,
    constraints;
    rolling_horizon = false,
)
    param_initial_units_on =
        _rolling_horizon_param_container(variables, :param_initial_units_on, rolling_horizon)

    let table_name = :unit_commitment_logic, cons = constraints[:unit_commitment_logic]
        units_on = variables[:units_on].container
        start_up = variables[:start_up].container
        shut_down = variables[:shut_down].container

        indices = _get_indices_for_uc_logic_constraints(connection, table_name, rolling_horizon)

        attach_constraint!(
            model,
            cons,
            table_name,
            [
                begin
                    initial_units_on = row.initial_units_on::Union{Missing,Float64}
                    if row.time_block_start > 1 || ismissing(initial_units_on)
                        # The previous units on are a variable: the previous time block or,
                        # in the first time block, the last one (cyclic condition)
                        previous_units_on_id = if row.time_block_start > 1
                            row.units_on_id::Int - 1
                        else
                            row.last_units_on_id::Int
                        end
                        @constraint(
                            model,
                            units_on[row.units_on_id] - units_on[previous_units_on_id] ==
                            start_up[row.start_up_id] - shut_down[row.shut_down_id],
                            base_name = "$table_name[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                        )
                    else
                        previous_units_on = _unit_commitment_initial_value(
                            initial_units_on,
                            param_initial_units_on,
                            row.param_initial_units_on_id,
                            rolling_horizon,
                        )
                        @constraint(
                            model,
                            units_on[row.units_on_id] - previous_units_on ==
                            start_up[row.start_up_id] - shut_down[row.shut_down_id],
                            base_name = "$table_name[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                        )
                    end
                end for row in indices
            ],
        )
    end

    # Terminal condition:
    ## The units on at the end of the representative period should be at least the initial units on.
    ## In the rolling horizon, the next window continues from the end of the current one, so
    ## the terminal condition is not needed.
    model[:unit_commitment_terminal_condition] = if rolling_horizon
        JuMP.ConstraintRef[]
    else
        [
            @constraint(
                model,
                variables[:units_on].container[row.last_id] ≥ row.initial_units_on,
                base_name = "unit_commitment_terminal_condition[$(row.asset),$(row.milestone_year),$(row.rep_period)]"
            ) for row in DuckDB.query(
                connection,
                "SELECT
                    ARG_MAX(var.id, var.time_block_start) AS last_id,
                    var.asset,
                    var.milestone_year,
                    var.rep_period,
                    ANY_VALUE(asset_milestone.initial_units_on) AS initial_units_on
                FROM var_units_on AS var
                LEFT JOIN asset_milestone
                    ON var.asset = asset_milestone.asset
                    AND var.milestone_year = asset_milestone.milestone_year
                WHERE asset_milestone.initial_units_on > 0
                GROUP BY var.asset, var.milestone_year, var.rep_period
                ORDER BY var.asset, var.milestone_year, var.rep_period",
            )
        ]
    end

    return nothing
end

function _get_indices_for_uc_logic_constraints(connection, table_name, rolling_horizon)
    param = _rolling_horizon_param_id_sql(rolling_horizon, "param_initial_units_on", "cons")
    return DuckDB.query(
        connection,
        "SELECT
            cons.id,
            cons.asset,
            cons.milestone_year,
            cons.rep_period,
            cons.time_block_start,
            cons.time_block_end,
            var_units_on.id AS units_on_id,
            var_start_up.id AS start_up_id,
            var_shut_down.id AS shut_down_id,
            LAST_VALUE(var_units_on.id) OVER (
                PARTITION BY cons.asset, cons.milestone_year, cons.rep_period
                ORDER BY cons.time_block_start
                ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING -- frame expanding window to all rows, to avoid assuming ordering of ids
            ) AS last_units_on_id,
            asset_milestone.initial_units_on,
            $(param.select),
        FROM cons_$table_name AS cons
        LEFT JOIN var_units_on
            ON var_units_on.asset = cons.asset
            AND var_units_on.milestone_year = cons.milestone_year
            AND var_units_on.rep_period = cons.rep_period
            AND var_units_on.time_block_start = cons.time_block_start
        LEFT JOIN var_start_up
            ON var_start_up.asset = cons.asset
            AND var_start_up.milestone_year = cons.milestone_year
            AND var_start_up.rep_period = cons.rep_period
            AND var_start_up.time_block_start = cons.time_block_start
        LEFT JOIN var_shut_down
            ON var_shut_down.asset = cons.asset
            AND var_shut_down.milestone_year = cons.milestone_year
            AND var_shut_down.rep_period = cons.rep_period
            AND var_shut_down.time_block_start = cons.time_block_start
        LEFT JOIN asset_milestone
            ON cons.asset = asset_milestone.asset
            AND cons.milestone_year = asset_milestone.milestone_year
        $(param.join)
        ORDER BY cons.id",
    )
end

"""
    _rolling_horizon_param_container(variables, key, rolling_horizon)

Return the container of the rolling horizon parameter `variables[key]` if
`rolling_horizon` is true, and an empty vector otherwise.
"""
function _rolling_horizon_param_container(variables, key, rolling_horizon)
    return rolling_horizon ? variables[key].container : JuMP.VariableRef[]
end

"""
    _rolling_horizon_param_id_sql(rolling_horizon, param_table_name, cons_alias)

Return a named tuple with the `select` and `join` SQL snippets to get the id of the
rolling horizon parameter in `param_table_name` (as column `\$(param_table_name)_id`) that
matches the asset, milestone year, and representative period of the table aliased as `cons_alias`.
If `rolling_horizon` is false, the parameter table doesn't exist and the column is NULL.
"""
function _rolling_horizon_param_id_sql(rolling_horizon, param_table_name, cons_alias)
    if !rolling_horizon
        return (select = "NULL::INTEGER AS $(param_table_name)_id", join = "")
    end
    return (
        select = "$param_table_name.id AS $(param_table_name)_id",
        join = "LEFT JOIN $param_table_name
            ON $param_table_name.asset = $cons_alias.asset
            AND $param_table_name.milestone_year = $cons_alias.milestone_year
            AND $param_table_name.rep_period = $cons_alias.rep_period",
    )
end

"""
    _unit_commitment_initial_value(value, param_container, param_id, rolling_horizon)

Return the initial value of a unit commitment state as an `AffExpr`. In the rolling
horizon, this is the parameter `param_container[param_id]`; otherwise it is the constant `value`.
"""
function _unit_commitment_initial_value(value, param_container, param_id, rolling_horizon)
    if rolling_horizon
        return JuMP.AffExpr(0.0, param_container[param_id::Int] => 1.0)
    end
    return JuMP.AffExpr(value::Float64)
end

"""
    _uc_window_cte_sql(table_name, duration_column, initial_duration_column; where_clause = "")

Return the SQL of the CTE `cons_with_lower_bound` used by the minimum/maximum up/down time constraints.
For each constraint row, it computes:

- `window_length`: the duration in `asset.\$duration_column` in number of timesteps.
- `lower_bound`: the first timestep of the window ending at `time_block_start`.
- `num_timesteps`: the number of timesteps in the representative period.
- `initial_units_on`: the initial units on of the asset.
- `initial_timesteps`: the initial duration in `asset_milestone.\$initial_duration_column`
  in number of timesteps (at least 1), or NULL if the initial duration is not defined.
"""
function _uc_window_cte_sql(table_name, duration_column, initial_duration_column; where_clause = "")
    return "cons_with_lower_bound AS (
        SELECT
            cons.*,
            CAST(CEIL(asset.$duration_column::DOUBLE / rep_periods_data.resolution::DOUBLE) AS INTEGER) AS window_length,
            cons.time_block_start - window_length + 1 AS lower_bound,
            rep_periods_data.num_timesteps,
            asset_milestone.initial_units_on,
            CASE
                WHEN asset_milestone.$initial_duration_column IS NULL THEN NULL
                ELSE GREATEST(
                    CAST(CEIL(asset_milestone.$initial_duration_column / rep_periods_data.resolution::DOUBLE) AS INTEGER),
                    1
                )
            END AS initial_timesteps
        FROM cons_$table_name AS cons
        LEFT JOIN asset
            ON asset.asset = cons.asset
        LEFT JOIN rep_periods_data
            ON rep_periods_data.milestone_year = cons.milestone_year
            AND rep_periods_data.rep_period = cons.rep_period
        LEFT JOIN asset_milestone
            ON asset_milestone.asset = cons.asset
            AND asset_milestone.milestone_year = cons.milestone_year
        $where_clause
    )"
end

"""
    _uc_window_ids_sql(var_table_name, prefix)

Return the SQL aggregations to get the variable ids in `var_table_name` (joined with
`cons_with_lower_bound AS clb`) that are inside the window of each constraint row:

- `first_\$(prefix)_id:last_\$(prefix)_id`: the variables in the window within the
  representative period.
- `first_cyclic_\$(prefix)_id:last_cyclic_\$(prefix)_id`: the variables at the end of the
  representative period that are inside the window when it wraps around the representative period
  (cyclic condition). This is only used when the asset has no `initial_units_on`, and it is
  an empty range (`1:0`) otherwise.
"""
function _uc_window_ids_sql(var_table_name, prefix)
    cyclic_condition = "clb.initial_units_on IS NULL
        AND $var_table_name.time_block_start >= clb.lower_bound + clb.num_timesteps
        AND $var_table_name.time_block_start > clb.time_block_start"
    return "ARG_MIN($var_table_name.id, $var_table_name.time_block_start) FILTER (WHERE $var_table_name.time_block_start >= clb.lower_bound) AS first_$(prefix)_id,
        ANY_VALUE($var_table_name.id) FILTER (WHERE $var_table_name.time_block_start = clb.time_block_start) AS last_$(prefix)_id,
        COALESCE(ARG_MIN($var_table_name.id, $var_table_name.time_block_start) FILTER (WHERE $cyclic_condition), 1) AS first_cyclic_$(prefix)_id,
        COALESCE(ARG_MAX($var_table_name.id, $var_table_name.time_block_start) FILTER (WHERE $cyclic_condition), 0) AS last_cyclic_$(prefix)_id"
end

"""
    _uc_window_history_sql(rolling_horizon, param_table_name)

Return a named tuple with the SQL snippets (`cte`, `select`, `join`) to get the ids of the
rolling horizon history parameters in `param_table_name` that are inside the window of each
constraint row in `cons_with_lower_bound`, i.e., the lags `ℓ ≤ window_length - time_block_start`.
The ids are returned in column `history_ids`, which is an empty list if `rolling_horizon` is false.
The final query is expected to have the constraint rows aliased as `windows`.
"""
function _uc_window_history_sql(rolling_horizon, param_table_name)
    if !rolling_horizon
        return (cte = "", select = "CAST([] AS BIGINT[]) AS history_ids", join = "")
    end
    return (
        cte = ", history AS (
            SELECT
                clb.id,
                ARRAY_AGG(param.id ORDER BY param.lag) AS history_ids
            FROM cons_with_lower_bound AS clb
            INNER JOIN $param_table_name AS param
                ON param.asset = clb.asset
                AND param.milestone_year = clb.milestone_year
                AND param.rep_period = clb.rep_period
                AND param.lag <= clb.window_length - clb.time_block_start
            GROUP BY clb.id
        )",
        select = "COALESCE(history.history_ids, CAST([] AS BIGINT[])) AS history_ids",
        join = "LEFT JOIN history ON history.id = windows.id",
    )
end
