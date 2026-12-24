@testitem "Test DataValidationException print" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    # Mostly to appease codecov
    error_msg = "DataValidationException: The following issues were found in the data:\n- example"
    @test_throws error_msg throw(TEM.DataValidationException(["example"]))
end

@testitem "Test having all tables and columns - missing table" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    for table in TulipaEnergyModel.tables_allowed_to_be_missing
        TEM._create_empty_unless_exists(connection, table)
    end
    TEM._create_empty_unless_exists(connection, "model_parameters")

    DuckDB.query(connection, "DROP TABLE asset")
    @test TEM._validate_has_all_tables_and_columns!(String[], connection) ==
          ["Table 'asset' expected but not found"]
end

@testitem "Test having all tables and columns - missing column" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    for table in TulipaEnergyModel.tables_allowed_to_be_missing
        TEM._create_empty_unless_exists(connection, table)
    end
    TEM._create_empty_unless_exists(connection, "model_parameters")

    DuckDB.query(connection, "ALTER TABLE asset DROP COLUMN type")
    @test TEM._validate_has_all_tables_and_columns!(String[], connection) ==
          ["Column 'type' is missing from table 'asset'"]
end

@testitem "Test duplicate rows - using fake data" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    bad_data = DataFrame(
        :asset => ["ccgt", "demand", "wind", "ccgt", "demand"],
        :year => [2030, 2030, 2030, 2050, 2050],
        :value => [5.0, 10.0, 15.0, 7.0, 12.0],
    )
    connection = DBInterface.connect(DuckDB.DB)
    DuckDB.register_data_frame(connection, bad_data, "bad_data")
    @test TEM._validate_no_duplicate_rows!(String[], connection, "bad_data", [:asset, :year]) == []
    @test TEM._validate_no_duplicate_rows!(String[], connection, "bad_data", [:asset]) |> sort == [
        "Table bad_data has duplicate entries for (asset=ccgt)",
        "Table bad_data has duplicate entries for (asset=demand)",
    ]
end

@testitem "Test duplicate rows - duplicating rows of Tiny data" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    # Duplicating rows in these specific tables
    for table in ("asset", "asset_both")
        DuckDB.query(connection, "INSERT INTO $table (FROM $table ORDER BY RANDOM() LIMIT 1)")
    end
    @test_throws TEM.DataValidationException TEM.create_internal_tables!(connection)
    error_messages = TEM._validate_no_duplicate_rows!(String[], connection)
    @test length(error_messages) == 2
    # These tests assume an order in the validation of the tables
    @test occursin("Table asset has duplicate entries", error_messages[1])
    @test occursin("Table asset_both has duplicate entries", error_messages[2])
end

@testitem "Test schema oneOf constraints - bad asset type" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    # Change the table to force an error
    DuckDB.query(connection, "UPDATE asset SET type = 'badtype' WHERE asset = 'ccgt'")
    @test_throws TEM.DataValidationException TEM.create_internal_tables!(connection)
    error_messages = TEM._validate_schema_one_of_constraints!(String[], connection)
    @test error_messages == ["Table 'asset' has bad value for column 'type': 'badtype'"]
end

@testitem "Test schema oneOf constraints - bad storage-level bounds" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        "UPDATE asset SET inter_period_storage_level_bounds = 'bad_bounds' WHERE asset = 'ccgt'",
    )

    @test_throws TEM.DataValidationException TEM.create_internal_tables!(connection)
    error_messages = TEM._validate_schema_one_of_constraints!(String[], connection)
    @test error_messages == [
        "Table 'asset' has bad value for column 'inter_period_storage_level_bounds': 'bad_bounds'",
    ]
end

@testitem "Test schema numeric constraints - minimum" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(connection, "UPDATE asset SET capacity = -1 WHERE asset = 'ccgt'")

    error_messages = TEM._validate_schema_min_max_constraints!(String[], connection)
    @test length(error_messages) == 1
    @test occursin(
        "Table 'asset' has out-of-range value for column 'capacity'",
        only(error_messages),
    )
    @test occursin("expected >= 0", only(error_messages))
end

@testitem "Test schema numeric constraints - maximum" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _storage_fixture()
    DuckDB.query(
        connection,
        "UPDATE asset_milestone SET initial_storage_level = 1.1 WHERE asset = 'phs'",
    )

    error_messages = TEM._validate_schema_min_max_constraints!(String[], connection)
    @test length(error_messages) == 1
    @test occursin(
        "Table 'asset_milestone' has out-of-range value for column 'initial_storage_level'",
        only(error_messages),
    )
    @test occursin("expected >= 0 and <= 1", only(error_messages))
end

@testitem "Test schema oneOf constraints - bad consumer balance sense" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    # Change the table to force an error
    DuckDB.query(
        connection,
        "UPDATE asset SET consumer_balance_sense = '<>' WHERE asset = 'demand'",
    )
    @test_throws TEM.DataValidationException TEM.create_internal_tables!(connection)
    error_messages = TEM._validate_schema_one_of_constraints!(String[], connection)
    @test error_messages ==
          ["Table 'asset' has bad value for column 'consumer_balance_sense': '<>'"]
end

@testitem "Test schema oneOf constraints - bad unit commitment method" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    # Change the table to force an error
    DuckDB.query(connection, "UPDATE asset SET unit_commitment = 'bad' WHERE asset = 'demand'")
    @test_throws TEM.DataValidationException TEM.create_internal_tables!(connection)
    error_messages = TEM._validate_schema_one_of_constraints!(String[], connection)
    @test error_messages == ["Table 'asset' has bad value for column 'unit_commitment': 'bad'"]
end

@testitem "Test schema oneOf constraints - bad specification" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(@__DIR__, "inputs", "Norse"))
    # Change the table to force an error
    DuckDB.query(
        connection,
        "UPDATE flows_rep_periods_partitions
        SET specification = 'bad'
        WHERE from_asset = 'Asgard_Solar'
            AND to_asset = 'Asgard_Battery'
            AND milestone_year = 2030
            AND rep_period = 1",
    )
    @test_throws TEM.DataValidationException TEM.create_internal_tables!(connection)
    error_messages = TEM._validate_schema_one_of_constraints!(String[], connection)
    @test error_messages ==
          ["Table 'flows_rep_periods_partitions' has bad value for column 'specification': 'bad'"]
end

@testitem "Test schema oneOf constraints - bad investment group method" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(@__DIR__, "inputs", "Norse"))
    DuckDB.query(
        connection,
        "UPDATE investment_group_asset SET invest_method = 'true' WHERE name = 'ccgt_min'",
    )
    @test_throws TEM.DataValidationException TEM.create_internal_tables!(connection)
    error_messages = TEM._validate_schema_one_of_constraints!(String[], connection)
    @test error_messages ==
          ["Table 'investment_group_asset' has bad value for column 'invest_method': 'true'"]
end

@testitem "Test only transport flows can be investable - using fake data" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    # Create all four combinations of is_transport and investable
    flow = DataFrame(
        :from_asset => ["A1", "A2", "A3", "A4"],
        :to_asset => ["B", "B", "B", "B"],
        :is_transport => [false, false, true, true],
    )
    flow_milestone = DataFrame(
        :from_asset => ["A1", "A2", "A3", "A4"],
        :to_asset => ["B", "B", "B", "B"],
        :investable => [true, false, true, false],
    )
    connection = DBInterface.connect(DuckDB.DB)
    DuckDB.register_data_frame(connection, flow, "flow")
    DuckDB.register_data_frame(connection, flow_milestone, "flow_milestone")

    error_messages = TEM._validate_only_transport_flows_are_investable!(String[], connection)
    @test error_messages == ["Flow ('A1', 'B') is investable but is not a transport flow"]
end

@testitem "Test only transport flows can be investable - using Tiny data" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    # Create all four combinations of is_transport and investable
    # First set ccgt and ocgt to transport = TRUE
    DuckDB.query(
        connection,
        "UPDATE flow SET is_transport = TRUE WHERE from_asset in ('ccgt', 'ocgt')",
    )
    # Second set investable to wind and ocgt
    DuckDB.query(
        connection,
        "UPDATE flow_milestone SET investable = TRUE WHERE from_asset in ('wind','ocgt')",
    )
    @test_throws TEM.DataValidationException TEM.create_internal_tables!(connection)
    error_messages = TEM._validate_only_transport_flows_are_investable!(String[], connection)
    @test error_messages == ["Flow ('wind', 'demand') is investable but is not a transport flow"]
end

@testitem "Test flow_both does not contain non-transport flows - using fake data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    flow = DataFrame(
        :from_asset => ["A1", "A2"],
        :to_asset => ["B", "B"],
        :is_transport => [false, true],
    )
    flow_both = DataFrame(
        :from_asset => ["A1", "A2"],
        :to_asset => ["B", "B"],
        :milestone_year => [1, 2],
        :commission_year => [1, 2],
    )
    connection = DBInterface.connect(DuckDB.DB)
    DuckDB.register_data_frame(connection, flow, "flow")
    DuckDB.register_data_frame(connection, flow_both, "flow_both")

    error_messages =
        TEM._validate_flow_both_table_does_not_contain_non_transport_flows!(String[], connection)
    @test error_messages == [
        "Unexpected (flow=('A1', 'B'), milestone_year=1, commission_year=1) in 'flow_both' because 'flow_both' should only contain transport flows.",
    ]
end

@testitem "Test flow_both does not contain non-transport flows - using Multi-year data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = _multi_year_fixture()
    DuckDB.query(
        connection,
        """
        INSERT INTO flow_both (from_asset, to_asset, milestone_year, commission_year)
        VALUES ('wind', 'demand', 2030, 2030);
        """,
    )

    error_messages =
        TEM._validate_flow_both_table_does_not_contain_non_transport_flows!(String[], connection)
    @test error_messages == [
        "Unexpected (flow=('wind', 'demand'), milestone_year=2030, commission_year=2030) in 'flow_both' because 'flow_both' should only contain transport flows.",
    ]
end

@testitem "Test foreign keys are valid - bad value for cat1" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    # Main table
    main_table = DataFrame(
        :asset => ["A1", "A2", "A3"],
        :cat1 => [missing, "good", "bad"],
        :cat2 => ["good", missing, "ugly"],
    )
    # Foreign table
    foreign_table = DataFrame(:category => ["good", "ugly"], :value => [1, 2])
    connection = DBInterface.connect(DuckDB.DB)
    DuckDB.register_data_frame(connection, main_table, "main_table")
    DuckDB.register_data_frame(connection, foreign_table, "foreign_table")

    error_messages = TEM._validate_foreign_key!(
        String[],
        connection,
        "main_table",
        :cat1,
        "foreign_table",
        :category;
        allow_missing = true,
    )
    @test error_messages == [
        "Table 'main_table' column 'cat1' has invalid value 'bad'. Valid values should be among column 'category' of 'foreign_table'",
    ]
end

@testitem "Test foreign keys are valid - missing value for cat2" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    # Main table
    main_table = DataFrame(
        :asset => ["A1", "A2", "A3"],
        :cat1 => [missing, "good", "bad"],
        :cat2 => ["good", missing, "ugly"],
    )
    # Foreign table
    foreign_table = DataFrame(:category => ["good", "ugly"], :value => [1, 2])
    connection = DBInterface.connect(DuckDB.DB)
    DuckDB.register_data_frame(connection, main_table, "main_table")
    DuckDB.register_data_frame(connection, foreign_table, "foreign_table")

    error_messages = TEM._validate_foreign_key!(
        String[],
        connection,
        "main_table",
        :cat2,
        "foreign_table",
        :category;
        allow_missing = true,
    )
    @test error_messages == String[]

    error_messages = TEM._validate_foreign_key!(
        String[],
        connection,
        "main_table",
        :cat2,
        "foreign_table",
        :category;
        allow_missing = false,
    )
    @test error_messages == [
        "Table 'main_table' column 'cat2' has invalid value 'missing'. Valid values should be among column 'category' of 'foreign_table'",
    ]
end

@testitem "Test investment_group_asset_membership foreign keys are valid - using Tiny data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()

    # Creating a fake group
    DuckDB.query(
        connection,
        """
        CREATE TABLE investment_group_asset AS (
        SELECT
            'group1' AS name,
            2030 AS milestone_year,
            'use_only_investment_units' AS invest_method,
            '<=' AS constraint_sense,
            0.0 AS rhs,
        )
        """,
    )

    # Creating investment_group_asset_membership with 1 correct pair and 3 incorrect pairs
    DuckDB.query(
        connection,
        """
        CREATE TABLE investment_group_asset_membership (group_name VARCHAR, milestone_year INT, asset VARCHAR);
        INSERT INTO investment_group_asset_membership VALUES ('group1', 2030, 'ccgt');
        INSERT INTO investment_group_asset_membership VALUES ('group1', 2030, 'bad_asset');
        INSERT INTO investment_group_asset_membership VALUES ('bad_group', 2030, 'ccgt');
        INSERT INTO investment_group_asset_membership VALUES ('group1', 2050, 'ccgt');
        """,
    )

    error_messages = TEM._validate_group_consistency!(String[], connection)
    @test Set(error_messages) == Set([
        "Table 'investment_group_asset_membership' column 'asset' has invalid value 'bad_asset'. Valid values should be among column 'asset' of 'asset'",
        "Table 'investment_group_asset_membership' has invalid (group_name, milestone_year) = ('bad_group', 2030). Valid pairs should exist in ('investment_group_asset'.name, 'investment_group_asset'.milestone_year)",
        "Table 'investment_group_asset_membership' has invalid (group_name, milestone_year) = ('group1', 2050). Valid pairs should exist in ('investment_group_asset'.name, 'investment_group_asset'.milestone_year)",
    ])
end

@testitem "Test groups have at least one member - using fake data" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    asset = DataFrame(:asset => ["A1", "A2", "A3"])
    asset_milestone =
        DataFrame(:asset => ["A1", "A2", "A3"], :milestone_year => 2030, :investable => true)
    investment_group_asset = DataFrame(
        :name => ["group1", "group2", "bad_group"],
        :milestone_year => 2030,
        :invest_method => "use_only_investment_units",
    )
    investment_group_asset_membership = DataFrame(
        :group_name => ["group1", "group1", "group2"],
        :milestone_year => 2030,
        :asset => ["A1", "A3", "A2"],
    )
    connection = DBInterface.connect(DuckDB.DB)
    DuckDB.register_data_frame(connection, asset, "asset")
    DuckDB.register_data_frame(connection, asset_milestone, "asset_milestone")
    DuckDB.register_data_frame(connection, investment_group_asset, "investment_group_asset")
    DuckDB.register_data_frame(
        connection,
        investment_group_asset_membership,
        "investment_group_asset_membership",
    )

    error_messages = TEM._validate_group_consistency!(String[], connection)
    @test error_messages == [
        "Group 'bad_group' in 'investment_group_asset' for milestone_year '2030' has no members in 'investment_group_asset_membership'",
    ]
end

@testitem "Test groups have at least one member - using Tiny data" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()

    # Doesn't throw (and creates empty investment_group_asset)
    TEM.create_internal_tables!(connection)

    # Modify group value to bad value
    DuckDB.query(connection, "INSERT INTO investment_group_asset (name) VALUES ('lonely')")
    @test_throws "Group 'lonely' in 'investment_group_asset' for milestone_year" TEM.create_internal_tables!(
        connection,
    )
end

@testitem "Only investment-only group members must be investable" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    asset = DataFrame(:asset => ["A1", "A2"])
    asset_milestone = DataFrame(
        :asset => ["A1", "A1", "A2", "A2"],
        :milestone_year => [2030, 2050, 2030, 2050],
        :investable => [false, false, true, false],
    )
    investment_group_asset = DataFrame(
        :name => ["group1", "group1", "group2", "group3"],
        :milestone_year => [2030, 2050, 2030, 2050],
        :invest_method => [
            "use_available_units",
            "use_only_investment_units",
            "use_only_investment_units",
            "none",
        ],
    )
    investment_group_asset_membership = DataFrame(
        :group_name => ["group1", "group1", "group2", "group3"],
        :milestone_year => [2030, 2050, 2030, 2050],
        :asset => ["A1", "A2", "A1", "A1"],
    )

    connection = DBInterface.connect(DuckDB.DB)
    DuckDB.register_data_frame(connection, asset, "asset")
    DuckDB.register_data_frame(connection, asset_milestone, "asset_milestone")
    DuckDB.register_data_frame(connection, investment_group_asset, "investment_group_asset")
    DuckDB.register_data_frame(
        connection,
        investment_group_asset_membership,
        "investment_group_asset_membership",
    )

    error_messages = TEM._validate_group_consistency!(String[], connection)
    @test Set(error_messages) == Set([
        "Asset 'A2' is in investment group 'group1' for milestone_year '2050' but it is not 'asset_milestone.investable'",
        "Asset 'A1' is in investment group 'group2' for milestone_year '2030' but it is not 'asset_milestone.investable'",
    ])
end

@testitem "Test aggregated vintage method has only matching years - using fake data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    # For asset and flow
    # Validate have only matching years
    # Error otherwise and point out the unmatched rows
    connection = DBInterface.connect(DuckDB.DB)
    asset = DataFrame(:asset => ["A1", "A2"], :vintage_method => ["aggregated", "aggregated"])
    asset_both = DataFrame(
        :asset => ["A1", "A1", "A2", "A2"],
        :milestone_year => [1, 1, 1, 1],
        :commission_year => [1, 0, 1, 0],
    )
    flow = DataFrame(
        :from_asset => ["A1", "A2"],
        :to_asset => ["B", "B"],
        :is_transport => [false, true], # only flow A2-B will be tested
    )
    flow_both = DataFrame(
        :from_asset => ["A1", "A2", "A2"],
        :to_asset => ["B", "B", "B"],
        :milestone_year => [1, 1, 1],
        :commission_year => [1, 1, 0],
    )

    DuckDB.register_data_frame(connection, asset, "asset")
    DuckDB.register_data_frame(connection, asset_both, "asset_both")
    DuckDB.register_data_frame(connection, flow, "flow")
    DuckDB.register_data_frame(connection, flow_both, "flow_both")

    error_messages =
        TEM._validate_aggregated_vintage_method_has_only_matching_years!(String[], connection)
    @test error_messages == [
        "Unexpected (asset='A1', milestone_year=1, commission_year=0) in 'asset_both' for an asset='A1' with vintage_method='aggregated'. For this vintage method, rows in 'asset_both' should have milestone_year=commission_year.",
        "Unexpected (asset='A2', milestone_year=1, commission_year=0) in 'asset_both' for an asset='A2' with vintage_method='aggregated'. For this vintage method, rows in 'asset_both' should have milestone_year=commission_year.",
        "Unexpected (from_asset='A2', to_asset='B', milestone_year=1, commission_year=0) in 'flow_both' for an flow=('A2', 'B') with default vintage_method='aggregated'. For this vintage method, rows in 'flow_both' should have milestone_year=commission_year.",
    ]
end

@testitem "Test aggregated vintage method all milestone years covered - using fake data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    # For asset and flow
    # Validate that the data contains all milestone years where milestone year = commission year
    # Error otherwise and point out the missing milestone years
    connection = DBInterface.connect(DuckDB.DB)
    asset = DataFrame(:asset => ["A1", "A2"], :vintage_method => ["aggregated", "aggregated"])
    asset_milestone = DataFrame(:asset => ["A1", "A2"], :milestone_year => [1, 1])
    asset_both =
        DataFrame(:asset => ["A1", "A2"], :milestone_year => [1, 1], :commission_year => [0, 0])
    flow = DataFrame(
        :from_asset => ["A1", "A2"],
        :to_asset => ["B", "B"],
        :is_transport => [false, true], # only flow A2-B will be tested
    )
    flow_milestone =
        DataFrame(:from_asset => ["A1", "A2"], :to_asset => ["B", "B"], :milestone_year => [1, 1])
    flow_both = DataFrame(
        :from_asset => ["A1", "A2"],
        :to_asset => ["B", "B"],
        :milestone_year => [1, 1],
        :commission_year => [0, 0],
    )
    DuckDB.register_data_frame(connection, asset, "asset")
    DuckDB.register_data_frame(connection, asset_milestone, "asset_milestone")
    DuckDB.register_data_frame(connection, asset_both, "asset_both")
    DuckDB.register_data_frame(connection, flow, "flow")
    DuckDB.register_data_frame(connection, flow_milestone, "flow_milestone")
    DuckDB.register_data_frame(connection, flow_both, "flow_both")

    error_messages = TEM._validate_aggregated_vintage_method_all_milestone_years_are_covered!(
        String[],
        connection,
    )

    @test error_messages == [
        "Missing information in 'asset_both': Asset 'A1' has vintage_method='aggregated' but there is no row (asset='A1', milestone_year=1, commission_year=1). For this vintage method, rows in 'asset_both' should have milestone_year=commission_year.",
        "Missing information in 'asset_both': Asset 'A2' has vintage_method='aggregated' but there is no row (asset='A2', milestone_year=1, commission_year=1). For this vintage method, rows in 'asset_both' should have milestone_year=commission_year.",
        "Missing information in 'flow_both': Flow ('A2', 'B') currently only has vintage_method='aggregated' but there is no row (from_asset='A2', to_asset='B', milestone_year=1, commission_year=1). For this vintage method, rows in 'flow_both' should have milestone_year=commission_year.",
    ]
end

@testitem "Test aggregated vintage method has only matching years - using Tiny data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    # For asset and flow
    # Validate have only matching years
    # Error otherwise and point out the unmatched rows
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        """
        INSERT INTO asset_both (asset, milestone_year, commission_year)
        VALUES ('ccgt', 2030, 2029);
        UPDATE flow SET is_transport = TRUE WHERE from_asset = 'wind' AND to_asset = 'demand';
        INSERT INTO flow_both (from_asset, to_asset, milestone_year, commission_year)
        VALUES ('wind', 'demand', 2030, 2029);
        """,
    )
    error_messages =
        TEM._validate_aggregated_vintage_method_has_only_matching_years!(String[], connection)
    @test error_messages == [
        "Unexpected (asset='ccgt', milestone_year=2030, commission_year=2029) in 'asset_both' for an asset='ccgt' with vintage_method='aggregated'. For this vintage method, rows in 'asset_both' should have milestone_year=commission_year.",
        "Unexpected (from_asset='wind', to_asset='demand', milestone_year=2030, commission_year=2029) in 'flow_both' for an flow=('wind', 'demand') with default vintage_method='aggregated'. For this vintage method, rows in 'flow_both' should have milestone_year=commission_year.",
    ]
end

@testitem "Test aggregated vintage method all milestone years covered - using Tiny data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    # For asset and flow
    # Validate that the data contains all milestone years where milestone year = commission year
    # Error otherwise and point out the missing milestone years
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        """
        UPDATE asset_both SET commission_year = 2029 WHERE asset = 'ccgt' AND milestone_year = 2030;
        UPDATE flow SET is_transport = TRUE WHERE from_asset = 'wind' AND to_asset = 'demand';
        UPDATE flow_both SET commission_year = 2029 WHERE from_asset = 'wind' AND to_asset = 'demand' AND milestone_year = 2030;
        """,
    )
    error_messages = TEM._validate_aggregated_vintage_method_all_milestone_years_are_covered!(
        String[],
        connection,
    )
    @test error_messages == [
        "Missing information in 'asset_both': Asset 'ccgt' has vintage_method='aggregated' but there is no row (asset='ccgt', milestone_year=2030, commission_year=2030). For this vintage method, rows in 'asset_both' should have milestone_year=commission_year.",
        "Missing information in 'flow_both': Flow ('wind', 'demand') currently only has vintage_method='aggregated' but there is no row (from_asset='wind', to_asset='demand', milestone_year=2030, commission_year=2030). For this vintage method, rows in 'flow_both' should have milestone_year=commission_year.",
    ]
end

@testitem "Test binary storage method has investment maximum limit - using fake data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    asset = DataFrame(
        :asset => ["storage_1", "storage_2", "storage_3", "storage_4", "storage_5"],
        :type => repeat(["storage"], 5),
        :use_binary_storage_method => ["binary", "binary", "binary", missing, "binary"],
    )
    asset_milestone = DataFrame(
        :asset => ["storage_1", "storage_2", "storage_3", "storage_4", "storage_5"],
        :milestone_year => repeat([1], 5),
        :investable => [true, true, true, true, false],
    )
    asset_commission = DataFrame(
        :asset => ["storage_1", "storage_2", "storage_3", "storage_4", "storage_5"],
        :milestone_year => repeat([1], 5),
        :commission_year => repeat([1], 5),
        :investment_max_limit => [missing, 0, 1, missing, missing],
    )
    DuckDB.register_data_frame(connection, asset, "asset")
    DuckDB.register_data_frame(connection, asset_milestone, "asset_milestone")
    DuckDB.register_data_frame(connection, asset_commission, "asset_commission")
    error_messages =
        TEM._validate_use_binary_storage_method_has_investment_max_limit!(String[], connection)
    @test error_messages == [
        "Incorrect investment_max_limit = missing for investable storage asset 'storage_1' with use_binary_storage_method = 'binary' for milestone_year 1. The investment_max_limit at commission_year 1 should be greater than 0 in 'asset_commission'.",
        "Incorrect investment_max_limit = 0 for investable storage asset 'storage_2' with use_binary_storage_method = 'binary' for milestone_year 1. The investment_max_limit at commission_year 1 should be greater than 0 in 'asset_commission'.",
    ]
end

@testitem "Test binary storage method has investment maximum limit - using Storage data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = _storage_fixture()
    DuckDB.query(
        connection,
        """
        UPDATE asset SET use_binary_storage_method = 'binary' WHERE asset = 'battery';
        UPDATE asset_milestone SET investable = TRUE WHERE asset in ('battery', 'phs');
        """,
    )
    error_messages =
        TEM._validate_use_binary_storage_method_has_investment_max_limit!(String[], connection)
    @test error_messages == [
        "Incorrect investment_max_limit = missing for investable storage asset 'battery' with use_binary_storage_method = 'binary' for milestone_year 2030. The investment_max_limit at commission_year 2030 should be greater than 0 in 'asset_commission'.",
    ]
end

@testitem "Test investment and available units limits validation" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        """
        UPDATE asset_commission
        SET investment_min_limit = -1
        WHERE asset = 'ccgt';
        UPDATE asset_commission
        SET
            investment_min_limit_storage_energy = 5,
            investment_max_limit_storage_energy = 4
        WHERE asset = 'ccgt';
        UPDATE flow_commission
        SET investment_min_limit = 2, investment_max_limit = 1
        WHERE from_asset = 'ccgt' AND to_asset = 'demand';
        UPDATE asset_milestone
        SET min_available_units = 2, max_available_units = 1
        WHERE asset = 'ccgt';
        """,
    )

    error_messages = TEM._validate_investment_and_available_units_limits!(String[], connection)
    @test error_messages == [
        "Invalid limits in 'asset_commission' for (asset=ccgt, commission_year=2030): investment_min_limit=-1.0, investment_max_limit=10.0; violations: 'investment_min_limit' is negative.",
        "Invalid limits in 'asset_commission' for (asset=ccgt, commission_year=2030): investment_min_limit_storage_energy=5.0, investment_max_limit_storage_energy=4.0; violations: 'investment_min_limit_storage_energy' > 'investment_max_limit_storage_energy'.",
        "Invalid limits in 'flow_commission' for (from_asset=ccgt, to_asset=demand, commission_year=2030): investment_min_limit=2.0, investment_max_limit=1.0; violations: 'investment_min_limit' > 'investment_max_limit'.",
        "Invalid limits in 'asset_milestone' for (asset=ccgt, milestone_year=2030): min_available_units=2.0, max_available_units=1.0; violations: 'min_available_units' > 'max_available_units'.",
    ]
end

@testitem "Test integer investment limits validation" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        """
        UPDATE asset_commission
        SET investment_min_limit = 0.401, investment_max_limit = 0.799
        WHERE asset = 'ccgt';
        """,
    )

    error_messages = TEM._validate_investment_and_available_units_limits!(String[], connection)
    @test error_messages == [
        "No integer investment units satisfy 'investment_min_limit' and 'investment_max_limit' for 'asset_commission' at (ccgt, 2030).",
    ]
end

@testitem "Test positive investment minimum limit requires non-zero capacity" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        """
        UPDATE asset SET capacity = 0 WHERE asset = 'ccgt';
        UPDATE asset_commission SET investment_min_limit = 1 WHERE asset = 'ccgt';
        """,
    )

    error_messages = TEM._validate_investment_and_available_units_limits!(String[], connection)
    @test error_messages == [
        "Positive 'investment_min_limit' requires a capacity greater than zero for 'asset_commission' at (ccgt, 2030).",
    ]
end

@testitem "Test legacy investment limit columns validation" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(connection, "ALTER TABLE asset_commission ADD COLUMN investment_limit DOUBLE")

    error_messages = TEM._validate_no_legacy_investment_limit_columns!(String[], connection)
    @test error_messages == [
        "Legacy column 'investment_limit' found in 'asset_commission'. Run 'uv run --with duckdb python utils/scripts/migrate-investment-limits.py'.",
    ]
end

@testitem "Test DC OPF data - reactance > 0 using fake data" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    flow_milestone = DataFrame(
        :from_asset => ["A", "A", "A"],
        :to_asset => ["B", "B", "B"],
        :milestone_year => [1, 2, 3],
        :reactance => [1.0, 0.0, -1.0],
    )
    DuckDB.register_data_frame(connection, flow_milestone, "flow_milestone")
    error_messages = TEM._validate_reactance_must_be_greater_than_zero!(String[], connection)
    @test error_messages == [
        "Incorrect reactance = 0.0 for flow ('A', 'B') for milestone_year 2 in 'flow_milestone'. The reactance should be greater than 0.",
        "Incorrect reactance = -1.0 for flow ('A', 'B') for milestone_year 3 in 'flow_milestone'. The reactance should be greater than 0.",
    ]
end

@testitem "Test DC OPF data - only apply to non-investable transport flows using fake data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    flow_milestone = DataFrame(
        :from_asset => ["A", "A", "B"],
        :to_asset => ["B", "B", "C"],
        :milestone_year => [1, 2, 1],
        :investable => [false, true, false],
        :dc_opf => [true, true, true],
    )
    DuckDB.register_data_frame(connection, flow_milestone, "flow_milestone")
    flow = DataFrame(
        :from_asset => ["A", "B"],
        :to_asset => ["B", "C"],
        :is_transport => [true, false],
    )
    DuckDB.register_data_frame(connection, flow, "flow")
    error_messages =
        TEM._validate_dc_opf_only_apply_to_non_investable_transport_flows!(String[], connection)
    @test error_messages == [
        "Incorrect use of dc-opf method for flow ('A', 'B') for milestone_year 2 in 'flow_milestone'. This method can only be applied to non-investable transport flows.",
        "Incorrect use of dc-opf method for flow ('B', 'C') for milestone_year 1 in 'flow_milestone'. This method can only be applied to non-investable transport flows.",
    ]
end

@testitem "Test DC OPF data - reactance > 0 using Tiny data" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        """
        UPDATE flow_milestone SET reactance = 0.0 WHERE from_asset = 'wind' and to_asset = 'demand';
        UPDATE flow_milestone SET reactance = -1.0 WHERE from_asset = 'solar' and to_asset = 'demand';
        """,
    )
    error_messages = TEM._validate_reactance_must_be_greater_than_zero!(String[], connection)
    @test error_messages == [
        "Incorrect reactance = 0.0 for flow ('wind', 'demand') for milestone_year 2030 in 'flow_milestone'. The reactance should be greater than 0.",
        "Incorrect reactance = -1.0 for flow ('solar', 'demand') for milestone_year 2030 in 'flow_milestone'. The reactance should be greater than 0.",
    ]
end

@testitem "Test DC OPF data - only apply to non-investable transport flows using Tiny data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        """
        UPDATE flow SET is_transport = true WHERE from_asset = 'wind' and to_asset = 'demand';
        UPDATE flow_milestone SET dc_opf = true, investable = true WHERE from_asset = 'wind' and to_asset = 'demand';
        UPDATE flow_milestone SET dc_opf = true, investable = false WHERE from_asset = 'solar' and to_asset = 'demand';
        """,
    )
    error_messages =
        TEM._validate_dc_opf_only_apply_to_non_investable_transport_flows!(String[], connection)
    @test error_messages == [
        "Incorrect use of dc-opf method for flow ('wind', 'demand') for milestone_year 2030 in 'flow_milestone'. This method can only be applied to non-investable transport flows.",
        "Incorrect use of dc-opf method for flow ('solar', 'demand') for milestone_year 2030 in 'flow_milestone'. This method can only be applied to non-investable transport flows.",
    ]
end

@testitem "Test vintage method and asset types consistency - using fake data" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    asset = DataFrame(
        :asset => ["A1", "A2", "A3", "A4", "A5", "A6"],
        :type => ["producer", "conversion", "storage", "consumer", "consumer", "consumer"],
        :vintage_method => [
            "aggregated",
            "compact_efficiencies",
            "compact_profiles",
            "aggregated",
            "compact_profiles",
            "compact_efficiencies",
        ],
    )
    connection = DBInterface.connect(DuckDB.DB)
    DuckDB.register_data_frame(connection, asset, "asset")

    error_messages = TEM._validate_consumer_uses_aggregated_vintage_method!(String[], connection)
    @test error_messages == [
        "Incorrect use of vintage method 'compact_profiles' for asset 'A5' of type 'consumer'. Consumer assets can only have 'aggregated' vintage method.",
        "Incorrect use of vintage method 'compact_efficiencies' for asset 'A6' of type 'consumer'. Consumer assets can only have 'aggregated' vintage method.",
    ]
end

@testitem "Test vintage method and asset types consistency - using Tiny data" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        "UPDATE asset SET vintage_method = 'compact_profiles' WHERE asset = 'demand';",
    )
    error_messages = TEM._validate_consumer_uses_aggregated_vintage_method!(String[], connection)
    @test error_messages == [
        "Incorrect use of vintage method 'compact_profiles' for asset 'demand' of type 'consumer'. Consumer assets can only have 'aggregated' vintage method.",
    ]
end

@testitem "Test maximum up time is not less than minimum up time - using fake data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    asset = DataFrame(
        :asset => ["A1", "A2", "A3", "A4"],
        :minimum_up_time => [4, 4, 4, 4],
        :maximum_up_time => [missing, 4, 6, 3],
    )
    DuckDB.register_data_frame(connection, asset, "asset")
    error_messages =
        TEM._validate_maximum_up_time_not_less_than_minimum_up_time!(String[], connection)
    @test error_messages == [
        "Incorrect maximum_up_time = 3 for asset 'A4' in 'asset'. The maximum_up_time should be greater than or equal to minimum_up_time = 4.",
    ]
end

@testitem "Check unit commitment initial state" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    assets = ["A1", "A2", "A3", "A4", "A5", "A6", "A7"]
    asset = DataFrame(
        :asset => assets,
        :unit_commitment => ["none", "basic", "3var", "3var", "3var", "3var", "3var"],
        :unit_commitment_integer => [false, false, false, true, false, false, true],
        :capacity => fill(100.0, 7),
        :min_operating_point => fill(0.5, 7),
    )
    asset_milestone = DataFrame(
        :asset => assets,
        :milestone_year => fill(2030, 7),
        :investable => fill(false, 7),
        :initial_units_on => [1.0, 1.0, missing, 1.5, 3.0, 1.0, 1.0],
        :initial_units_on_duration => [missing, 2.0, missing, missing, missing, missing, 2.0],
        :initial_units_off_duration =>
            [missing, missing, missing, missing, missing, missing, 0.0],
        :initial_output_flow => [missing, missing, 60.0, missing, missing, 40.0, 60.0],
    )
    asset_both = DataFrame(
        :asset => assets,
        :milestone_year => fill(2030, 7),
        :initial_units => [1.0, 1.0, 1.0, 2.0, 2.0, 1.0, 2.0],
    )
    DuckDB.register_data_frame(connection, asset, "asset")
    DuckDB.register_data_frame(connection, asset_milestone, "asset_milestone")
    DuckDB.register_data_frame(connection, asset_both, "asset_both")

    error_messages = TEM._validate_unit_commitment_initial_state!(String[], connection)
    @test error_messages == [
        "Unexpected unit commitment initial state for asset 'A1' and milestone_year 2030 in 'asset_milestone'. The columns 'initial_units_on', 'initial_units_on_duration', 'initial_units_off_duration', and 'initial_output_flow' can only be used for assets with unit_commitment different from 'none'.",
        "Unexpected 'initial_units_on_duration' or 'initial_units_off_duration' for asset 'A2' and milestone_year 2030 in 'asset_milestone'. These columns can only be used for assets with unit_commitment = '3var', but the asset has unit_commitment = 'basic'.",
        "Missing 'initial_units_on' for asset 'A3' and milestone_year 2030 in 'asset_milestone'. The columns 'initial_units_on_duration', 'initial_units_off_duration', and 'initial_output_flow' require 'initial_units_on'.",
        "Incorrect initial_units_on = 1.5 for asset 'A4' and milestone_year 2030 in 'asset_milestone'. The initial_units_on should be an integer because unit_commitment_integer = true.",
        "Incorrect initial_units_on = 3.0 for asset 'A5' and milestone_year 2030 in 'asset_milestone'. The initial_units_on should be less than or equal to the initial units = 2.0 of the non-investable asset.",
        "Incorrect initial_output_flow = 40.0 for asset 'A6' and milestone_year 2030 in 'asset_milestone'. The initial_output_flow should be between min_operating_point * capacity * initial_units_on = 50.0 and capacity * initial_units_on = 100.0.",
    ]

    # Investable assets can have more units on than the initial units
    DuckDB.query(connection, "DROP VIEW asset_milestone")
    asset_milestone.investable .= true
    DuckDB.register_data_frame(connection, asset_milestone, "asset_milestone")
    error_messages = TEM._validate_unit_commitment_initial_state!(String[], connection)
    @test !any(occursin("'A5'", message) for message in error_messages)
end

@testitem "Check consistency between asset_commission and asset_both - using fake data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    asset_both =
        DataFrame(:asset => ["A", "A"], :milestone_year => [1, 2], :commission_year => [0, 0])
    DuckDB.register_data_frame(connection, asset_both, "asset_both")

    asset_commission = DataFrame(:asset => ["A", "A"], :commission_year => [-1, 1])
    DuckDB.register_data_frame(connection, asset_commission, "asset_commission")

    error_messages =
        TEM._validate_asset_commission_and_asset_both_consistency!(String[], connection)
    @test error_messages == [
        "Missing commission_year = 0 for asset 'A' in 'asset_commission' given (asset 'A', milestone_year = 1, commission_year = 0) in 'asset_both'. The commission_year should match the one in 'asset_both'.",
        "Missing commission_year = 0 for asset 'A' in 'asset_commission' given (asset 'A', milestone_year = 2, commission_year = 0) in 'asset_both'. The commission_year should match the one in 'asset_both'.",
        "Unexpected commission_year = -1 for asset 'A' in 'asset_commission'. The commission_year should match the one in 'asset_both'.",
        "Unexpected commission_year = 1 for asset 'A' in 'asset_commission'. The commission_year should match the one in 'asset_both'.",
    ]
end
@testitem "Check consistency between asset_commission and asset_both - using Tiny data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(connection, "UPDATE asset_commission SET commission_year = 0 WHERE asset = 'wind'")
    error_messages =
        TEM._validate_asset_commission_and_asset_both_consistency!(String[], connection)
    @test error_messages == [
        "Missing commission_year = 2030 for asset 'wind' in 'asset_commission' given (asset 'wind', milestone_year = 2030, commission_year = 2030) in 'asset_both'. The commission_year should match the one in 'asset_both'.",
        "Unexpected commission_year = 0 for asset 'wind' in 'asset_commission'. The commission_year should match the one in 'asset_both'.",
    ]
end

@testitem "Check consistency between flow_commission and asset_both - using fake data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    asset_both = DataFrame(
        :asset => ["A", "A", "B"],
        :milestone_year => [1, 1, 1],
        :commission_year => [0, 1, 1],
    )
    DuckDB.register_data_frame(connection, asset_both, "asset_both")

    flow_commission = DataFrame(
        :from_asset => ["A", "B", "B"],
        :to_asset => ["B", "A", "A"],
        :commission_year => [1, -1, 1],
    )
    DuckDB.register_data_frame(connection, flow_commission, "flow_commission")

    asset = DataFrame(
        :asset => ["A", "B"],
        :vintage_method => ["compact_efficiencies", "compact_efficiencies"],
    )
    DuckDB.register_data_frame(connection, asset, "asset")

    error_messages = TEM._validate_flow_commission_and_asset_both_consistency!(String[], connection)
    @test error_messages == [
        "Missing commission_year = 0 for the outgoing flow of asset 'A' in 'flow_commission' given (asset 'A', milestone_year = 1, commission_year = 0) in 'asset_both'. The commission_year should match the one in 'asset_both'.",
        "Unexpected commission_year = -1 for the outgoing flow of asset 'B' in 'flow_commission'. The commission_year should match the one in 'asset_both'.",
    ]
end

@testitem "Check consistency between flow_commission and asset_both - using Tiny data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        """
        UPDATE flow_commission SET commission_year = 0 WHERE from_asset = 'wind';
        UPDATE asset SET vintage_method = 'compact_efficiencies' WHERE asset = 'wind';
        """,
    )
    error_messages = TEM._validate_flow_commission_and_asset_both_consistency!(String[], connection)
    @test error_messages == [
        "Missing commission_year = 2030 for the outgoing flow of asset 'wind' in 'flow_commission' given (asset 'wind', milestone_year = 2030, commission_year = 2030) in 'asset_both'. The commission_year should match the one in 'asset_both'.",
        "Unexpected commission_year = 0 for the outgoing flow of asset 'wind' in 'flow_commission'. The commission_year should match the one in 'asset_both'.",
    ]
end

@testitem "Check that stochastic scenario probabilities sum to 1 - no error" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    stochastic_scenario = DataFrame(:scenario => [1, 2, 3], :probability => [0.3, 0.4, 0.3])
    connection = DBInterface.connect(DuckDB.DB)
    DuckDB.register_data_frame(connection, stochastic_scenario, "stochastic_scenario")

    error_messages =
        TEM._validate_stochastic_scenario_probabilities_sum_to_one!(String[], connection)
    @test error_messages == []
end

@testitem "Check that stochastic scenario probabilities sum to 1 - throw error" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    stochastic_scenario = DataFrame(:scenario => [1, 2], :probability => [0.499, 0.5])
    connection = DBInterface.connect(DuckDB.DB)
    DuckDB.register_data_frame(connection, stochastic_scenario, "stochastic_scenario")

    error_messages = TEM._validate_stochastic_scenario_probabilities_sum_to_one!(
        String[],
        connection;
        tolerance = 1e-5, # testing passing a tolerance different from default
    )
    @test error_messages == [
        "Sum of probabilities in 'stochastic_scenario' table is 0.999, but should be approximately 1.0 (tolerance: 1.0e-5)",
    ]
end

@testitem "Check that stochastic scenario probabilities sum to 1 - using Tiny data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()

    # Doesn't throw (creates default stochastic_scenario table with probabilities summing to 1)
    TEM.create_internal_tables!(connection)

    # Modify stochastic_scenario to have bad probabilities
    DuckDB.query(
        connection,
        """
        UPDATE stochastic_scenario SET probability = 0.8 WHERE scenario = 1;
        """,
    )
    @test_throws "Sum of probabilities in 'stochastic_scenario' table is 0.8, but should be approximately 1.0 (tolerance: 0.001)" TEM.create_internal_tables!(
        connection,
    )
end

@testitem "Check that consumer unit commitment implies other bid-related data to be correct" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    using TulipaBuilder
    using TulipaClustering

    year = 2030
    year_length = 12

    function create_problem_base()
        tulipa = TulipaData{String}()
        add_asset!(tulipa, "Generator", :producer; capacity = 50.0, initial_units = 1.0)
        add_asset!(tulipa, "Bid Manager", :consumer; peak_demand = 0.0) # no demand
        add_flow!(tulipa, "Generator", "Bid Manager"; operational_cost = 5.0)
        # Because we at least one profile
        attach_profile!(tulipa, "Bid Manager", :demand, 2030, zeros(year_length))

        return tulipa
    end

    function create_connection_and_prepare(tulipa)
        connection = create_connection(tulipa)
        TulipaClustering.dummy_cluster!(
            connection;
            layout = TulipaClustering.ProfilesTableLayout(; year = :milestone_year),
        )
        TulipaEnergyModel.populate_with_defaults!(connection)
        return connection
    end

    """
        add_new_bid!(tulipa_data, bid_name; price, quantity, ...)

    Creates a new bid using TulipaBuilder for the problem created by `create_problem_base`.
    The `price` and `quantity` are expected keywords. The extra keywords are used to give
    incorrect values to the problem. Using these extra keywords, we can create
    a bid, except for one wrong thing.
    """
    function add_new_bid!(
        tulipa,
        bid_name;
        price,
        quantity,
        add_demand_profile = true,
        add_flow_from_bid_manager = true,
        add_loop = true,
        capacity = 1.0,
        consumer_balance_sense = "==",
        flow_from_bid_manager = true,
        initial_units = 1.0,
        set_partition = true,
        type = :consumer,
        unit_commitment = "basic",
        unit_commitment_integer = true,
    )
        profile = zeros(year_length)
        for (t, qty) in quantity
            profile[t] = qty
        end
        add_asset!(
            tulipa,
            bid_name,
            type;
            capacity,
            consumer_balance_sense,
            initial_units,
            min_operating_point = 1.0,
            peak_demand = maximum(profile),
            unit_commitment,
            unit_commitment_integer,
        )
        if set_partition
            set_partition!(tulipa, bid_name, year, 1, year_length)
        end
        if add_loop
            add_flow!(tulipa, bid_name, bid_name)
        end
        if add_flow_from_bid_manager
            add_flow!(tulipa, "Bid Manager", bid_name; operational_cost = -price)
        end
        if add_demand_profile
            attach_profile!(tulipa, bid_name, :demand, year, profile)
        end

        return tulipa
    end

    @testset "All data is correct" begin
        tulipa = create_problem_base()
        add_new_bid!(tulipa, "bid1"; price = 1.0, quantity = Dict(3 => 30.0, 4 => 50.0))
        connection = create_connection_and_prepare(tulipa)

        error_messages = TEM._validate_bid_related_data!(String[], connection)
        @test length(error_messages) == 0
    end

    """
        error_messages_for_wrong_problem(; kwargs...)

    Helper function to create a new problem with a bid. The `kwargs` are
    expected wrong values. Returns the error messages generated by
    `_validate_bid_related_data`.
    """
    function error_messages_for_wrong_problem(; num_years = 1, num_rep_periods = 1, kwargs...)
        tulipa = create_problem_base()
        add_new_bid!(tulipa, "bid1"; price = 1.0, quantity = Dict(3 => 30.0, 4 => 50.0), kwargs...)
        connection = create_connection_and_prepare(tulipa)

        for y in 2:num_years
            DuckDB.query(
                connection,
                """
                INSERT INTO rep_periods_data (milestone_year, rep_period, num_timesteps, resolution)
                VALUES ($(2020 + 10y), 1, 24, 1.0)
                """,
            )
        end

        for rp in 2:num_rep_periods
            DuckDB.query(
                connection,
                """
                INSERT INTO rep_periods_data (milestone_year, rep_period, num_timesteps, resolution)
                VALUES (2030, $rp, 24, 1.0)
                """,
            )
        end

        error_messages = TEM._validate_bid_related_data!(String[], connection)
        return error_messages
    end

    @testset "When $bad_key_value_pair" for (
        bad_key_value_pair, # Which change introduces an error?
        expected_num_errors, # How many checks fail because of it (see sufficient cases for bids, in src/data_validation.jl)
        expected_error_message,
    ) in (
        # These should fail for all 3 sufficient cases
        (
            :add_demand_profile => false,
            3,
            "a profile in assets_profiles with profile_type = 'demand', but found none",
        ),
        (:capacity => 0.5, 3, "asset.capacity = 1.0, but found 0.5"),
        (
            :consumer_balance_sense => "<=",
            3,
            "asset.consumer_balance_sense = \"==\", but found \"<=\"",
        ),
        (:initial_units => 0.0, 3, "asset_both.initial_units = 1.0, but found 0.0"),
        (
            :set_partition => false,
            3,
            "wrong asset partition. It should be uniform and equal to num_timesteps for all representative periods",
        ),
        (:num_rep_periods => 3, 3, "only 1 representative period, but found 3"),
        (:num_years => 3, 3, "only 1 milestone_year, but found 3"),
        (:unit_commitment_integer => false, 3, "asset.unit_commitment_integer = true"),
        # These are excluding cases, i.e., one of the sufficient cases won't be generated, so only 2 will error.
        (
            :add_flow_from_bid_manager => false,
            2,
            "an incoming flow with negative operational_cost, but found none",
        ),
        (:add_loop => false, 2, "a loop flow, but found none"),
        (:price => -1.0, 2, "an incoming flow with negative operational_cost, but found none"),
        (:type => :producer, 2, "asset.type = 'consumer' and asset.unit_commitment = 'basic'"),
        (
            :unit_commitment => "none",
            2,
            "asset.type = 'consumer' and asset.unit_commitment = 'basic'",
        ),
    )
        error_messages = error_messages_for_wrong_problem(; Dict(bad_key_value_pair)...)
        @test length(error_messages) == expected_num_errors
        @test all(contains(msg, expected_error_message) for msg in error_messages)
    end
end

@testitem "Check that commodity_price profile requires flow_milestone.commodity_price > 0" tags =
    [:fast, :validation] setup = [CommonSetup] begin
    connection = _tiny_fixture()

    # Add a commodity_price profile and link to (demand, flow)
    DuckDB.query(
        connection,
        """
        INSERT INTO profiles_rep_periods BY NAME
        SELECT
            'commodity_price-wind-demand' AS profile_name,
            * EXCLUDE (profile_name)
        FROM profiles_rep_periods
        WHERE profile_name = 'availability-wind'
        """,
    )
    DuckDB.query(
        connection,
        """
        INSERT INTO flows_profiles (from_asset, to_asset, milestone_year, profile_type, profile_name)
        VALUES ('wind', 'demand', 2030, 'commodity_price', 'commodity_price-wind-demand')
        """,
    )
    @test_throws "Flow (wind, demand) is associated with a 'commodity_price' profile, so it should have flow_milestone.commodity_price > 0, but we found 0.0" TEM.create_internal_tables!(
        connection,
    )

    # If commodity_price is > 0, no more error
    DuckDB.query(
        connection,
        """
        UPDATE flow_milestone
        SET commodity_price = 3.14
        WHERE from_asset = 'wind' AND to_asset = 'demand'
        """,
    )
    @test TEM._validate_commodity_price_consistency!(String[], connection) == String[]

    # If the flows_profiles table does not exist, no more error (this is mostly here to incrase coverage)
    connection = _tiny_fixture()
    DuckDB.query(connection, "DROP TABLE flows_profiles")
    @test TEM._validate_commodity_price_consistency!(String[], connection) == String[]
end

@testitem "Check consistency between investable and asset_both - using fake data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = DBInterface.connect(DuckDB.DB)
    asset_milestone = DataFrame(
        :asset => ["A", "B", "C"],
        :milestone_year => [1, 1, 1],
        :investable => [true, true, false],
    )
    # A is missing and should generated an error message.
    # C is missing as well, but is not investable, so it is fine.
    asset_both = DataFrame(:asset => ["B"], :milestone_year => [1], :commission_year => [1])
    DuckDB.register_data_frame(connection, asset_milestone, "asset_milestone")
    DuckDB.register_data_frame(connection, asset_both, "asset_both")

    error_messages = TEM._validate_investable_and_asset_both_consistency!(String[], connection)
    @test error_messages == [
        "Investable asset 'A' with milestone_year=1 in 'asset_milestone' does not have a corresponding entry (asset='A', milestone_year=1, commission_year=1) in 'asset_both'.",
    ]
end

@testitem "Check consistency between investable and asset_both - using Tiny data" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    # Remove the asset_both entry for 'wind' at milestone_year=2030 with commission_year=2030
    # so that the investable 'wind' asset has no matching entry
    DuckDB.query(
        connection,
        "DELETE FROM asset_both WHERE asset = 'wind' AND milestone_year = 2030 AND commission_year = 2030",
    )
    error_messages = TEM._validate_investable_and_asset_both_consistency!(String[], connection)
    @test error_messages == [
        "Investable asset 'wind' with milestone_year=2030 in 'asset_milestone' does not have a corresponding entry (asset='wind', milestone_year=2030, commission_year=2030) in 'asset_both'.",
    ]
end

@testitem "Check model_parameters has exactly one row - zero rows" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        "CREATE OR REPLACE TABLE model_parameters (
            discount_rate DOUBLE,
            discount_year INTEGER,
            power_system_base DOUBLE,
            risk_aversion_confidence_level_alpha DOUBLE,
            risk_aversion_weight_lambda DOUBLE
        )",
    )
    error_messages = TEM._validate_model_parameters_has_exactly_one_row!(String[], connection)
    @test error_messages == ["Table 'model_parameters' must have exactly one row"]
end

@testitem "Check model_parameters has exactly one row - two rows" setup = [CommonSetup] tags =
    [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        "CREATE OR REPLACE TABLE model_parameters AS
        SELECT * FROM (VALUES
            (0.03, 2020, 100.0, 0.95, 0.1),
            (0.04, 2030, 110.0, 0.95, 0.1)
        ) AS t(discount_rate, discount_year, power_system_base, risk_aversion_confidence_level_alpha, risk_aversion_weight_lambda)",
    )
    error_messages = TEM._validate_model_parameters_has_exactly_one_row!(String[], connection)
    @test error_messages == ["Table 'model_parameters' must have exactly one row"]
end

@testitem "Check model_parameters discount_year - after earliest milestone year" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    # Tiny has milestone_year = 2030, so discount_year = 2035 should fail
    DuckDB.query(
        connection,
        "CREATE OR REPLACE TABLE model_parameters AS
        SELECT * FROM (VALUES
            (0.03, 2035, 100.0, 0.95, 0.1)
        ) AS t(discount_rate, discount_year, power_system_base, risk_aversion_confidence_level_alpha, risk_aversion_weight_lambda)",
    )
    error_messages = TEM._validate_model_parameters_discount_year!(String[], connection)
    @test error_messages == [
        "The 'discount_year' (2035) in 'model_parameters' must be less than or equal to the earliest milestone year (2030).",
    ]
end

@testitem "Check model_parameters discount_year - missing (NULL) without populate" setup =
    [CommonSetup] tags = [:unit, :data_validation, :fast] begin
    connection = _tiny_fixture()
    DuckDB.query(
        connection,
        "CREATE OR REPLACE TABLE model_parameters AS
        SELECT * FROM (VALUES
            (0.03, CAST(NULL AS INTEGER), 100.0, 0.95, 0.1)
        ) AS t(discount_rate, discount_year, power_system_base, risk_aversion_confidence_level_alpha, risk_aversion_weight_lambda)",
    )
    error_messages = TEM._validate_model_parameters_discount_year!(String[], connection)
    @test error_messages == [
        "The 'discount_year' in 'model_parameters' is required but missing. Provide a value, or call populate_with_defaults!.",
    ]
end
