"""
    add_ramping_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints,
        profiles;
        rolling_horizon = false,
    )

Adds the ramping constraints for producer and conversion assets where ramping = true in assets_data

For the ramping constraints with unit commitment, the first time block is linked to:

- the initial state given by `initial_units_on` and `initial_output_flow`, if defined. When only
  `initial_units_on` is defined, only the start-up limit is added in the first time block;
- the last time block of the representative period (cyclic condition), if `initial_units_on`
  is not defined;
- the initial state parameters, in the rolling horizon.
"""
function add_ramping_constraints!(
    connection,
    model,
    variables,
    expressions,
    constraints,
    profiles;
    rolling_horizon = false,
)
    indices_dict = Dict(
        table_name => _append_ramping_data_to_indices(connection, table_name, allow_consumers)
        for (table_name, allow_consumers) in (
            (:min_output_flow_with_unit_commitment, true),
            (:max_ramp_without_unit_commitment_aggregated_vintage_method, false),
            (:max_ramp_without_unit_commitment_compact_vintage_method, false),
            (:max_output_flow_with_unit_commitment, true),
        )
    )
    indices_dict[:max_ramp_with_unit_commitment] =
        _append_ramping_with_unit_commitment_data_to_indices(
            connection,
            :max_ramp_with_unit_commitment,
            rolling_horizon,
        )

    expr_avail_aggregated_vintage_method =
        expressions[:available_asset_units_aggregated_vintage_method].expressions[:assets]
    expr_avail_compact_method =
        expressions[:available_asset_units_compact_vintage_method].expressions[:assets]
    indices_dict[:max_ramp_without_unit_commitment_aggregated_vintage_method] =
        _append_ramping_data_to_indices_aggregated_vintage_method(
            connection,
            :max_ramp_without_unit_commitment_aggregated_vintage_method,
        )
    indices_dict[:max_ramp_without_unit_commitment_compact_vintage_method] =
        _append_ramping_data_to_indices_compact_vintage_method(
            connection,
            :max_ramp_without_unit_commitment_compact_vintage_method,
        )

    ## Expressions used by the ramping and unit commitment constraints
    # - Expression to have the product of the profile and the capacity paramters
    # Missing rolling profiles remain numeric, avoiding unnecessary quadratic expressions.
    coefficient_type = rolling_horizon ? Union{Float64,JuMP.AffExpr} : Float64
    profile_times_capacity = Dict{Symbol,Vector{coefficient_type}}(
        table_name => _ramping_profile_times_capacity(
            indices_dict[table_name],
            profiles,
            coefficient_type,
        ) for table_name in (
            :min_output_flow_with_unit_commitment,
            :max_ramp_with_unit_commitment,
            :max_output_flow_with_unit_commitment,
        )
    )

    capacity_expression_type = rolling_horizon ? Union{JuMP.AffExpr,JuMP.QuadExpr} : JuMP.AffExpr
    available_profile_times_capacity = Dict{Symbol,Vector{capacity_expression_type}}()
    available_profile_times_capacity[:max_ramp_without_unit_commitment_aggregated_vintage_method] =
        [
            _profile_aggregate(
                profiles.rep_period,
                (
                    row.profile_name::Union{Missing,String},
                    Int32(row.milestone_year),
                    Int32(row.rep_period),
                ),
                Int(row.time_block_start):Int(row.time_block_end),
                Statistics.mean,
                1.0,
            ) *
            row.capacity::Float64 *
            expr_avail_aggregated_vintage_method[row.avail_id] for
            row in indices_dict[:max_ramp_without_unit_commitment_aggregated_vintage_method]
        ]
    available_profile_times_capacity[:max_ramp_without_unit_commitment_compact_vintage_method] = [
        row.capacity::Float64 * sum(
            _profile_aggregate(
                profiles.rep_period,
                (
                    profile_name::Union{Missing,String},
                    Int32(row.milestone_year),
                    Int32(row.rep_period),
                ),
                Int(row.time_block_start):Int(row.time_block_end),
                Statistics.mean,
                1.0,
            ) * expr_avail_compact_method[avail_id] for
            (profile_name, avail_id) in zip(row.avail_profile_name, row.avail_indices)
        ) for row in indices_dict[:max_ramp_without_unit_commitment_compact_vintage_method]
    ]

    _add_ramping_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints,
        indices_dict,
        profile_times_capacity,
        available_profile_times_capacity;
        rolling_horizon,
    )
    return nothing
end

function _add_ramping_constraints!(
    connection,
    model,
    variables,
    expressions,
    constraints,
    indices_dict,
    profile_times_capacity::Dict{Symbol,Vector{T}},
    available_profile_times_capacity;
    rolling_horizon,
) where {T}
    expr_avail_aggregated_vintage_method =
        expressions[:available_asset_units_aggregated_vintage_method].expressions[:assets]
    expr_avail_compact_method =
        expressions[:available_asset_units_compact_vintage_method].expressions[:assets]
    flow_expression_type = T == Float64 ? JuMP.AffExpr : Union{JuMP.AffExpr,JuMP.QuadExpr}
    flow_above_min_operating_point_dict = Dict{Symbol,Vector{flow_expression_type}}()

    # - Flow that is above the minimum operating point of the asset
    for table_name in (
        :min_output_flow_with_unit_commitment,
        :max_output_flow_with_unit_commitment,
        :max_ramp_with_unit_commitment,
    )
        cons = constraints[table_name]
        indices = indices_dict[table_name]
        capacity = profile_times_capacity[table_name]
        outgoing = JuMP.AffExpr[expr for expr in cons.expressions[:outgoing]]
        units_on = JuMP.AffExpr[expr for expr in cons.expressions[:units_on]]
        flow_above_min_operating_point_dict[table_name] = [
            @expression(
                model,
                outgoing_flow - capacity[row.id::Int] * row.min_operating_point::Float64 * units_on
            ) for (row, outgoing_flow, units_on) in zip(indices, outgoing, units_on)
        ]
        attach_expression!(
            cons,
            :flow_above_min_operating_point,
            flow_above_min_operating_point_dict[table_name],
        )
    end

    ## Unit commitment constraints
    # - Limit to the units on (i.e. commitment)
    # - For compact investment method
    let table_name = :limit_units_on_compact_vintage_method,
        cons = constraints[table_name],

        indices = _append_available_units_data_compact_method(connection, table_name)

        attach_constraint!(
            model,
            cons,
            :limit_units_on_compact_vintage_method,
            [
                @constraint(
                    model,
                    variables[:units_on].container[row.units_on_id] ≤
                    sum(expr_avail_compact_method[avail_id] for avail_id in row.avail_indices),
                    base_name = "limit_units_on_compact_vintage_method[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                ) for row in indices
            ],
        )
    end

    # - For simple and none investment method
    let table_name = :limit_units_on_aggregated_vintage_method,
        cons = constraints[table_name],

        indices = _append_available_units_data_aggregated_vintage_method(connection, table_name)

        attach_constraint!(
            model,
            cons,
            :limit_units_on_aggregated_vintage_method,
            [
                @constraint(
                    model,
                    variables[:units_on].container[row.units_on_id] ≤
                    expr_avail_aggregated_vintage_method[row.avail_id],
                    base_name = "limit_units_on_aggregated_vintage_method[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                ) for row in indices
            ],
        )
    end

    # - Minimum output flow above the minimum operating point
    let table_name = :min_output_flow_with_unit_commitment, cons = constraints[table_name]
        indices = indices_dict[table_name]
        attach_constraint!(
            model,
            cons,
            :min_output_flow_with_unit_commitment,
            [
                @constraint(
                    model,
                    flow_above_min_operating_point ≥ 0,
                    base_name = "min_output_flow_with_unit_commitment[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                ) for (row, flow_above_min_operating_point) in
                zip(indices, flow_above_min_operating_point_dict[table_name])
            ],
        )
    end

    # - Maximum output flow above the minimum operating point
    let table_name = :max_output_flow_with_unit_commitment, cons = constraints[table_name]
        indices = indices_dict[table_name]
        capacity = profile_times_capacity[table_name]
        units_on = JuMP.AffExpr[expr for expr in cons.expressions[:units_on]]
        attach_constraint!(
            model,
            cons,
            table_name,
            [
                @constraint(
                    model,
                    flow_above_min_operating_point ≤
                    (1 - row.min_operating_point::Float64) * capacity[row.id::Int] * units_on,
                    base_name = "max_output_flow_with_unit_commitment[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                ) for (row, flow_above_min_operating_point, units_on) in
                zip(indices, flow_above_min_operating_point_dict[table_name], units_on)
            ],
        )
    end

    let table_name = :max_ramp_with_unit_commitment, cons = constraints[table_name]
        indices = indices_dict[table_name]
        capacity = profile_times_capacity[table_name]
        ## Ramping Constraints with unit commitment
        # Note: In the first time block, the previous time block is the last one of the
        # representative period (cyclic condition) if `initial_units_on` is not defined.
        # Otherwise, the previous units on and flow are given by the initial state.
        units_on = JuMP.AffExpr[expr for expr in cons.expressions[:units_on]]
        flow_above_min_operating_point = flow_above_min_operating_point_dict[table_name]
        param_initial_units_on =
            _rolling_horizon_param_container(variables, :param_initial_units_on, rolling_horizon)
        param_initial_flow = _rolling_horizon_param_container(
            variables,
            :param_initial_flow_above_min_operating_point,
            rolling_horizon,
        )
        param_initial_capacity = _rolling_horizon_param_container(
            variables,
            :param_initial_profile_times_capacity,
            rolling_horizon,
        )
        if rolling_horizon
            attach_expression!(
                cons,
                :profile_times_capacity,
                JuMP.AffExpr[value for value in capacity],
            )
        end

        # - Maximum ramp-up rate limit to the flow above the operating point when having unit commitment variables
        attach_constraint!(
            model,
            constraints[table_name],
            :max_ramp_up_with_unit_commitment,
            [
                if row.time_block_start > 1 || ismissing(row.initial_units_on)
                    previous_id = _previous_ramping_id(row)
                    @constraint(
                        model,
                        flow_above_min_operating_point[row.id::Int] -
                        flow_above_min_operating_point[previous_id] ≤
                        row.max_ramp_up::Float64 *
                        min_outgoing_flow_duration *
                        capacity[row.id::Int] *
                        units_on[row.id::Int],
                        base_name = "max_ramp_up_with_unit_commitment[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                elseif ismissing(row.initial_output_flow)
                    @constraint(model, 0 == 0) # Placeholder when there is no initial output flow
                else
                    @constraint(
                        model,
                        flow_above_min_operating_point[row.id::Int] -
                        _initial_flow_above_min_operating_point(
                            row,
                            param_initial_flow,
                            rolling_horizon,
                        ) ≤
                        row.max_ramp_up::Float64 *
                        min_outgoing_flow_duration *
                        capacity[row.id::Int] *
                        units_on[row.id::Int],
                        base_name = "max_ramp_up_with_unit_commitment[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                end for (row, min_outgoing_flow_duration) in
                zip(indices, cons.coefficients[:min_outgoing_flow_duration])
            ],
        )

        # - Maximum ramp-down rate limit to the flow above the operating point when having unit commitment variables
        attach_constraint!(
            model,
            constraints[table_name],
            :max_ramp_down_with_unit_commitment,
            [
                if row.time_block_start > 1 || ismissing(row.initial_units_on)
                    previous_id = _previous_ramping_id(row)
                    @constraint(
                        model,
                        flow_above_min_operating_point[row.id::Int] -
                        flow_above_min_operating_point[previous_id] ≥
                        -row.max_ramp_down::Float64 *
                        min_outgoing_flow_duration *
                        capacity[row.id::Int] *
                        units_on[previous_id],
                        base_name = "max_ramp_down_with_unit_commitment[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                elseif ismissing(row.initial_output_flow)
                    @constraint(model, 0 == 0) # Placeholder when there is no initial output flow
                else
                    @constraint(
                        model,
                        flow_above_min_operating_point[row.id::Int] -
                        _initial_flow_above_min_operating_point(
                            row,
                            param_initial_flow,
                            rolling_horizon,
                        ) ≥
                        -row.max_ramp_down::Float64 *
                        min_outgoing_flow_duration *
                        capacity[row.id::Int] *
                        _unit_commitment_initial_value(
                            row.initial_units_on,
                            param_initial_units_on,
                            row.param_initial_units_on_id,
                            rolling_horizon,
                        ),
                        base_name = "max_ramp_down_with_unit_commitment[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                end for (row, min_outgoing_flow_duration) in
                zip(indices, cons.coefficients[:min_outgoing_flow_duration])
            ],
        )

        attach_constraint!(
            model,
            constraints[table_name],
            :max_output_flow_during_start_up,
            [
                begin
                    ramp_up = min(
                        row.max_ramp_up::Float64 * min_outgoing_flow_duration,
                        1 - row.min_operating_point::Float64,
                    )
                    if row.time_block_start > 1 || ismissing(row.initial_units_on)
                        previous_id = _previous_ramping_id(row)
                        @constraint(
                            model,
                            flow_above_min_operating_point[row.id::Int] ≤
                            capacity[row.id::Int] * (
                                ramp_up * units_on[row.id::Int] +
                                (1 - row.min_operating_point::Float64 - ramp_up) *
                                units_on[previous_id]
                            ),
                            base_name = "max_output_flow_during_start_up[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                        )
                    else
                        @constraint(
                            model,
                            flow_above_min_operating_point[row.id::Int] ≤
                            capacity[row.id::Int] * (
                                ramp_up * units_on[row.id::Int] +
                                (1 - row.min_operating_point::Float64 - ramp_up) *
                                _unit_commitment_initial_value(
                                    row.initial_units_on,
                                    param_initial_units_on,
                                    row.param_initial_units_on_id,
                                    rolling_horizon,
                                )
                            ),
                            base_name = "max_output_flow_during_start_up[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                        )
                    end
                end for (row, min_outgoing_flow_duration) in
                zip(indices, cons.coefficients[:min_outgoing_flow_duration])
            ],
        )

        attach_constraint!(
            model,
            constraints[table_name],
            :max_output_flow_during_shut_down,
            [
                begin
                    ramp_down = min(
                        row.max_ramp_down::Float64 * min_outgoing_flow_duration,
                        1 - row.min_operating_point::Float64,
                    )
                    if row.time_block_start > 1 || ismissing(row.initial_units_on)
                        previous_id = _previous_ramping_id(row)
                        @constraint(
                            model,
                            flow_above_min_operating_point[previous_id] ≤
                            capacity[previous_id] * (
                                ramp_down * units_on[previous_id] +
                                (1 - row.min_operating_point::Float64 - ramp_down) *
                                units_on[row.id::Int]
                            ),
                            base_name = "max_output_flow_during_shut_down[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                        )
                    elseif ismissing(row.initial_output_flow)
                        @constraint(model, 0 == 0) # Placeholder when there is no initial output flow
                    else
                        # The previous availability is unknown only before the modeled horizon.
                        initial_capacity = if rolling_horizon
                            param_initial_capacity[row.param_initial_profile_times_capacity_id::Int]
                        else
                            row.capacity::Float64
                        end
                        @constraint(
                            model,
                            _initial_flow_above_min_operating_point(
                                row,
                                param_initial_flow,
                                rolling_horizon,
                            ) ≤
                            initial_capacity * (
                                ramp_down * _unit_commitment_initial_value(
                                    row.initial_units_on,
                                    param_initial_units_on,
                                    row.param_initial_units_on_id,
                                    rolling_horizon,
                                ) +
                                (1 - row.min_operating_point::Float64 - ramp_down) *
                                units_on[row.id::Int]
                            ),
                            base_name = "max_output_flow_during_shut_down[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                        )
                    end
                end for (row, min_outgoing_flow_duration) in
                zip(indices, cons.coefficients[:min_outgoing_flow_duration])
            ],
        )
    end
    for table_name in (
        :max_ramp_without_unit_commitment_aggregated_vintage_method,
        :max_ramp_without_unit_commitment_compact_vintage_method,
    )
        cons = constraints[table_name]
        indices = indices_dict[table_name]
        capacity = available_profile_times_capacity[table_name]
        outgoing = JuMP.AffExpr[expr for expr in cons.expressions[:outgoing]]
        suffix = replace(string(table_name), "max_ramp_without_unit_commitment" => "")
        max_ramp_up_name = Symbol("max_ramp_up_without_unit_commitment$suffix")
        max_ramp_down_name = Symbol("max_ramp_down_without_unit_commitment$suffix")

        attach_constraint!(
            model,
            cons,
            max_ramp_up_name,
            [
                if row.time_block_start == 1
                    @constraint(model, 0 == 0)
                else
                    @constraint(
                        model,
                        outgoing[row.id::Int] - outgoing[row.previous_id::Int] ≤
                        row.max_ramp_up::Float64 *
                        min_outgoing_flow_duration *
                        capacity[row.id::Int],
                        base_name = "max_ramp_up_without_unit_commitment[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                end for (row, min_outgoing_flow_duration) in
                zip(indices, cons.coefficients[:min_outgoing_flow_duration])
            ],
        )

        attach_constraint!(
            model,
            cons,
            max_ramp_down_name,
            [
                if row.time_block_start == 1
                    @constraint(model, 0 == 0)
                else
                    @constraint(
                        model,
                        outgoing[row.id::Int] - outgoing[row.previous_id::Int] ≥
                        -row.max_ramp_down::Float64 *
                        min_outgoing_flow_duration *
                        capacity[row.id::Int],
                        base_name = "max_ramp_down_without_unit_commitment[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                end for (row, min_outgoing_flow_duration) in
                zip(indices, cons.coefficients[:min_outgoing_flow_duration])
            ],
        )
    end
    return nothing
end

function _ramping_profile_times_capacity(indices, profiles, ::Type{T}) where {T}
    return convert(
        Vector{T},
        [
            _profile_aggregate(
                profiles.rep_period,
                (
                    row.profile_name::Union{Missing,String},
                    Int32(row.milestone_year),
                    Int32(row.rep_period),
                ),
                Int(row.time_block_start):Int(row.time_block_end),
                Statistics.mean,
                1.0,
            ) * row.capacity::Float64 for row in indices
        ],
    )
end

function _append_ramping_data_to_indices(connection, table_name, allow_consumers)
    profile_type_condition = if allow_consumers
        "(
            assets_profiles.profile_type = 'availability'
            OR
            (asset.type = 'consumer' AND
            assets_profiles.profile_type = 'demand')
        )"
    else
        "assets_profiles.profile_type = 'availability'"
    end

    return DuckDB.query(
        connection,
        "SELECT
            cons.*,
            asset.capacity,
            asset.min_operating_point,
            asset.max_ramp_up,
            asset.max_ramp_down,
            assets_profiles.profile_name
        FROM cons_$table_name AS cons
        LEFT JOIN asset
            ON cons.asset = asset.asset
        LEFT OUTER JOIN assets_profiles
            ON cons.asset = assets_profiles.asset
            AND cons.milestone_year = assets_profiles.commission_year
            AND $profile_type_condition
        ORDER BY cons.id
        ",
    )
end

"""
    _append_ramping_with_unit_commitment_data_to_indices(connection, table_name, rolling_horizon)

Return the indices of `cons_\$table_name` with the ramping data (see `_append_ramping_data_to_indices`) and the data
needed to link each time block to the previous one:

- `previous_id`: the id of the previous time block of the representative period (NULL in the first
  time block). The ids are not assumed to follow the time blocks.
- `cycle_id`: the id of the last time block of the representative period (cyclic condition).
- `initial_units_on` and `initial_output_flow`: the initial state of the asset.
- `param_initial_units_on_id`, `param_initial_flow_above_min_operating_point_id`, and
  `param_initial_profile_times_capacity_id`: the ids of the rolling horizon parameters of the initial
  state (NULL if `rolling_horizon` is false).
"""
function _append_ramping_with_unit_commitment_data_to_indices(
    connection,
    table_name,
    rolling_horizon,
)
    param_units_on =
        _rolling_horizon_param_id_sql(rolling_horizon, "param_initial_units_on", "cons")
    param_flow = _rolling_horizon_param_id_sql(
        rolling_horizon,
        "param_initial_flow_above_min_operating_point",
        "cons",
    )
    param_capacity = _rolling_horizon_param_id_sql(
        rolling_horizon,
        "param_initial_profile_times_capacity",
        "cons",
    )
    return DuckDB.query(
        connection,
        "SELECT
            cons.*,
            asset.capacity,
            asset.min_operating_point,
            asset.max_ramp_up,
            asset.max_ramp_down,
            assets_profiles.profile_name,
            LAG(cons.id) OVER (
                PARTITION BY cons.asset, cons.milestone_year, cons.rep_period
                ORDER BY cons.time_block_start
            ) AS previous_id,
            LAST_VALUE(cons.id) OVER (
                PARTITION BY cons.asset, cons.milestone_year, cons.rep_period
                ORDER BY cons.time_block_start
                ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
            ) AS cycle_id,
            asset_milestone.initial_units_on,
            asset_milestone.initial_output_flow,
            $(param_units_on.select),
            $(param_flow.select),
            $(param_capacity.select),
        FROM cons_$table_name AS cons
        LEFT JOIN asset
            ON cons.asset = asset.asset
        LEFT JOIN asset_milestone
            ON cons.asset = asset_milestone.asset
            AND cons.milestone_year = asset_milestone.milestone_year
        LEFT OUTER JOIN assets_profiles
            ON cons.asset = assets_profiles.asset
            AND cons.milestone_year = assets_profiles.commission_year
            AND assets_profiles.profile_type = 'availability'
        $(param_units_on.join)
        $(param_flow.join)
        $(param_capacity.join)
        ORDER BY cons.id
        ",
    )
end

"""
    _previous_ramping_id(row)

Return the id of the time block before `row` in the ramping constraints with unit commitment.
In the first time block, this is the last time block of the representative period (cyclic condition).
"""
function _previous_ramping_id(row)
    return row.time_block_start > 1 ? row.previous_id::Int : row.cycle_id::Int
end

"""
    _initial_flow_above_min_operating_point(row, param_container, rolling_horizon)

Return the flow above the minimum operating point before the first time block as an `AffExpr`.
In the rolling horizon, this is a parameter; otherwise it is computed from the initial state as
`initial_output_flow - min_operating_point * capacity * initial_units_on`.
"""
function _initial_flow_above_min_operating_point(row, param_container, rolling_horizon)
    if rolling_horizon
        return JuMP.AffExpr(
            0.0,
            param_container[row.param_initial_flow_above_min_operating_point_id::Int] => 1.0,
        )
    end
    return JuMP.AffExpr(
        row.initial_output_flow::Float64 -
        row.min_operating_point * row.capacity * row.initial_units_on::Float64,
    )
end

"""
    _append_ramping_data_to_indices_aggregated_vintage_method(connection, table_name)

Return the indices of `cons_\$table_name` with the ramping data of the aggregated vintage method,
including `previous_id`: the id of the previous time block of the representative period (NULL in
the first time block). The ids are not assumed to follow the time blocks.
"""
function _append_ramping_data_to_indices_aggregated_vintage_method(connection, table_name)
    return DuckDB.query(
        connection,
        "SELECT
            cons.*,
            LAG(cons.id) OVER (
                PARTITION BY cons.asset, cons.milestone_year, cons.rep_period
                ORDER BY cons.time_block_start
            ) AS previous_id,
            asset.capacity,
            asset.max_ramp_up,
            asset.max_ramp_down,
            expr_avail.id AS avail_id,
            avail_profile.profile_name
        FROM cons_$table_name AS cons
        LEFT JOIN asset ON cons.asset = asset.asset
        LEFT JOIN expr_available_asset_units_aggregated_vintage_method AS expr_avail
            ON cons.asset = expr_avail.asset
            AND cons.milestone_year = expr_avail.milestone_year
        LEFT OUTER JOIN assets_profiles AS avail_profile
            ON cons.asset = avail_profile.asset
            AND expr_avail.commission_year = avail_profile.commission_year
            AND avail_profile.profile_type = 'availability'
        ORDER BY cons.id
        ",
    )
end

"""
    _append_ramping_data_to_indices_compact_vintage_method(connection, table_name)

Return the indices of `cons_\$table_name` with the ramping data of the compact vintage method,
including `previous_id`: the id of the previous time block of the representative period (NULL in
the first time block). The ids are not assumed to follow the time blocks.
"""
function _append_ramping_data_to_indices_compact_vintage_method(connection, table_name)
    return DuckDB.query(
        connection,
        "WITH cons_neighbors AS (
            SELECT
                cons.id,
                LAG(cons.id) OVER (
                    PARTITION BY cons.asset, cons.milestone_year, cons.rep_period
                    ORDER BY cons.time_block_start
                ) AS previous_id
            FROM cons_$table_name AS cons
        )
        SELECT
            cons.id,
            ANY_VALUE(cons.asset) AS asset,
            ANY_VALUE(cons.milestone_year) AS milestone_year,
            ANY_VALUE(cons.rep_period) AS rep_period,
            ANY_VALUE(cons.time_block_start) AS time_block_start,
            ANY_VALUE(cons.time_block_end) AS time_block_end,
            ANY_VALUE(cons_neighbors.previous_id) AS previous_id,
            ANY_VALUE(asset.capacity) AS capacity,
            ANY_VALUE(asset.max_ramp_up) AS max_ramp_up,
            ANY_VALUE(asset.max_ramp_down) AS max_ramp_down,
            ARRAY_AGG(expr_avail.id ORDER BY expr_avail.commission_year) AS avail_indices,
            ARRAY_AGG(avail_profile.profile_name ORDER BY expr_avail.commission_year) AS avail_profile_name
        FROM cons_$table_name AS cons
        LEFT JOIN cons_neighbors ON cons.id = cons_neighbors.id
        LEFT JOIN asset ON cons.asset = asset.asset
        LEFT JOIN expr_available_asset_units_compact_vintage_method AS expr_avail
            ON cons.asset = expr_avail.asset
            AND cons.milestone_year = expr_avail.milestone_year
        LEFT OUTER JOIN assets_profiles AS avail_profile
            ON cons.asset = avail_profile.asset
            AND expr_avail.commission_year = avail_profile.commission_year
            AND avail_profile.profile_type = 'availability'
        GROUP BY cons.id
        ORDER BY cons.id
        ",
    )
end

# The below two functions are very similar
# - Select compact investment method and compact expression
function _append_available_units_data_compact_method(connection, table_name)
    return DuckDB.query(
        connection,
        "SELECT
            cons.id,
            ANY_VALUE(cons.asset) AS asset,
            ANY_VALUE(cons.milestone_year) AS milestone_year,
            ANY_VALUE(cons.rep_period) AS rep_period,
            ANY_VALUE(cons.time_block_start) AS time_block_start,
            ANY_VALUE(cons.time_block_end) AS time_block_end,
            ARRAY_AGG(expr_avail.id) AS avail_indices,
            ANY_VALUE(var_units_on.id) AS units_on_id,
        FROM cons_$table_name AS cons
        LEFT JOIN expr_available_asset_units_compact_vintage_method AS expr_avail
            ON cons.asset = expr_avail.asset
            AND cons.milestone_year = expr_avail.milestone_year
        LEFT JOIN asset
            ON cons.asset = asset.asset
        LEFT JOIN var_units_on
            ON var_units_on.asset = cons.asset
            AND var_units_on.milestone_year = cons.milestone_year
            AND var_units_on.rep_period = cons.rep_period
            AND var_units_on.time_block_start = cons.time_block_start
        WHERE asset.vintage_method = 'compact_profiles'
        GROUP BY cons.id
        ORDER BY cons.id
        ",
    )
end

# - Select simple investment method and simple expression (including none method)
function _append_available_units_data_aggregated_vintage_method(connection, table_name)
    return DuckDB.query(
        connection,
        "SELECT
            cons.id,
            cons.asset AS asset,
            cons.milestone_year AS milestone_year,
            cons.rep_period AS rep_period,
            cons.time_block_start AS time_block_start,
            cons.time_block_end AS time_block_end,
            expr_avail.id AS avail_id,
            var_units_on.id AS units_on_id,
        FROM cons_$table_name AS cons
        LEFT JOIN expr_available_asset_units_aggregated_vintage_method AS expr_avail
            ON cons.asset = expr_avail.asset
            AND cons.milestone_year = expr_avail.milestone_year
        LEFT JOIN asset
            ON cons.asset = asset.asset
        LEFT JOIN var_units_on
            ON var_units_on.asset = cons.asset
            AND var_units_on.milestone_year = cons.milestone_year
            AND var_units_on.rep_period = cons.rep_period
            AND var_units_on.time_block_start = cons.time_block_start
        WHERE asset.vintage_method = 'aggregated'
        ORDER BY cons.id
        ",
    )
end
