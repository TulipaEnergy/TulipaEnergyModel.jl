"""
    DataValidationException

Exception related to data validation of the Tulipa Energy Model input data.
"""
mutable struct DataValidationException <: Exception
    error_messages::Vector{String}
end

function Base.showerror(io::IO, ex::DataValidationException)
    println(io, "DataValidationException: The following issues were found in the data:")
    for error_message in ex.error_messages
        println(io, "- " * error_message)
    end
end

"""
    validate_data!(connection)

Raises an error if the data is not valid.
"""
function validate_data!(connection)
    error_messages = String[]

    for (log_msg, validation_function, fail_fast) in (
        ("has all tables and columns", _validate_has_all_tables_and_columns!, true),
        ("no duplicate rows", _validate_no_duplicate_rows!, false),
        ("valid schema's oneOf constraints", _validate_schema_one_of_constraints!, false),
        (
            "valid schema's numeric minimum and maximum constraints",
            _validate_schema_min_max_constraints!,
            false,
        ),
        (
            "no legacy investment limit columns",
            _validate_no_legacy_investment_limit_columns!,
            false,
        ),
        (
            "investment and available units limits are valid",
            _validate_investment_and_available_units_limits!,
            false,
        ),
        (
            "only transport flows are investable",
            _validate_only_transport_flows_are_investable!,
            false,
        ),
        (
            "flow_both only contain transport flows",
            _validate_flow_both_table_does_not_contain_non_transport_flows!,
            false,
        ),
        ("group consistency between tables", _validate_group_consistency!, false),
        (
            "stochastic scenario probabilities sum to 1",
            _validate_stochastic_scenario_probabilities_sum_to_one!,
            false,
        ),
        (
            "data consistency for aggregated vintage method",
            _validate_aggregated_vintage_method_data_consistency!,
            false,
        ),
        (
            "investable storage assets using binary method should have investment maximum limit > 0",
            _validate_use_binary_storage_method_has_investment_max_limit!,
            false,
        ),
        ("check DC OPF data", _validate_dc_opf_data!, false),
        (
            "consumer assets use the aggregated vintage method",
            _validate_consumer_uses_aggregated_vintage_method!,
            false,
        ),
        ("demand response data is consistent", _validate_demand_response!, false),
        (
            "maximum up time is greater than or equal to minimum up time",
            _validate_maximum_up_time_not_less_than_minimum_up_time!,
            false,
        ),
        (
            "unit commitment initial state is consistent",
            _validate_unit_commitment_initial_state!,
            false,
        ),
        (
            "consistency between asset_commission and asset_both",
            _validate_asset_commission_and_asset_both_consistency!,
            false,
        ),
        (
            "consistency between flow_commission and asset_both",
            _validate_flow_commission_and_asset_both_consistency!,
            false,
        ),
        (
            "consistency between investable and asset_both",
            _validate_investable_and_asset_both_consistency!,
            false,
        ),
        (
            "consumer unit commitment used as bids has right data",
            _validate_bid_related_data!,
            false,
        ),
        (
            "commodity_price profiles require commodity_price > 0",
            _validate_commodity_price_consistency!,
            false,
        ),
        (
            "model_parameters has exactly one row",
            _validate_model_parameters_has_exactly_one_row!,
            true,
        ),
        (
            "model_parameters discount_year is valid",
            _validate_model_parameters_discount_year!,
            false,
        ),
    )
        @timeit to "$log_msg" validation_function(error_messages, connection)
        if fail_fast && length(error_messages) > 0
            break
        end
    end

    if length(error_messages) > 0
        throw(DataValidationException(error_messages))
    end

    return
end

function _validate_has_all_tables_and_columns!(error_messages, connection)
    for (table_name, table) in TulipaEnergyModel.schema_per_table_name
        columns_from_connection = [
            row.column_name::String for row in DuckDB.query(
                connection,
                "SELECT column_name FROM duckdb_columns() WHERE table_name = '$table_name'",
            )
        ]
        if length(columns_from_connection) == 0
            # Just to make sure that this is not a random case with no columns but the table exists
            count_tables =
                count_rows_from(connection, "duckdb_tables() WHERE table_name = '$table_name'")
            has_table = count_tables == 1
            if !has_table
                push!(error_messages, "Table '$table_name' expected but not found")
                continue
            end
        end

        for column in keys(table)
            if !(column in columns_from_connection)
                push!(error_messages, "Column '$column' is missing from table '$table_name'")
            end
        end
    end

    return error_messages
end

function _validate_no_duplicate_rows!(error_messages, connection)
    # It should be possible to add a primary key to the tables below to avoid this validation.
    # However, where to add this, and how to ensure it was added is not clear.
    for (table, primary_keys) in (
        ("asset", [:asset]),
        ("asset_both", [:asset, :milestone_year, :commission_year]),
        ("asset_commission", [:asset, :commission_year]),
        ("asset_milestone", [:asset, :milestone_year]),
        ("assets_profiles", [:asset, :commission_year, :profile_type]),
        ("assets_rep_periods_partitions", [:asset, :milestone_year, :rep_period]),
        ("assets_timeframe_partitions", [:asset, :milestone_year]),
        ("assets_timeframe_profiles", [:asset, :milestone_year, :profile_type]),
        ("flow", [:from_asset, :to_asset]),
        ("flow_both", [:from_asset, :to_asset, :milestone_year, :commission_year]),
        ("flow_commission", [:from_asset, :to_asset, :commission_year]),
        ("flow_milestone", [:from_asset, :to_asset, :milestone_year]),
        ("flows_profiles", [:from_asset, :to_asset, :milestone_year, :profile_type]),
        ("flows_rep_periods_partitions", [:from_asset, :to_asset, :milestone_year, :rep_period]),
        ("investment_group_asset", [:name, :milestone_year]),
        ("profiles_rep_periods", [:profile_name, :milestone_year, :rep_period, :timestep]),
        ("profiles_timeframe", [:profile_name, :milestone_year, :period]),
        ("rep_periods_data", [:milestone_year, :rep_period]),
        ("rep_periods_mapping", [:milestone_year, :scenario, :period, :rep_period]),
        ("stochastic_scenario", [:scenario]),
        ("timeframe_data", [:milestone_year, :period]),
    )
        _validate_no_duplicate_rows!(error_messages, connection, table, primary_keys)
    end

    return error_messages
end

function _validate_no_duplicate_rows!(error_messages, connection, table, primary_keys)
    keys_as_string = join(primary_keys, ", ")
    for row in DuckDB.query(
        connection,
        "SELECT $keys_as_string, COUNT(*) FROM $table GROUP BY $keys_as_string HAVING COUNT(*) > 1",
    )
        values = join(["$k=$(row[k])" for k in primary_keys], ", ")
        push!(error_messages, "Table $table has duplicate entries for ($values)")
    end

    return error_messages
end

function _validate_schema_one_of_constraints!(error_messages, connection)
    for (table_name, table) in TulipaEnergyModel.schema, (col, attr) in table
        if haskey(attr, "constraints") && haskey(attr["constraints"], "oneOf")
            valid_types = attr["constraints"]["oneOf"]
            valid_types_string =
                join([TulipaIO.FmtSQL.fmt_quote(s) for s in valid_types if !isnothing(s)], ", ")

            query_str = "SELECT $col FROM $table_name WHERE $col NOT IN ($valid_types_string)"
            # The query above alone does not catch NULL. So if NULLs are not in the list, improve the query
            if !(nothing in valid_types)
                query_str *= " OR $col IS NULL"
            end
            for row in DuckDB.query(connection, query_str)
                push!(
                    error_messages,
                    "Table '$table_name' has bad value for column '$col': '$(row[1])'",
                )
            end
        end
    end

    return error_messages
end

function _validate_schema_min_max_constraints!(error_messages, connection)
    for (table_name, table) in TulipaEnergyModel.schema, (col, attr) in table
        if !_check_if_table_exists(connection, table_name)
            continue
        end

        if !haskey(attr, "constraints")
            continue
        end
        constraints = attr["constraints"]
        has_minimum = haskey(constraints, "minimum")
        has_maximum = haskey(constraints, "maximum")

        if !(has_minimum || has_maximum)
            continue
        end

        col_type = get(attr, "type", "")
        if !(col_type in ("INTEGER", "DOUBLE"))
            continue
        end

        minimum = has_minimum ? constraints["minimum"] : nothing
        maximum = has_maximum ? constraints["maximum"] : nothing

        violation_conditions = String[]
        if has_minimum
            push!(violation_conditions, "$col < $minimum")
        end
        if has_maximum
            push!(violation_conditions, "$col > $maximum")
        end

        violation_clause = join(violation_conditions, " OR ")

        for row in DuckDB.query(
            connection,
            "SELECT $col FROM $table_name
            WHERE $col IS NOT NULL
                AND ($violation_clause)",
        )
            constraints_msg_parts = String[]
            if has_minimum
                push!(constraints_msg_parts, ">= $minimum")
            end
            if has_maximum
                push!(constraints_msg_parts, "<= $maximum")
            end
            constraints_msg = join(constraints_msg_parts, " and ")

            push!(
                error_messages,
                "Table '$table_name' has out-of-range value for column '$col': '$(row[1])' (expected $constraints_msg)",
            )
        end
    end

    return error_messages
end

function _validate_only_transport_flows_are_investable!(error_messages, connection)
    for row in DuckDB.query(
        connection,
        "SELECT flow.from_asset, flow.to_asset,
        FROM flow
        LEFT JOIN flow_milestone
            ON flow.from_asset = flow_milestone.from_asset
            AND flow.to_asset = flow_milestone.to_asset
        WHERE flow.is_transport = FALSE
            AND flow_milestone.investable
        ",
    )
        push!(
            error_messages,
            "Flow ('$(row.from_asset)', '$(row.to_asset)') is investable but is not a transport flow",
        )
    end

    return error_messages
end

function _validate_flow_both_table_does_not_contain_non_transport_flows!(error_messages, connection)
    # In principle, we should also check all transport flows are covered.
    # But that is tested elsewhere, i.e., in _validate_aggregated_vintage_method_data_consistency!()
    for row in DuckDB.query(
        connection,
        "SELECT flow_both.from_asset, flow_both.to_asset, flow_both.milestone_year, flow_both.commission_year
        FROM flow_both
        LEFT JOIN flow
            ON flow.from_asset = flow_both.from_asset
            AND flow.to_asset = flow_both.to_asset
        WHERE flow.is_transport = FALSE
        ",
    )
        push!(
            error_messages,
            "Unexpected (flow=('$(row.from_asset)', '$(row.to_asset)'), milestone_year=$(row.milestone_year), commission_year=$(row.commission_year)) in 'flow_both' because 'flow_both' should only contain transport flows.",
        )
    end

    return error_messages
end

function _validate_foreign_key!(
    error_messages,
    connection,
    table_name,
    column::Symbol,
    foreign_table_name,
    foreign_key::Symbol;
    allow_missing = true,
)
    query = "SELECT main.$column
        FROM $table_name AS main
        ANTI JOIN $foreign_table_name AS other
            ON main.$column = other.$foreign_key "

    if allow_missing
        query *= "WHERE main.$column IS NOT NULL"
    end

    for row in DuckDB.query(connection, query)
        push!(
            error_messages,
            "Table '$table_name' column '$column' has invalid value '$(row[1])'. Valid values should be among column '$foreign_key' of '$foreign_table_name'",
        )
    end

    return error_messages
end

function _validate_assets_in_investment_groups_are_investable!(error_messages, connection)
    query = """
    SELECT
        investment_group_asset_membership.group_name,
        investment_group_asset_membership.asset,
        investment_group_asset.milestone_year,
    FROM investment_group_asset_membership
    LEFT JOIN investment_group_asset
        ON investment_group_asset_membership.group_name = investment_group_asset.name
        AND investment_group_asset_membership.milestone_year = investment_group_asset.milestone_year
    LEFT JOIN asset_milestone
        ON investment_group_asset_membership.asset = asset_milestone.asset
        AND investment_group_asset.milestone_year = asset_milestone.milestone_year
    WHERE investment_group_asset.invest_method = 'use_only_investment_units' AND NOT asset_milestone.investable
    """
    for row in DuckDB.query(connection, query)
        push!(
            error_messages,
            "Asset '$(row.asset)' is in investment group '$(row.group_name)' for milestone_year '$(row.milestone_year)' but it is not 'asset_milestone.investable'",
        )
    end

    return error_messages
end

function _validate_investment_group_membership_group_and_year!(error_messages, connection)
    query = """
    SELECT
        membership.group_name,
        membership.milestone_year,
    FROM investment_group_asset_membership AS membership
    ANTI JOIN investment_group_asset AS groups
        ON membership.group_name = groups.name
        AND membership.milestone_year = groups.milestone_year
    WHERE membership.group_name IS NOT NULL
        AND membership.milestone_year IS NOT NULL
    """

    for row in DuckDB.query(connection, query)
        push!(
            error_messages,
            "Table 'investment_group_asset_membership' has invalid (group_name, milestone_year) = ('$(row.group_name)', $(row.milestone_year)). Valid pairs should exist in ('investment_group_asset'.name, 'investment_group_asset'.milestone_year)",
        )
    end

    return error_messages
end

function _validate_group_consistency!(error_messages, connection)
    # Check the values in the table `investment_group_asset_membership`:
    # - (`group_name`, `milestone_year`) comes from (`investment_group_asset.name`, `investment_group_asset.milestone_year`)
    # - `asset` comes from `asset.asset`
    _validate_investment_group_membership_group_and_year!(error_messages, connection)
    _validate_foreign_key!(
        error_messages,
        connection,
        "investment_group_asset_membership",
        :asset,
        "asset",
        :asset,
    )

    # Check that the groups created in `investment_group_asset` have at least one entry in `investment_group_asset_membership`
    for row in DuckDB.query(
        connection,
        "FROM (
            SELECT investment_group_asset.name, investment_group_asset.milestone_year, COUNT(investment_group_asset_membership.asset) AS count_group_members
            FROM investment_group_asset
            LEFT JOIN investment_group_asset_membership
                ON investment_group_asset.name = investment_group_asset_membership.group_name
                AND investment_group_asset.milestone_year = investment_group_asset_membership.milestone_year
            GROUP BY investment_group_asset.name, investment_group_asset.milestone_year
        ) WHERE count_group_members = 0",
    )
        push!(
            error_messages,
            "Group '$(row.name)' in 'investment_group_asset' for milestone_year '$(row.milestone_year)' has no members in 'investment_group_asset_membership'",
        )
    end

    _validate_assets_in_investment_groups_are_investable!(error_messages, connection)

    return error_messages
end

function _validate_stochastic_scenario_probabilities_sum_to_one!(
    error_messages,
    connection;
    tolerance = 1e-3,
)
    # Check if table is not empty
    row_count = count_rows_from(connection, "stochastic_scenario")
    if row_count == 0
        return error_messages
    end

    # Check if sum of probabilities is equal to 1
    total_probability = get_single_element_from_query_and_ensure_its_only_one(
        connection,
        "SELECT SUM(probability) as total_probability FROM stochastic_scenario",
    )::Float64
    if abs(total_probability - 1.0) > tolerance
        push!(
            error_messages,
            "Sum of probabilities in 'stochastic_scenario' table is $(total_probability), but should be approximately 1.0 (tolerance: $(tolerance))",
        )
    end

    return error_messages
end

function _validate_aggregated_vintage_method_data_consistency!(error_messages, connection)
    _validate_aggregated_vintage_method_has_only_matching_years!(error_messages, connection)
    _validate_aggregated_vintage_method_all_milestone_years_are_covered!(error_messages, connection)

    return error_messages
end

function _validate_aggregated_vintage_method_has_only_matching_years!(error_messages, connection)
    # Validate that the data should have milestone year = commission year
    # Error otherwise and point out the unmatched rows
    # - For assets
    for row in DuckDB.query(
        connection,
        "SELECT asset.asset, asset_both.milestone_year, asset_both.commission_year, asset.vintage_method
        FROM asset_both
        LEFT JOIN asset
            ON asset.asset = asset_both.asset
        WHERE asset_both.milestone_year != asset_both.commission_year
            AND asset.vintage_method = 'aggregated'
        ",
    )
        push!(
            error_messages,
            "Unexpected (asset='$(row.asset)', milestone_year=$(row.milestone_year), commission_year=$(row.commission_year)) in 'asset_both' for an asset='$(row.asset)' with vintage_method='$(row.vintage_method)'. For this vintage method, rows in 'asset_both' should have milestone_year=commission_year.",
        )
    end

    # - For flows
    for row in DuckDB.query(
        connection,
        "SELECT flow.from_asset, flow.to_asset, flow_both.milestone_year, flow_both.commission_year,
        FROM flow
        LEFT JOIN flow_both
            ON flow.is_transport
            AND flow.from_asset = flow_both.from_asset
            AND flow.to_asset = flow_both.to_asset
        WHERE flow_both.milestone_year != flow_both.commission_year
        ",
    )
        push!(
            error_messages,
            "Unexpected (from_asset='$(row.from_asset)', to_asset='$(row.to_asset)', milestone_year=$(row.milestone_year), commission_year=$(row.commission_year)) in 'flow_both' for an flow=('$(row.from_asset)', '$(row.to_asset)') with default vintage_method='aggregated'. For this vintage method, rows in 'flow_both' should have milestone_year=commission_year.",
        )
    end

    return error_messages
end

function _validate_aggregated_vintage_method_all_milestone_years_are_covered!(
    error_messages,
    connection,
)
    # Validate that the data contains all milestone years where milestone year = commission year
    # Error otherwise and point out the missing milestone years
    # - For assets
    for row in DuckDB.query(
        connection,
        "SELECT asset_milestone.asset, asset_milestone.milestone_year, asset.vintage_method
        FROM asset_milestone
        LEFT JOIN asset
            ON asset_milestone.asset = asset.asset
        LEFT JOIN asset_both
            ON asset_milestone.asset = asset_both.asset
            AND asset_milestone.milestone_year = asset_both.milestone_year
            AND asset_milestone.milestone_year = asset_both.commission_year
        WHERE asset_both.commission_year IS NULL
            AND asset.vintage_method = 'aggregated'
        ",
    )
        push!(
            error_messages,
            "Missing information in 'asset_both': Asset '$(row.asset)' has vintage_method='$(row.vintage_method)' but there is no row (asset='$(row.asset)', milestone_year=$(row.milestone_year), commission_year=$(row.milestone_year)). For this vintage method, rows in 'asset_both' should have milestone_year=commission_year.",
        )
    end

    # - For flows
    for row in DuckDB.query(
        connection,
        "SELECT flow_milestone.from_asset, flow_milestone.to_asset, flow_milestone.milestone_year
        FROM flow_milestone
        LEFT JOIN flow
            ON flow_milestone.from_asset = flow.from_asset
            AND flow_milestone.to_asset = flow.to_asset
        LEFT JOIN flow_both
            ON flow_milestone.from_asset = flow_both.from_asset
            AND flow_milestone.to_asset = flow_both.to_asset
            AND flow_milestone.milestone_year = flow_both.milestone_year
            AND flow_milestone.milestone_year = flow_both.commission_year
        WHERE flow_both.commission_year IS NULL
            AND flow.is_transport
        ",
    )
        push!(
            error_messages,
            "Missing information in 'flow_both': Flow ('$(row.from_asset)', '$(row.to_asset)') currently only has vintage_method='aggregated' but there is no row (from_asset='$(row.from_asset)', to_asset='$(row.to_asset)', milestone_year=$(row.milestone_year), commission_year=$(row.milestone_year)). For this vintage method, rows in 'flow_both' should have milestone_year=commission_year.",
        )
    end

    return error_messages
end

function _validate_no_legacy_investment_limit_columns!(error_messages, connection)
    for (table_name, column_name) in (
        ("asset_commission", "investment_limit"),
        ("asset_commission", "investment_limit_storage_energy"),
        ("flow_commission", "investment_limit"),
    )
        for _ in DuckDB.query(
            connection,
            "SELECT 1
            FROM duckdb_columns()
            WHERE table_name = '$table_name'
                AND column_name = '$column_name'",
        )
            push!(
                error_messages,
                "Legacy column '$column_name' found in '$table_name'. Run 'uv run --with duckdb python utils/scripts/migrate-investment-limits.py'.",
            )
        end
    end

    return error_messages
end

function _validate_investment_and_available_units_limits!(error_messages, connection)
    for (table_name, key_columns, min_column, max_column) in (
        (
            "asset_commission",
            ("asset", "commission_year"),
            "investment_min_limit",
            "investment_max_limit",
        ),
        (
            "asset_commission",
            ("asset", "commission_year"),
            "investment_min_limit_storage_energy",
            "investment_max_limit_storage_energy",
        ),
        (
            "flow_commission",
            ("from_asset", "to_asset", "commission_year"),
            "investment_min_limit",
            "investment_max_limit",
        ),
        (
            "asset_milestone",
            ("asset", "milestone_year"),
            "min_available_units",
            "max_available_units",
        ),
    )
        key_selection = join(key_columns, ", ")
        for row in DuckDB.query(
            connection,
            "SELECT
                $key_selection,
                $min_column,
                $max_column,
                COALESCE($min_column < 0, FALSE) AS min_is_negative,
                COALESCE($max_column < 0, FALSE) AS max_is_negative,
                COALESCE($min_column > $max_column, FALSE) AS min_is_greater_than_max
            FROM $table_name
            WHERE COALESCE($min_column < 0, FALSE)
                OR COALESCE($max_column < 0, FALSE)
                OR COALESCE($min_column > $max_column, FALSE)
            ORDER BY $key_selection",
        )
            key_values = join(["$key=$(row[Symbol(key)])" for key in key_columns], ", ")
            min_value = row[Symbol(min_column)]
            max_value = row[Symbol(max_column)]
            failure_reasons = String[]

            if row.min_is_negative
                push!(failure_reasons, "'$min_column' is negative")
            end
            if row.max_is_negative
                push!(failure_reasons, "'$max_column' is negative")
            end
            if row.min_is_greater_than_max
                push!(failure_reasons, "'$min_column' > '$max_column'")
            end

            push!(
                error_messages,
                "Invalid limits in '$table_name' for ($key_values): $min_column=$(repr(min_value)), $max_column=$(repr(max_value)); violations: $(join(failure_reasons, ", ")).",
            )
        end
    end

    _validate_integer_investment_limits!(error_messages, connection)
    _validate_positive_investment_min_limit_has_positive_capacity!(error_messages, connection)
    return error_messages
end

function _validate_positive_investment_min_limit_has_positive_capacity!(error_messages, connection)
    for (table_name, key_selection, min_column, capacity_column, join_clause, where_clause) in (
        (
            "asset_commission",
            "asset_commission.asset, asset_commission.commission_year",
            "investment_min_limit",
            "asset.capacity",
            "LEFT JOIN asset ON asset_commission.asset = asset.asset
            LEFT JOIN asset_milestone
                ON asset_commission.asset = asset_milestone.asset
                AND asset_commission.commission_year = asset_milestone.milestone_year",
            "asset_milestone.investable AND asset.type != 'consumer'",
        ),
        (
            "asset_commission",
            "asset_commission.asset, asset_commission.commission_year",
            "investment_min_limit_storage_energy",
            "asset.capacity_storage_energy",
            "LEFT JOIN asset ON asset_commission.asset = asset.asset
            LEFT JOIN asset_milestone
                ON asset_commission.asset = asset_milestone.asset
                AND asset_commission.commission_year = asset_milestone.milestone_year",
            "asset_milestone.investable
                AND asset.type = 'storage'
                AND asset.storage_method_energy = 'optimize_storage_capacity'
                AND asset.vintage_method = 'aggregated'",
        ),
        (
            "flow_commission",
            "flow_commission.from_asset, flow_commission.to_asset, flow_commission.commission_year",
            "investment_min_limit",
            "flow.capacity",
            "LEFT JOIN flow
                ON flow_commission.from_asset = flow.from_asset
                AND flow_commission.to_asset = flow.to_asset
            LEFT JOIN flow_milestone
                ON flow_commission.from_asset = flow_milestone.from_asset
                AND flow_commission.to_asset = flow_milestone.to_asset
                AND flow_commission.commission_year = flow_milestone.milestone_year",
            "flow_milestone.investable AND flow.is_transport",
        ),
    )
        for row in DuckDB.query(
            connection,
            "SELECT $key_selection, $min_column, $capacity_column AS capacity
            FROM $table_name
            $join_clause
            WHERE $where_clause
                AND $min_column > 0
                AND $capacity_column = 0",
        )
            key_values = join([row[index] for index in 1:(length(row)-2)], ", ")
            push!(
                error_messages,
                "Positive '$min_column' requires a capacity greater than zero for '$table_name' at ($key_values).",
            )
        end
    end

    return error_messages
end

function _validate_integer_investment_limits!(error_messages, connection)
    for (
        table_name,
        key_selection,
        min_column,
        max_column,
        capacity_column,
        join_clause,
        where_clause,
    ) in (
        (
            "asset_commission",
            "asset_commission.asset, asset_commission.commission_year",
            "investment_min_limit",
            "investment_max_limit",
            "asset.capacity",
            "LEFT JOIN asset ON asset_commission.asset = asset.asset
            LEFT JOIN asset_milestone
                ON asset_commission.asset = asset_milestone.asset
                AND asset_commission.commission_year = asset_milestone.milestone_year",
            "asset_milestone.investable
                AND asset.type != 'consumer'
                AND asset.investment_integer",
        ),
        (
            "asset_commission",
            "asset_commission.asset, asset_commission.commission_year",
            "investment_min_limit_storage_energy",
            "investment_max_limit_storage_energy",
            "asset.capacity_storage_energy",
            "LEFT JOIN asset ON asset_commission.asset = asset.asset
            LEFT JOIN asset_milestone
                ON asset_commission.asset = asset_milestone.asset
                AND asset_commission.commission_year = asset_milestone.milestone_year",
            "asset_milestone.investable
                AND asset.type = 'storage'
                AND asset.storage_method_energy = 'optimize_storage_capacity'
                AND asset.vintage_method = 'aggregated'
                AND asset.investment_integer_storage_energy",
        ),
        (
            "flow_commission",
            "flow_commission.from_asset, flow_commission.to_asset, flow_commission.commission_year",
            "investment_min_limit",
            "investment_max_limit",
            "flow.capacity",
            "LEFT JOIN flow
                ON flow_commission.from_asset = flow.from_asset
                AND flow_commission.to_asset = flow.to_asset
            LEFT JOIN flow_milestone
                ON flow_commission.from_asset = flow_milestone.from_asset
                AND flow_commission.to_asset = flow_milestone.to_asset
                AND flow_commission.commission_year = flow_milestone.milestone_year",
            "flow_milestone.investable
                AND flow.is_transport
                AND flow.investment_integer",
        ),
    )
        for row in DuckDB.query(
            connection,
            "SELECT $key_selection, $min_column, $max_column, $capacity_column AS capacity
            FROM $table_name
            $join_clause
            WHERE $where_clause
                AND $max_column IS NOT NULL
                AND $capacity_column > 0
                AND CEIL($min_column / $capacity_column) > FLOOR($max_column / $capacity_column)",
        )
            key_values = join([row[index] for index in 1:(length(row)-3)], ", ")
            push!(
                error_messages,
                "No integer investment units satisfy '$min_column' and '$max_column' for '$table_name' at ($key_values).",
            )
        end
    end

    return error_messages
end

function _validate_use_binary_storage_method_has_investment_max_limit!(error_messages, connection)
    for row in DuckDB.query(
        connection,
        "SELECT asset.asset, asset.use_binary_storage_method, asset_milestone.milestone_year, asset_commission.commission_year, asset_commission.investment_max_limit
        FROM asset_milestone
        LEFT JOIN asset_commission
            ON asset_milestone.asset = asset_commission.asset
            AND asset_milestone.milestone_year = asset_commission.commission_year
        LEFT JOIN asset
            ON asset_milestone.asset = asset.asset
        WHERE asset.type = 'storage'
            AND asset_milestone.investable
            AND asset.use_binary_storage_method IS NOT NULL
            AND (
                asset_commission.investment_max_limit IS NULL
                OR asset_commission.investment_max_limit <= 0
            )
        ",
    )
        push!(
            error_messages,
            "Incorrect investment_max_limit = $(row.investment_max_limit) for investable storage asset '$(row.asset)' with use_binary_storage_method = '$(row.use_binary_storage_method)' for milestone_year $(row.milestone_year). The investment_max_limit at commission_year $(row.commission_year) should be greater than 0 in 'asset_commission'.",
        )
    end

    return error_messages
end

function _validate_demand_response!(error_messages, connection)
    # Demand response is only allowed on consumer assets.
    for row in DuckDB.query(
        connection,
        "SELECT asset.asset, asset.type, asset.demand_response_method
        FROM asset
        WHERE asset.demand_response_method != 'none'
            AND asset.type != 'consumer'
        ",
    )
        push!(
            error_messages,
            "Asset '$(row.asset)' has demand_response_method = '$(row.demand_response_method)' but type = '$(row.type)'. Demand response is only allowed on 'consumer' assets.",
        )
    end

    # For demand-response-enabled assets, validate the numeric parameters.
    for row in DuckDB.query(
        connection,
        "SELECT asset_milestone.asset, asset_milestone.milestone_year,
            asset_milestone.dr_max_shift_fraction, asset_milestone.dr_window_blocks,
            asset_milestone.dr_shifting_cost,
            asset.demand_response_method,
            asset_milestone.dr_saturation_up_fraction,
            asset_milestone.dr_saturation_down_fraction
        FROM asset_milestone
        LEFT JOIN asset
            ON asset_milestone.asset = asset.asset
        WHERE asset.demand_response_method != 'none'
        ",
    )
        if row.dr_max_shift_fraction < 0 || row.dr_max_shift_fraction > 1
            push!(
                error_messages,
                "Incorrect dr_max_shift_fraction = $(row.dr_max_shift_fraction) for demand response asset '$(row.asset)' for milestone_year $(row.milestone_year) in 'asset_milestone'. It should be between 0 and 1.",
            )
        end
        if row.dr_window_blocks < 1
            push!(
                error_messages,
                "Incorrect dr_window_blocks = $(row.dr_window_blocks) for demand response asset '$(row.asset)' for milestone_year $(row.milestone_year) in 'asset_milestone'. It should be greater than or equal to 1.",
            )
        end
        if row.dr_shifting_cost < 0
            push!(
                error_messages,
                "Incorrect dr_shifting_cost = $(row.dr_shifting_cost) for demand response asset '$(row.asset)' for milestone_year $(row.milestone_year) in 'asset_milestone'. It should be greater than or equal to 0.",
            )
        end
        if row.demand_response_method == "saturation"
            for (parameter, value) in (
                ("dr_saturation_up_fraction", row.dr_saturation_up_fraction),
                ("dr_saturation_down_fraction", row.dr_saturation_down_fraction),
            )
                if ismissing(value)
                    push!(
                        error_messages,
                        "Missing $parameter for demand response asset '$(row.asset)' for milestone_year $(row.milestone_year). Both saturation fractions are required when demand_response_method = 'saturation'.",
                    )
                elseif value < 0 || value > 1
                    push!(
                        error_messages,
                        "Incorrect $parameter = $value for demand response asset '$(row.asset)' for milestone_year $(row.milestone_year). It should be between 0 and 1.",
                    )
                elseif value > row.dr_max_shift_fraction / 2
                    push!(
                        error_messages,
                        "Incorrect $parameter = $value for demand response asset '$(row.asset)' for milestone_year $(row.milestone_year). It cannot exceed half of dr_max_shift_fraction = $(row.dr_max_shift_fraction / 2), because recovery limits the normalized cumulative shift to at most half the per-block shift fraction.",
                    )
                end
            end
        end
    end

    return error_messages
end

function _validate_dc_opf_data!(error_messages, connection)
    _validate_reactance_must_be_greater_than_zero!(error_messages, connection)
    _validate_dc_opf_only_apply_to_non_investable_transport_flows!(error_messages, connection)

    return error_messages
end

function _validate_reactance_must_be_greater_than_zero!(error_messages, connection)
    for row in DuckDB.query(
        connection,
        "SELECT flow_milestone.from_asset, flow_milestone.to_asset, flow_milestone.milestone_year, flow_milestone.reactance
        FROM flow_milestone
        WHERE flow_milestone.reactance <= 0
        ",
    )
        push!(
            error_messages,
            "Incorrect reactance = $(row.reactance) for flow ('$(row.from_asset)', '$(row.to_asset)') for milestone_year $(row.milestone_year) in 'flow_milestone'. The reactance should be greater than 0.",
        )
    end

    return error_messages
end

function _validate_dc_opf_only_apply_to_non_investable_transport_flows!(error_messages, connection)
    for row in DuckDB.query(
        connection,
        "SELECT flow_milestone.from_asset, flow_milestone.to_asset, flow_milestone.milestone_year
        FROM flow_milestone
        LEFT JOIN flow
            ON flow_milestone.from_asset = flow.from_asset
            AND flow_milestone.to_asset = flow.to_asset
        WHERE flow_milestone.dc_opf
            AND (NOT flow.is_transport OR flow_milestone.investable)
        ",
    )
        push!(
            error_messages,
            "Incorrect use of dc-opf method for flow ('$(row.from_asset)', '$(row.to_asset)') for milestone_year $(row.milestone_year) in 'flow_milestone'. This method can only be applied to non-investable transport flows.",
        )
    end

    return error_messages
end

function _validate_consumer_uses_aggregated_vintage_method!(error_messages, connection)
    for row in DuckDB.query(
        connection,
        "SELECT asset.asset, asset.vintage_method, asset.type
        FROM asset
        WHERE asset.vintage_method != 'aggregated'
            AND asset.type in ('consumer')
        ",
    )
        push!(
            error_messages,
            "Incorrect use of vintage method '$(row.vintage_method)' for asset '$(row.asset)' of type '$(row.type)'. Consumer assets can only have 'aggregated' vintage method.",
        )
    end

    return error_messages
end

function _validate_maximum_up_time_not_less_than_minimum_up_time!(error_messages, connection)
    for row in DuckDB.query(
        connection,
        "SELECT asset.asset, asset.maximum_up_time, asset.minimum_up_time
        FROM asset
        WHERE asset.maximum_up_time IS NOT NULL
            AND asset.maximum_up_time < asset.minimum_up_time
        ORDER BY asset.asset
        ",
    )
        push!(
            error_messages,
            "Incorrect maximum_up_time = $(row.maximum_up_time) for asset '$(row.asset)' in 'asset'. The maximum_up_time should be greater than or equal to minimum_up_time = $(row.minimum_up_time).",
        )
    end

    return error_messages
end

function _validate_unit_commitment_initial_state!(error_messages, connection)
    # The initial state columns only make sense for assets with unit commitment
    for row in DuckDB.query(
        connection,
        "SELECT asset_milestone.asset, asset_milestone.milestone_year
        FROM asset_milestone
        LEFT JOIN asset
            ON asset_milestone.asset = asset.asset
        WHERE asset.unit_commitment = 'none'
            AND (
                asset_milestone.initial_units_on IS NOT NULL
                OR asset_milestone.initial_units_on_duration IS NOT NULL
                OR asset_milestone.initial_units_off_duration IS NOT NULL
                OR asset_milestone.initial_output_flow IS NOT NULL
            )
        ORDER BY asset_milestone.asset, asset_milestone.milestone_year
        ",
    )
        push!(
            error_messages,
            "Unexpected unit commitment initial state for asset '$(row.asset)' and milestone_year $(row.milestone_year) in 'asset_milestone'. The columns 'initial_units_on', 'initial_units_on_duration', 'initial_units_off_duration', and 'initial_output_flow' can only be used for assets with unit_commitment different from 'none'.",
        )
    end

    # The durations are only used by the minimum/maximum up/down time constraints
    for row in DuckDB.query(
        connection,
        "SELECT asset_milestone.asset, asset_milestone.milestone_year, asset.unit_commitment
        FROM asset_milestone
        LEFT JOIN asset
            ON asset_milestone.asset = asset.asset
        WHERE asset.unit_commitment = 'basic'
            AND (
                asset_milestone.initial_units_on_duration IS NOT NULL
                OR asset_milestone.initial_units_off_duration IS NOT NULL
            )
        ORDER BY asset_milestone.asset, asset_milestone.milestone_year
        ",
    )
        push!(
            error_messages,
            "Unexpected 'initial_units_on_duration' or 'initial_units_off_duration' for asset '$(row.asset)' and milestone_year $(row.milestone_year) in 'asset_milestone'. These columns can only be used for assets with unit_commitment = '3var', but the asset has unit_commitment = '$(row.unit_commitment)'.",
        )
    end

    # Durations and initial output flow are defined with respect to the initial units on
    for row in DuckDB.query(
        connection,
        "SELECT asset_milestone.asset, asset_milestone.milestone_year
        FROM asset_milestone
        LEFT JOIN asset
            ON asset_milestone.asset = asset.asset
        WHERE asset.unit_commitment != 'none'
            AND asset_milestone.initial_units_on IS NULL
            AND (
                asset_milestone.initial_units_on_duration IS NOT NULL
                OR asset_milestone.initial_units_off_duration IS NOT NULL
                OR asset_milestone.initial_output_flow IS NOT NULL
            )
        ORDER BY asset_milestone.asset, asset_milestone.milestone_year
        ",
    )
        push!(
            error_messages,
            "Missing 'initial_units_on' for asset '$(row.asset)' and milestone_year $(row.milestone_year) in 'asset_milestone'. The columns 'initial_units_on_duration', 'initial_units_off_duration', and 'initial_output_flow' require 'initial_units_on'.",
        )
    end

    for row in DuckDB.query(
        connection,
        "SELECT asset_milestone.asset, asset_milestone.milestone_year, asset_milestone.initial_units_on
        FROM asset_milestone
        LEFT JOIN asset
            ON asset_milestone.asset = asset.asset
        WHERE asset.unit_commitment != 'none'
            AND asset.unit_commitment_integer
            AND asset_milestone.initial_units_on != ROUND(asset_milestone.initial_units_on)
        ORDER BY asset_milestone.asset, asset_milestone.milestone_year
        ",
    )
        push!(
            error_messages,
            "Incorrect initial_units_on = $(row.initial_units_on) for asset '$(row.asset)' and milestone_year $(row.milestone_year) in 'asset_milestone'. The initial_units_on should be an integer because unit_commitment_integer = true.",
        )
    end

    # Investable assets can have more units than the initial ones, so the check is only for
    # non-investable assets
    for row in DuckDB.query(
        connection,
        "WITH initial_units AS (
            SELECT asset, milestone_year, SUM(initial_units) AS initial_units
            FROM asset_both
            GROUP BY asset, milestone_year
        )
        SELECT asset_milestone.asset, asset_milestone.milestone_year,
            asset_milestone.initial_units_on, initial_units.initial_units
        FROM asset_milestone
        LEFT JOIN asset
            ON asset_milestone.asset = asset.asset
        LEFT JOIN initial_units
            ON asset_milestone.asset = initial_units.asset
            AND asset_milestone.milestone_year = initial_units.milestone_year
        WHERE asset.unit_commitment != 'none'
            AND NOT asset_milestone.investable
            AND asset_milestone.initial_units_on > COALESCE(initial_units.initial_units, 0)
        ORDER BY asset_milestone.asset, asset_milestone.milestone_year
        ",
    )
        push!(
            error_messages,
            "Incorrect initial_units_on = $(row.initial_units_on) for asset '$(row.asset)' and milestone_year $(row.milestone_year) in 'asset_milestone'. The initial_units_on should be less than or equal to the initial units = $(coalesce(row.initial_units, 0.0)) of the non-investable asset.",
        )
    end

    for row in DuckDB.query(
        connection,
        "SELECT asset_milestone.asset, asset_milestone.milestone_year,
            asset_milestone.initial_output_flow,
            asset.min_operating_point * asset.capacity * asset_milestone.initial_units_on AS lower_limit,
            asset.capacity * asset_milestone.initial_units_on AS upper_limit
        FROM asset_milestone
        LEFT JOIN asset
            ON asset_milestone.asset = asset.asset
        WHERE asset.unit_commitment != 'none'
            AND asset_milestone.initial_output_flow NOT BETWEEN
                asset.min_operating_point * asset.capacity * asset_milestone.initial_units_on
                AND asset.capacity * asset_milestone.initial_units_on
        ORDER BY asset_milestone.asset, asset_milestone.milestone_year
        ",
    )
        push!(
            error_messages,
            "Incorrect initial_output_flow = $(row.initial_output_flow) for asset '$(row.asset)' and milestone_year $(row.milestone_year) in 'asset_milestone'. The initial_output_flow should be between min_operating_point * capacity * initial_units_on = $(row.lower_limit) and capacity * initial_units_on = $(row.upper_limit).",
        )
    end

    return error_messages
end

function _validate_asset_commission_and_asset_both_consistency!(error_messages, connection)
    for row in DuckDB.query(
        connection,
        "SELECT asset_both.asset, asset_both.milestone_year, asset_both.commission_year
        FROM asset_both
        LEFT JOIN asset_commission
            ON asset_both.asset = asset_commission.asset
            AND asset_both.commission_year = asset_commission.commission_year
        WHERE asset_commission.commission_year IS NULL
        ",
    )
        push!(
            error_messages,
            "Missing commission_year = $(row.commission_year) for asset '$(row.asset)' in 'asset_commission' given (asset '$(row.asset)', milestone_year = $(row.milestone_year), commission_year = $(row.commission_year)) in 'asset_both'. The commission_year should match the one in 'asset_both'.",
        )
    end

    for row in DuckDB.query(
        connection,
        "SELECT asset_commission.asset, asset_commission.commission_year
        FROM asset_commission
        LEFT JOIN asset_both
            ON asset_commission.asset = asset_both.asset
            AND asset_commission.commission_year = asset_both.commission_year
        WHERE asset_both.commission_year IS NULL
        ",
    )
        push!(
            error_messages,
            "Unexpected commission_year = $(row.commission_year) for asset '$(row.asset)' in 'asset_commission'. The commission_year should match the one in 'asset_both'.",
        )
    end

    return error_messages
end

function _validate_flow_commission_and_asset_both_consistency!(error_messages, connection)
    for row in DuckDB.query(
        connection,
        "SELECT asset_both.asset, asset_both.milestone_year, asset_both.commission_year
        FROM asset_both
        LEFT JOIN flow_commission
            ON asset_both.asset = flow_commission.from_asset
            AND asset_both.commission_year = flow_commission.commission_year
        LEFT JOIN asset
            ON asset_both.asset = asset.asset
        WHERE asset.vintage_method = 'compact_efficiencies'
            AND flow_commission.commission_year IS NULL
        ",
    )
        push!(
            error_messages,
            "Missing commission_year = $(row.commission_year) for the outgoing flow of asset '$(row.asset)' in 'flow_commission' given (asset '$(row.asset)', milestone_year = $(row.milestone_year), commission_year = $(row.commission_year)) in 'asset_both'. The commission_year should match the one in 'asset_both'.",
        )
    end

    for row in DuckDB.query(
        connection,
        "SELECT flow_commission.from_asset, flow_commission.commission_year
        FROM flow_commission
        LEFT JOIN asset_both
            ON flow_commission.from_asset = asset_both.asset
            AND flow_commission.commission_year = asset_both.commission_year
        LEFT JOIN asset
            ON flow_commission.from_asset = asset.asset
        WHERE asset.vintage_method = 'compact_efficiencies'
            AND asset_both.commission_year IS NULL
        ",
    )
        push!(
            error_messages,
            "Unexpected commission_year = $(row.commission_year) for the outgoing flow of asset '$(row.from_asset)' in 'flow_commission'. The commission_year should match the one in 'asset_both'.",
        )
    end

    return error_messages
end

function _validate_bid_related_data!(error_messages, connection)
    #= Testing strategy:
    # - For a given `asset`, there are necessary and sufficient conditions that
    #   imply that this asset represents a bid.
    # - We loop over each sufficient condition and get all assets that satisfy that condition
    # - For each of these assets, we verify the necessary conditions.
    =#

    """
        get_bid_data(connection)

    Gets all relevant data related to an asset in dictionary format. Used to
    verify the necessary conditions for a bid to be defined correctly:

    - asset.type = 'consumer'
    - asset.unit_commitment = 'basic'
    - asset.unit_commitment_integer = true
    - asset.consumer_balance_sense = '=='
    - asset.capacity = 1.0
    - asset_both.initial_units = 1.0
    - assets_rep_periods_partitions.specification = 'uniform' and partition = num_timesteps of rep_period
    - assets_profiles.type = 'demand' (i.e., there is a 'demand' profile for this asset)
    - there is a loop flow.from_asset = flow.to_asset = asset.asset (i.e., the asset has a loop) (by itself is already prohibitive)
    - there is a flow from some consumer to this asset, with operational_cost < 0
    - there is a single rep_period
    - there is a single milestone_year
    """
    function get_bid_data(connection)
        has_demand_profile_str = "false"

        if _check_if_table_exists(connection, "assets_profiles")
            has_demand_profile_str = """
            EXISTS (
                FROM assets_profiles
                WHERE assets_profiles.asset = asset.asset
                    AND assets_profiles.profile_type = 'demand'
            )"""
        end

        has_wrong_asset_partition_str = "true" # partition needs to be defined because default is hourly
        if _check_if_table_exists(connection, "assets_rep_periods_partitions")
            has_wrong_asset_partition_str = """
            EXISTS (
                FROM assets_rep_periods_partitions AS partitions
                LEFT JOIN rep_periods_data AS rpdata
                    ON partitions.milestone_year = rpdata.milestone_year AND partitions.rep_period = rpdata.rep_period
                WHERE partitions.asset = asset.asset
                    AND (
                        partitions.specification != 'uniform'
                        OR partitions.partition != rpdata.num_timesteps
                    )
            )"""
        end

        query = """
        SELECT
            asset.asset,
            asset.type,
            asset.unit_commitment,
            asset.unit_commitment_integer,
            asset.consumer_balance_sense,
            asset.capacity,
            asset_both.initial_units,
            EXISTS (
                FROM flow
                WHERE flow.from_asset = asset.asset
                    AND flow.to_asset = asset.asset
            ) AS has_loop,
            flow_milestone.from_asset as bid_manager,
            flow_milestone.operational_cost,
            $has_demand_profile_str AS has_demand_profile,
            $has_wrong_asset_partition_str AS has_wrong_asset_partition,
        FROM asset
        LEFT JOIN asset_both
            ON asset.asset = asset_both.asset
        LEFT JOIN flow_milestone
            ON flow_milestone.to_asset = asset.asset
            AND flow_milestone.operational_cost < 0
        """

        return Dict(row.asset => row for row in DuckDB.query(connection, query))
    end

    """
        get_consumers_with_unit_commitment(connection)

    Gets the assets that satisfy the first sufficient condition that implies
    that this asset represents a bid: It has asset.type = 'consumer' and
    asset.unit_commitment is 'basic'.
    """
    function get_consumers_with_unit_commitment(connection)
        return Dict(
            row.asset => row for row in DuckDB.query(
                connection,
                """
                SELECT
                    asset, type, unit_commitment, consumer_balance_sense, capacity
                FROM asset
                WHERE asset.type = 'consumer' AND unit_commitment = 'basic'
                """,
            )
        )
    end

    """
        get_assets_with_loop_flows(connection)

    Gets the assets that satisfy the second sufficient condition that implies
    that this asset represents a bid: It has a loop flow.
    """
    function get_assets_with_loop_flows(connection)
        return Dict(
            row.from_asset => row for row in DuckDB.query(
                connection,
                """
                SELECT
                    from_asset, to_asset,
                FROM flow
                WHERE from_asset = to_asset
                """,
            )
        )
    end

    """
        get_assets_with_negative_operational_cost(connection)

    Gets the assets that satisfy the third sufficient condition that implies
    that this asset represents a bid: It has an incoming flow with negative
    operational_cost.
    """
    function get_assets_with_negative_operational_cost(connection)
        return Dict(
            row.to_asset => row for row in DuckDB.query(
                connection,
                """
                SELECT
                    from_asset, to_asset, operational_cost
                FROM flow_milestone
                WHERE operational_cost < 0
                """,
            )
        )
    end

    consumers_with_unit_commitment = get_consumers_with_unit_commitment(connection)
    assets_with_loop_flows = get_assets_with_loop_flows(connection)
    assets_with_negative_operational_cost = get_assets_with_negative_operational_cost(connection)

    if length(consumers_with_unit_commitment) == 0 &&
       length(assets_with_loop_flows) == 0 &&
       length(assets_with_negative_operational_cost) == 0
        return error_messages
    end

    bid_data = get_bid_data(connection)
    num_years = only(
        only(
            DuckDB.query(connection, "SELECT COUNT(DISTINCT milestone_year) FROM rep_periods_data"),
        ),
    )
    num_rep_periods = only(
        only(DuckDB.query(connection, "SELECT COUNT(DISTINCT rep_period) FROM rep_periods_data")),
    )

    for (justification, condition_dict) in (
        ("consumer with unit commitment", consumers_with_unit_commitment),
        ("a loop flow", assets_with_loop_flows),
        ("an incoming flow with negative operational_cost", assets_with_negative_operational_cost),
    )
        if length(condition_dict) > 0
            if num_years != 1
                push!(
                    error_messages,
                    "Problem is assumed to have bids because at least 1 asset has $justification, so it should have only 1 milestone_year, but found $num_years",
                )
            end
            if num_rep_periods != 1
                push!(
                    error_messages,
                    "Problem is assumed to have bids because at least 1 asset has $justification, so it should have only 1 representative period, but found $num_rep_periods",
                )
            end
        end
        for asset in keys(condition_dict)
            prefix_msg = "Asset '$asset' is a bid because it has $justification, so it should"
            _,
            type,
            unit_commitment,
            unit_commitment_integer,
            consumer_balance_sense,
            capacity,
            initial_units,
            has_loop,
            _,
            operational_cost,
            has_demand_profile,
            has_wrong_asset_partition = bid_data[asset]

            if !(type == "consumer" && unit_commitment == "basic")
                push!(
                    error_messages,
                    "$prefix_msg have asset.type = 'consumer' and asset.unit_commitment = 'basic'",
                )
            end
            if !unit_commitment_integer
                push!(error_messages, "$prefix_msg have asset.unit_commitment_integer = true")
            end
            if consumer_balance_sense != "=="
                push!(
                    error_messages,
                    "$prefix_msg have asset.consumer_balance_sense = \"==\", but found \"$consumer_balance_sense\"",
                )
            end
            if capacity != 1.0
                push!(error_messages, "$prefix_msg have asset.capacity = 1.0, but found $capacity")
            end
            if initial_units != 1.0
                push!(
                    error_messages,
                    "$prefix_msg have asset_both.initial_units = 1.0, but found $initial_units",
                )
            end
            if !has_loop
                push!(error_messages, "$prefix_msg have a loop flow, but found none")
            end
            if ismissing(operational_cost)
                push!(
                    error_messages,
                    "$prefix_msg to have an incoming flow with negative operational_cost, but found none",
                )
            end
            if !has_demand_profile
                push!(
                    error_messages,
                    "$prefix_msg have a profile in assets_profiles with profile_type = 'demand', but found none",
                )
            end
            if has_wrong_asset_partition
                push!(
                    error_messages,
                    "$prefix_msg has wrong asset partition. It should be uniform and equal to num_timesteps for all representative periods",
                )
            end
        end
    end

    return error_messages
end

function _validate_commodity_price_consistency!(error_messages, connection)
    if !_check_if_table_exists(connection, "flows_profiles")
        return error_messages
    end
    # All flows associated with a 'commodity_price' profile
    for row in DuckDB.query(
        connection,
        """
        SELECT
            flow_milestone.from_asset,
            flow_milestone.to_asset,
            flows_profiles.profile_type,
            flow_milestone.commodity_price,
        FROM flows_profiles
        LEFT JOIN flow_milestone
            ON flow_milestone.from_asset = flows_profiles.from_asset
            AND flow_milestone.to_asset = flows_profiles.to_asset
        WHERE
            flows_profiles.profile_type = 'commodity_price'
            AND flow_milestone.commodity_price <= 0
        """,
    )
        from, to, commodity_price = row.from_asset, row.to_asset, row.commodity_price
        push!(
            error_messages,
            "Flow ($from, $to) is associated with a 'commodity_price' profile, so it should have flow_milestone.commodity_price > 0, but we found $commodity_price",
        )
    end

    return error_messages
end

function _validate_investable_and_asset_both_consistency!(error_messages, connection)
    for row in DuckDB.query(
        connection,
        "SELECT asset_milestone.asset, asset_milestone.milestone_year
        FROM asset_milestone
        LEFT JOIN asset_both
            ON asset_milestone.asset = asset_both.asset
            AND asset_milestone.milestone_year = asset_both.milestone_year
            AND asset_milestone.milestone_year = asset_both.commission_year
        WHERE asset_milestone.investable
            AND asset_both.commission_year IS NULL
        ",
    )
        push!(
            error_messages,
            "Investable asset '$(row.asset)' with milestone_year=$(row.milestone_year) in 'asset_milestone' does not have a corresponding entry (asset='$(row.asset)', milestone_year=$(row.milestone_year), commission_year=$(row.milestone_year)) in 'asset_both'.",
        )
    end

    return error_messages
end

function _validate_model_parameters_has_exactly_one_row!(error_messages, connection)
    row_count = count_rows_from(connection, "model_parameters")
    if row_count != 1
        push!(error_messages, "Table 'model_parameters' must have exactly one row")
    end
    return error_messages
end

function _validate_model_parameters_discount_year!(error_messages, connection)
    discount_year = get_single_element_from_query_and_ensure_its_only_one(
        connection,
        "SELECT discount_year FROM model_parameters",
    )
    if ismissing(discount_year)
        push!(
            error_messages,
            "The 'discount_year' in 'model_parameters' is required but missing. Provide a value, or call populate_with_defaults!.",
        )
        return error_messages
    end
    min_milestone_year = get_single_element_from_query_and_ensure_its_only_one(
        connection,
        "SELECT MIN(milestone_year) AS min_milestone_year FROM rep_periods_data",
    )
    if discount_year > min_milestone_year
        push!(
            error_messages,
            "The 'discount_year' ($discount_year) in 'model_parameters' must be less than or equal to the earliest milestone year ($min_milestone_year).",
        )
    end
    return error_messages
end
