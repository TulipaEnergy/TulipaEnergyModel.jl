"""
    add_demand_response_constraints!(connection, model, variables, constraints, profiles)

Adds the demand response constraints for consumer assets using the
`shifting_with_recovery` method, including deviation bounds and duration-weighted
recovery constraints.
"""
function add_demand_response_constraints!(connection, model, variables, constraints, profiles)
    d_increase = variables[:dr_demand_increase].container
    d_decrease = variables[:dr_demand_decrease].container

    for row in DuckDB.query(
        connection,
        "SELECT
            dr_inc.id AS increase_id,
            dr_dec.id AS decrease_id,
            coalesce(dr_inc.asset, dr_dec.asset) AS asset,
            coalesce(dr_inc.milestone_year, dr_dec.milestone_year) AS milestone_year,
            coalesce(dr_inc.rep_period, dr_dec.rep_period) AS rep_period,
            coalesce(dr_inc.time_block_start, dr_dec.time_block_start) AS time_block_start,
            coalesce(dr_inc.time_block_end, dr_dec.time_block_end) AS time_block_end,
            asset_milestone.peak_demand,
            asset_milestone.dr_max_shift_fraction,
            assets_profiles.profile_name,
        FROM var_dr_demand_increase AS dr_inc
        FULL OUTER JOIN var_dr_demand_decrease AS dr_dec
            ON dr_inc.asset = dr_dec.asset
            AND dr_inc.milestone_year = dr_dec.milestone_year
            AND dr_inc.rep_period = dr_dec.rep_period
            AND dr_inc.time_block_start = dr_dec.time_block_start
            AND dr_inc.time_block_end = dr_dec.time_block_end
        LEFT JOIN asset_milestone
            ON coalesce(dr_inc.asset, dr_dec.asset) = asset_milestone.asset
            AND coalesce(dr_inc.milestone_year, dr_dec.milestone_year) = asset_milestone.milestone_year
        LEFT OUTER JOIN assets_profiles
            ON coalesce(dr_inc.asset, dr_dec.asset) = assets_profiles.asset
            AND coalesce(dr_inc.milestone_year, dr_dec.milestone_year) = assets_profiles.commission_year
            AND assets_profiles.profile_type = 'demand'
        ORDER BY increase_id NULLS LAST, decrease_id
        ",
    )
        if ismissing(row.increase_id) || ismissing(row.decrease_id)
            error(
                "Demand response increase and decrease indices do not match for asset '$(row.asset)' in milestone year $(row.milestone_year), representative period $(row.rep_period), block $(row.time_block_start):$(row.time_block_end).",
            )
        end
        demand_agg = _profile_aggregate(
            profiles.rep_period,
            (row.profile_name, row.milestone_year, row.rep_period),
            row.time_block_start:row.time_block_end,
            Statistics.mean,
            1.0,
        )
        max_deviation = row.dr_max_shift_fraction * demand_agg * row.peak_demand
        JuMP.set_upper_bound(d_increase[row.increase_id], max_deviation)
        JuMP.set_upper_bound(d_decrease[row.decrease_id], max_deviation)
    end

    let cons = constraints[:dr_window_balance]
        attach_constraint!(
            model,
            cons,
            :dr_window_balance,
            [
                begin
                    for (increase_id, decrease_id) in zip(row.increase_ids, row.decrease_ids)
                        if ismissing(increase_id) || ismissing(decrease_id)
                            error(
                                "Demand response increase and decrease indices do not match in window $(row.time_block_start):$(row.time_block_end).",
                            )
                        end
                    end
                    @constraint(
                        model,
                        sum(
                            (d_increase[increase_id] - d_decrease[decrease_id]) * duration for
                            (increase_id, decrease_id, duration) in
                            zip(row.increase_ids, row.decrease_ids, row.durations)
                        ) == 0,
                        base_name = "dr_window_balance[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                end for row in DuckDB.query(
                    connection,
                    "SELECT
                        cons.id,
                        cons.asset,
                        cons.milestone_year,
                        cons.rep_period,
                        cons.time_block_start,
                        cons.time_block_end,
                        array_agg(dr_inc.id ORDER BY dr_inc.time_block_start) AS increase_ids,
                        array_agg(dr_dec.id ORDER BY dr_inc.time_block_start) AS decrease_ids,
                        array_agg(
                            dr_inc.time_block_end - dr_inc.time_block_start + 1
                            ORDER BY dr_inc.time_block_start
                        ) AS durations,
                    FROM cons_dr_window_balance AS cons
                    LEFT JOIN var_dr_demand_increase AS dr_inc
                        ON cons.asset = dr_inc.asset
                        AND cons.milestone_year = dr_inc.milestone_year
                        AND cons.rep_period = dr_inc.rep_period
                        AND dr_inc.time_block_start >= cons.time_block_start
                        AND dr_inc.time_block_end <= cons.time_block_end
                    LEFT JOIN var_dr_demand_decrease AS dr_dec
                        ON dr_inc.asset = dr_dec.asset
                        AND dr_inc.milestone_year = dr_dec.milestone_year
                        AND dr_inc.rep_period = dr_dec.rep_period
                        AND dr_inc.time_block_start = dr_dec.time_block_start
                        AND dr_inc.time_block_end = dr_dec.time_block_end
                    GROUP BY
                        cons.id,
                        cons.asset,
                        cons.milestone_year,
                        cons.rep_period,
                        cons.time_block_start,
                        cons.time_block_end
                    ORDER BY cons.id
                    ",
                )
            ],
        )
    end

    _add_demand_response_saturation_constraints!(
        connection,
        model,
        variables,
        constraints,
        profiles,
    )

    return
end

function _add_demand_response_saturation_constraints!(
    connection,
    model,
    variables,
    constraints,
    profiles,
)
    saturation_variables = variables[:dr_saturation].container
    baseline_volume_by_window = Dict{Tuple{String,Int,Int,Int},Float64}()

    for row in DuckDB.query(
        connection,
        "SELECT
            state.asset,
            state.milestone_year,
            state.rep_period,
            state.window_id,
            state.time_block_start,
            state.time_block_end,
            asset_milestone.peak_demand,
            assets_profiles.profile_name,
        FROM var_dr_saturation AS state
        LEFT JOIN asset_milestone
            ON state.asset = asset_milestone.asset
            AND state.milestone_year = asset_milestone.milestone_year
        LEFT OUTER JOIN assets_profiles
            ON state.asset = assets_profiles.asset
            AND state.milestone_year = assets_profiles.commission_year
            AND assets_profiles.profile_type = 'demand'
        ORDER BY state.asset, state.milestone_year, state.rep_period, state.window_id,
            state.time_block_start
        ",
    )
        demand_profile = _profile_aggregate(
            profiles.rep_period,
            (row.profile_name, row.milestone_year, row.rep_period),
            row.time_block_start:row.time_block_end,
            Statistics.mean,
            1.0,
        )
        block_duration = row.time_block_end - row.time_block_start + 1
        window_key =
            (row.asset::String, Int(row.milestone_year), Int(row.rep_period), Int(row.window_id))
        baseline_volume_by_window[window_key] =
            get(baseline_volume_by_window, window_key, 0.0) +
            demand_profile * row.peak_demand * block_duration
    end

    let cons = constraints[:dr_saturation]
        attach_constraint!(
            model,
            cons,
            :dr_saturation,
            [
                begin
                    if ismissing(row.increase_id) || ismissing(row.decrease_id)
                        error(
                            "Demand response indices do not match for saturation state in block $(row.time_block_start):$(row.time_block_end).",
                        )
                    end

                    window_key = (
                        row.asset::String,
                        Int(row.milestone_year),
                        Int(row.rep_period),
                        Int(row.window_id),
                    )
                    baseline_volume = baseline_volume_by_window[window_key]
                    denominator = iszero(baseline_volume) ? 1.0 : baseline_volume
                    saturation = saturation_variables[row.saturation_id]
                    JuMP.set_lower_bound(saturation, -row.dr_saturation_down_fraction)
                    JuMP.set_upper_bound(saturation, row.dr_saturation_up_fraction)

                    previous_saturation = if ismissing(row.previous_saturation_id)
                        0.0
                    else
                        saturation_variables[row.previous_saturation_id]
                    end

                    # The RP timestep duration cancels in this normalized ratio.
                    @constraint(
                        model,
                        saturation ==
                        previous_saturation +
                        (
                            variables[:dr_demand_increase].container[row.increase_id] -
                            variables[:dr_demand_decrease].container[row.decrease_id]
                        ) * row.block_duration / denominator,
                        base_name = "dr_saturation[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
                    )
                end for row in DuckDB.query(
                    connection,
                    "SELECT
                        saturation.*,
                        transition.saturation_id,
                        transition.increase_id,
                        transition.decrease_id,
                        transition.previous_saturation_id,
                        transition.block_duration,
                        asset_milestone.dr_saturation_up_fraction,
                        asset_milestone.dr_saturation_down_fraction,
                    FROM cons_dr_saturation AS transition
                    INNER JOIN var_dr_saturation AS saturation
                        ON transition.saturation_id = saturation.id
                    LEFT JOIN asset_milestone
                        ON saturation.asset = asset_milestone.asset
                        AND saturation.milestone_year = asset_milestone.milestone_year
                    ORDER BY transition.id
                    ",
                )
            ],
        )
    end

    return nothing
end
