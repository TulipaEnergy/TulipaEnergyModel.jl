"""
    add_minimum_down_time_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints;
        rolling_horizon = false,
    )

Adds the minimum down time constraints to the model.

The shut-downs in the window before the first time block of the representative period are:

- the units that are off at the beginning of the horizon that shut down
  `initial_units_off_duration` hours before the first time block, if both `initial_units_on`
  and `initial_units_off_duration` are defined. In this case, the right-hand side of the
  constraint is `initial_units_on - units_on`;
- the shut-downs at the end of the representative period (cyclic condition), if
  `initial_units_on` is not defined;
- the shut-down history parameters, in the rolling horizon.
"""
function add_minimum_down_time_constraints!(
    connection,
    model,
    variables,
    expressions,
    constraints;
    rolling_horizon = false,
)
    param_shut_down_history =
        _rolling_horizon_param_container(variables, :param_shut_down_history, rolling_horizon)

    #Minimum down time with simple investment strategy
    let table_name = :minimum_down_time_aggregated_vintage_method,
        units_on = variables[:units_on].container,
        shut_down = variables[:shut_down].container,
        expr_avail_aggregated_vintage_method =
            expressions[:available_asset_units_aggregated_vintage_method].expressions[:assets],
        cons = constraints[table_name]

        indices = _get_indices_for_minimum_down_time_constraints_aggregated_vintage_method(
            connection,
            table_name,
            rolling_horizon,
        )

        attach_constraint!(
            model,
            cons,
            table_name,
            [
                if rolling_horizon
                    @constraint(
                        model,
                        sum(shut_down[i] for i in row.first_shut_down_id:row.last_shut_down_id) +
                        sum(param_shut_down_history[i] for i in row.history_ids) <=
                        expr_avail_aggregated_vintage_method[row.avail_id] -
                        units_on[row.units_on_id],
                        base_name = "$table_name[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                elseif row.use_initial_units_on
                    @constraint(
                        model,
                        sum(shut_down[i] for i in row.first_shut_down_id:row.last_shut_down_id) <=
                        row.initial_units_on - units_on[row.units_on_id],
                        base_name = "$table_name[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                else
                    @constraint(
                        model,
                        sum(shut_down[i] for i in row.first_shut_down_id:row.last_shut_down_id) +
                        sum(
                            shut_down[i] for
                            i in row.first_cyclic_shut_down_id:row.last_cyclic_shut_down_id
                        ) <=
                        expr_avail_aggregated_vintage_method[row.avail_id] -
                        units_on[row.units_on_id],
                        base_name = "$table_name[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                end for row in indices
            ],
        )
    end

    #Minimum down time with compact investment strategy
    let table_name = :minimum_down_time_compact_vintage_method,
        units_on = variables[:units_on].container,
        shut_down = variables[:shut_down].container,
        expr_avail_compact_method =
            expressions[:available_asset_units_compact_vintage_method].expressions[:assets],
        cons = constraints[table_name]

        indices = _get_indices_for_minimum_down_time_constraints_compact_vintage_method(
            connection,
            table_name,
            rolling_horizon,
        )

        attach_constraint!(
            model,
            cons,
            table_name,
            [
                if rolling_horizon
                    @constraint(
                        model,
                        sum(shut_down[i] for i in row.first_shut_down_id:row.last_shut_down_id) +
                        sum(param_shut_down_history[i] for i in row.history_ids) <=
                        sum(expr_avail_compact_method[avail_id] for avail_id in row.avail_indices) -
                        units_on[row.units_on_id],
                        base_name = "$table_name[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                elseif row.use_initial_units_on
                    @constraint(
                        model,
                        sum(shut_down[i] for i in row.first_shut_down_id:row.last_shut_down_id) <=
                        row.initial_units_on - units_on[row.units_on_id],
                        base_name = "$table_name[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                else
                    @constraint(
                        model,
                        sum(shut_down[i] for i in row.first_shut_down_id:row.last_shut_down_id) +
                        sum(
                            shut_down[i] for
                            i in row.first_cyclic_shut_down_id:row.last_cyclic_shut_down_id
                        ) <=
                        sum(expr_avail_compact_method[avail_id] for avail_id in row.avail_indices) -
                        units_on[row.units_on_id],
                        base_name = "$table_name[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                end for row in indices
            ],
        )
    end

    return nothing
end

"""
    _get_minimum_down_time_windows_sql(table_name, vintage_method, rolling_horizon)

Return the SQL of the CTEs `cons_with_lower_bound` and `windows` (and the rolling horizon `history`),
plus the `select` and `join` snippets of the history, for the minimum down time constraints in
`cons_\$table_name` of assets with the given `vintage_method`.

The column `use_initial_units_on` is true when the units that are off at the beginning of the horizon
shut down inside the window. In that case, the right-hand side uses `initial_units_on`.
"""
function _get_minimum_down_time_windows_sql(table_name, vintage_method, rolling_horizon)
    history = _uc_window_history_sql(rolling_horizon, "param_shut_down_history")
    cte = "WITH $(_uc_window_cte_sql(
        table_name,
        "minimum_down_time",
        "initial_units_off_duration";
        where_clause = "WHERE asset.vintage_method = '$vintage_method'",
    )),
    windows AS (
        SELECT
            clb.id,
            clb.asset,
            clb.milestone_year,
            clb.rep_period,
            clb.time_block_start,
            ANY_VALUE(clb.time_block_end) AS time_block_end,
            ANY_VALUE(var_units_on.id) AS units_on_id,
            $(_uc_window_ids_sql("var_shut_down", "shut_down")),
            ANY_VALUE(clb.initial_units_on) AS initial_units_on,
            COALESCE(
                ANY_VALUE(
                    clb.initial_units_on IS NOT NULL
                    AND clb.time_block_start <= clb.window_length - clb.initial_timesteps
                ),
                false
            ) AS use_initial_units_on
        FROM cons_with_lower_bound AS clb
        INNER JOIN var_shut_down ON
            var_shut_down.asset = clb.asset AND
            var_shut_down.milestone_year = clb.milestone_year AND
            var_shut_down.rep_period = clb.rep_period
        INNER JOIN var_units_on ON
            var_units_on.asset = clb.asset AND
            var_units_on.milestone_year = clb.milestone_year AND
            var_units_on.rep_period = clb.rep_period AND
            var_units_on.time_block_start = clb.time_block_start
        GROUP BY
            clb.id,
            clb.asset,
            clb.milestone_year,
            clb.rep_period,
            clb.time_block_start
    )
    $(history.cte)"
    return (cte = cte, select = history.select, join = history.join)
end

function _get_indices_for_minimum_down_time_constraints_aggregated_vintage_method(
    connection,
    table_name,
    rolling_horizon,
)
    windows = _get_minimum_down_time_windows_sql(table_name, "aggregated", rolling_horizon)
    return DuckDB.query(
        connection,
        "$(windows.cte)
        SELECT
            windows.*,
            expr_avail.id AS avail_id,
            $(windows.select),
        FROM windows
        LEFT JOIN expr_available_asset_units_aggregated_vintage_method AS expr_avail
            ON windows.asset = expr_avail.asset
            AND windows.milestone_year = expr_avail.milestone_year
        $(windows.join)
        ORDER BY windows.id",
    )
end

function _get_indices_for_minimum_down_time_constraints_compact_vintage_method(
    connection,
    table_name,
    rolling_horizon,
)
    windows = _get_minimum_down_time_windows_sql(table_name, "compact_profiles", rolling_horizon)
    return DuckDB.query(
        connection,
        "$(windows.cte),
        windows_with_avail AS (
            SELECT
                windows.id,
                ARRAY_AGG(expr_avail.id ORDER BY expr_avail.id) AS avail_indices
            FROM windows
            LEFT JOIN expr_available_asset_units_compact_vintage_method AS expr_avail
                ON windows.asset = expr_avail.asset
                AND windows.milestone_year = expr_avail.milestone_year
            GROUP BY windows.id
        )
        SELECT
            windows.*,
            windows_with_avail.avail_indices,
            $(windows.select),
        FROM windows
        LEFT JOIN windows_with_avail
            ON windows.id = windows_with_avail.id
        $(windows.join)
        ORDER BY windows.id",
    )
end
