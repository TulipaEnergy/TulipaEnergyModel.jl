"""
    add_scalar_rolling_horizon_parameter!(model, variables, connection, param_table_name)

Create the rolling horizon Parameters for the table `param_table_name`.
This assumes that the table named `param_table_name` has a column
`original_value` and uses that as initial value for the variable.

The container is saved in the `model[key]` and the `TulipaVariable` for the
parameter is stored in `variables[key]`, where `key = Symbol(param_table_name)`.
"""
function add_scalar_rolling_horizon_parameter!(model, variables, connection, param_table_name)
    initial_value =
        [row.original_value::Float64 for row in DuckDB.query(connection, "FROM $param_table_name")]
    num_rows = length(initial_value)
    param = TulipaVariable(connection, param_table_name)
    param.container = @variable(model, [1:num_rows] in JuMP.Parameter.(initial_value))

    key = Symbol(param_table_name)
    model[key] = param.container
    variables[key] = param
    return param
end

"""
    add_rolling_horizon_parameters!(connection, model, variables, profiles, window_length)

Create Parameters to handle rolling horizon.

The profile parameters are attached to `profiles.rep_period`.

The other parameters are the ones that have initial value and are updated between windows:

- `param_initial_storage_level`: the initial storage level of the storage assets.
- `param_initial_units_on`: the units on before the first time block of the unit commitment assets with
  `initial_units_on`.
- `param_start_up_history` and `param_shut_down_history`: the start-ups and shut-downs `lag` timesteps before
  the first time block of the 3var unit commitment assets with `initial_units_on`. Only the lags inside the
  longest minimum/maximum up time or minimum down time are created.
- `param_initial_flow_above_min_operating_point`: the flow above the minimum operating point before the first
  time block of the unit commitment assets with ramping and `initial_output_flow`.
- `param_initial_profile_times_capacity`: the available capacity per unit in the same previous block.
  The first window uses nameplate capacity because the previous availability is unknown.

These must be filtered from the corresponding indices table when time_block_start = 1.
The corresponding parameters is saved in the variables and in the model.
"""
function add_rolling_horizon_parameters!(connection, model, variables, profiles, window_length)
    # Profiles
    for (_, profile_object) in profiles.rep_period
        profile_object.rolling_horizon_variables =
            @variable(model, [1:window_length] in JuMP.Parameter(0.0))
    end

    # Scalar rolling horizon parameters
    # These need a table filtering where time_block_start = 1, and the current
    # strategy is to create a table `param_NAME` and call
    # add_scalar_rolling_horizon_parameter!.

    ## initial_storage_level
    DuckDB.query(
        connection,
        """
        DROP SEQUENCE IF EXISTS id;
        CREATE SEQUENCE id START 1;
        CREATE OR REPLACE TABLE param_initial_storage_level AS
        SELECT
            nextval('id') as id,
            var.asset,
            var.milestone_year,
            var.rep_period,
            var.id as var_storage_id,
            expr_avail.id AS available_energy_capacity_id,
            asset_milestone.initial_storage_level as original_value
        FROM var_storage_level_intra_rep_period as var
        LEFT JOIN asset_milestone
            ON var.asset = asset_milestone.asset
            AND var.milestone_year = asset_milestone.milestone_year
        LEFT JOIN expr_available_energy_capacity_aggregated_vintage_method AS expr_avail
            ON var.asset = expr_avail.asset
            AND var.milestone_year = expr_avail.milestone_year
        WHERE time_block_start = 1;
        DROP SEQUENCE id;
        """,
    )
    add_scalar_rolling_horizon_parameter!(
        model,
        variables,
        connection,
        "param_initial_storage_level",
    )

    ## unit commitment initial state
    _create_unit_commitment_rolling_horizon_parameter_tables!(connection)
    for param_table_name in (
        "param_initial_units_on",
        "param_start_up_history",
        "param_shut_down_history",
        "param_initial_flow_above_min_operating_point",
        "param_initial_profile_times_capacity",
    )
        add_scalar_rolling_horizon_parameter!(model, variables, connection, param_table_name)
    end

    return
end

"""
    _create_unit_commitment_rolling_horizon_parameter_tables!(connection)

Create the tables of the unit commitment rolling horizon parameters (see [`add_rolling_horizon_parameters!`](@ref)).
The `original_value` of the history parameters is the `initial_units_on` (for the start-ups) or the initial units
that are off (for the shut-downs) at the lag given by `initial_units_on_duration` or `initial_units_off_duration`,
and 0 otherwise.
"""
function _create_unit_commitment_rolling_horizon_parameter_tables!(connection)
    DuckDB.query(
        connection,
        """
        DROP SEQUENCE IF EXISTS id;
        CREATE SEQUENCE id START 1;
        CREATE OR REPLACE TABLE param_initial_units_on AS
        SELECT
            nextval('id') AS id,
            var.asset,
            var.milestone_year,
            var.rep_period,
            asset_milestone.initial_units_on AS original_value
        FROM var_units_on AS var
        LEFT JOIN asset_milestone
            ON var.asset = asset_milestone.asset
            AND var.milestone_year = asset_milestone.milestone_year
        WHERE var.time_block_start = 1
            AND asset_milestone.initial_units_on IS NOT NULL;
        DROP SEQUENCE id;
        """,
    )

    for (
        param_table_name,
        var_table_name,
        duration_sql,
        initial_duration_column,
        initial_value_sql,
    ) in (
        (
            "param_start_up_history",
            "var_start_up",
            "GREATEST(
                COALESCE(CEIL(asset.minimum_up_time::DOUBLE / rpd.resolution::DOUBLE), 0),
                COALESCE(CEIL(asset.maximum_up_time::DOUBLE / rpd.resolution::DOUBLE), 0)
            )",
            "initial_units_on_duration",
            "asset_milestone.initial_units_on",
        ),
        (
            "param_shut_down_history",
            "var_shut_down",
            "COALESCE(CEIL(asset.minimum_down_time::DOUBLE / rpd.resolution::DOUBLE), 0)",
            "initial_units_off_duration",
            "GREATEST(COALESCE(initial_units.initial_units, 0.0) - asset_milestone.initial_units_on, 0.0)",
        ),
    )
        DuckDB.query(
            connection,
            """
            DROP SEQUENCE IF EXISTS id;
            CREATE SEQUENCE id START 1;
            CREATE OR REPLACE TABLE $param_table_name AS
            WITH initial_units AS (
                SELECT asset, milestone_year, SUM(initial_units) AS initial_units
                FROM asset_both
                GROUP BY asset, milestone_year
            ),
            history AS (
                SELECT
                    var.asset,
                    var.milestone_year,
                    var.rep_period,
                    CAST($duration_sql AS INTEGER) - 1 AS num_lags,
                    CASE
                        WHEN asset_milestone.$initial_duration_column IS NULL THEN NULL
                        ELSE GREATEST(
                            CAST(CEIL(asset_milestone.$initial_duration_column / rpd.resolution::DOUBLE) AS INTEGER),
                            1
                        )
                    END AS initial_timesteps,
                    $initial_value_sql AS initial_value
                FROM $var_table_name AS var
                LEFT JOIN asset
                    ON var.asset = asset.asset
                LEFT JOIN asset_milestone
                    ON var.asset = asset_milestone.asset
                    AND var.milestone_year = asset_milestone.milestone_year
                LEFT JOIN initial_units
                    ON var.asset = initial_units.asset
                    AND var.milestone_year = initial_units.milestone_year
                LEFT JOIN rep_periods_data AS rpd
                    ON var.milestone_year = rpd.milestone_year
                    AND var.rep_period = rpd.rep_period
                WHERE var.time_block_start = 1
                    AND asset_milestone.initial_units_on IS NOT NULL
            )
            SELECT
                nextval('id') AS id,
                sub.*
            FROM (
                SELECT
                    history.asset,
                    history.milestone_year,
                    history.rep_period,
                    lags.lag,
                    CASE
                        WHEN lags.lag = history.initial_timesteps THEN history.initial_value
                        ELSE 0.0
                    END::DOUBLE AS original_value
                FROM history
                CROSS JOIN LATERAL (
                    SELECT UNNEST(generate_series(1, history.num_lags)) AS lag
                ) AS lags
                ORDER BY history.asset, history.milestone_year, history.rep_period, lags.lag
            ) AS sub;
            DROP SEQUENCE id;
            """,
        )
    end

    for (param_table_name, initial_value_sql) in (
        (
            "param_initial_flow_above_min_operating_point",
            "asset_milestone.initial_output_flow
             - asset.min_operating_point * asset.capacity * asset_milestone.initial_units_on",
        ),
        ("param_initial_profile_times_capacity", "asset.capacity"),
    )
        DuckDB.query(
            connection,
            """
            DROP SEQUENCE IF EXISTS id;
            CREATE SEQUENCE id START 1;
            CREATE OR REPLACE TABLE $param_table_name AS
            SELECT
                nextval('id') AS id,
                cons.asset,
                cons.milestone_year,
                cons.rep_period,
                $initial_value_sql AS original_value
            FROM cons_max_ramp_with_unit_commitment AS cons
            LEFT JOIN asset
                ON cons.asset = asset.asset
            LEFT JOIN asset_milestone
                ON cons.asset = asset_milestone.asset
                AND cons.milestone_year = asset_milestone.milestone_year
            WHERE cons.time_block_start = 1
                AND asset_milestone.initial_units_on IS NOT NULL
                AND asset_milestone.initial_output_flow IS NOT NULL;
            DROP SEQUENCE id;
            """,
        )
    end

    return
end
