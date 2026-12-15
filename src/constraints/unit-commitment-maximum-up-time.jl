"""
    add_maximum_up_time_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints;
        rolling_horizon = false,
    )

Adds the maximum up time constraints to the model. Only assets with a non-null
`maximum_up_time` get these constraints.

The start-ups in the window before the first time block of the representative period are:

- the units that are on at the beginning of the horizon (`initial_units_on`) that started up
  `initial_units_on_duration` hours before the first time block. If `initial_units_on_duration`
  is not defined, the units are assumed to start up in the first time block;
- the start-ups at the end of the representative period (cyclic condition), if
  `initial_units_on` is not defined;
- the start-up history parameters, in the rolling horizon.
"""
function add_maximum_up_time_constraints!(
    connection,
    model,
    variables,
    expressions,
    constraints;
    rolling_horizon = false,
)
    let table_name = :maximum_up_time,
        cons = constraints[:maximum_up_time],
        units_on = variables[:units_on].container,
        start_up = variables[:start_up].container,
        param_start_up_history =
            _rolling_horizon_param_container(variables, :param_start_up_history, rolling_horizon),
        indices = _get_indices_for_up_time_constraints(
            connection,
            table_name,
            "maximum_up_time",
            "0",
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
                        units_on[row.units_on_id] <=
                        sum(start_up[i] for i in row.first_start_up_id:row.last_start_up_id) +
                        sum(param_start_up_history[i] for i in row.history_ids),
                        base_name = "$table_name[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                else
                    @constraint(
                        model,
                        units_on[row.units_on_id] <=
                        sum(start_up[i] for i in row.first_start_up_id:row.last_start_up_id) +
                        sum(
                            start_up[i] for
                            i in row.first_cyclic_start_up_id:row.last_cyclic_start_up_id
                        ) +
                        row.initial_start_up,
                        base_name = "$table_name[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                end for row in indices
            ],
        )
    end

    return nothing
end
