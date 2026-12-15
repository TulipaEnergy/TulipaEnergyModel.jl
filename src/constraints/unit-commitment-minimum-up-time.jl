"""
    add_minimum_up_time_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints;
        rolling_horizon = false,
    )

Adds the minimum up time constraints to the model.

The start-ups in the window before the first time block of the representative period are:

- the units that are on at the beginning of the horizon (`initial_units_on`) that started up
  `initial_units_on_duration` hours before the first time block, if both are defined;
- the start-ups at the end of the representative period (cyclic condition), if
  `initial_units_on` is not defined;
- the start-up history parameters, in the rolling horizon.
"""
function add_minimum_up_time_constraints!(
    connection,
    model,
    variables,
    expressions,
    constraints;
    rolling_horizon = false,
)
    let table_name = :minimum_up_time,
        cons = constraints[:minimum_up_time],
        units_on = variables[:units_on].container,
        start_up = variables[:start_up].container,
        param_start_up_history =
            _rolling_horizon_param_container(variables, :param_start_up_history, rolling_horizon),
        indices = _get_indices_for_up_time_constraints(
            connection,
            table_name,
            "minimum_up_time",
            "NULL",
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
                        sum(start_up[i] for i in row.first_start_up_id:row.last_start_up_id) +
                        sum(param_start_up_history[i] for i in row.history_ids) <=
                        units_on[row.units_on_id],
                        base_name = "$table_name[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                else
                    @constraint(
                        model,
                        sum(start_up[i] for i in row.first_start_up_id:row.last_start_up_id) +
                        sum(
                            start_up[i] for
                            i in row.first_cyclic_start_up_id:row.last_cyclic_start_up_id
                        ) +
                        row.initial_start_up <= units_on[row.units_on_id],
                        base_name = "$table_name[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                end for row in indices
            ],
        )
    end

    return nothing
end

"""
    _get_indices_for_up_time_constraints(
        connection,
        table_name,
        up_time_column,
        missing_initial_timesteps,
        rolling_horizon,
    )

Return the indices of the minimum or maximum up time constraints in `cons_\$table_name`,
where the up time is given by `asset.\$up_time_column`.

The column `initial_start_up` has the `initial_units_on` if they started up inside the window,
and 0 otherwise. When `initial_units_on_duration` is not defined, it is replaced by
`missing_initial_timesteps` (an SQL expression). Use `"NULL"` to ignore the initial units on.
"""
function _get_indices_for_up_time_constraints(
    connection,
    table_name,
    up_time_column,
    missing_initial_timesteps,
    rolling_horizon,
)
    history = _uc_window_history_sql(rolling_horizon, "param_start_up_history")
    return DuckDB.query(
        connection,
        "WITH $(_uc_window_cte_sql(table_name, up_time_column, "initial_units_on_duration")),
        windows AS (
            SELECT
                clb.id,
                clb.asset,
                clb.milestone_year,
                clb.rep_period,
                clb.time_block_start,
                ANY_VALUE(clb.time_block_end) AS time_block_end,
                ANY_VALUE(var_units_on.id) AS units_on_id,
                $(_uc_window_ids_sql("var_start_up", "start_up")),
                COALESCE(
                    ANY_VALUE(
                        CASE
                            WHEN clb.time_block_start <= clb.window_length - COALESCE(clb.initial_timesteps, $missing_initial_timesteps)
                            THEN clb.initial_units_on
                        END
                    ),
                    0.0
                )::DOUBLE AS initial_start_up
            FROM cons_with_lower_bound AS clb
            INNER JOIN var_start_up ON
                var_start_up.asset = clb.asset AND
                var_start_up.milestone_year = clb.milestone_year AND
                var_start_up.rep_period = clb.rep_period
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
        $(history.cte)
        SELECT
            windows.*,
            $(history.select),
        FROM windows
        $(history.join)
        ORDER BY windows.id",
    )
end
