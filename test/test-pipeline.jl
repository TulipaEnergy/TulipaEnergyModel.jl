@testitem "Test pipeline from beginning to end with EnergyProblem struct" setup = [CommonSetup] tags =
    [:integration, :pipeline, :fast] begin
    dir = joinpath(INPUT_FOLDER, "Tiny")
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, dir)
    energy_problem = TulipaEnergyModel.EnergyProblem(connection)
    TulipaEnergyModel.create_model!(energy_problem)
    TulipaEnergyModel.solve_model!(energy_problem)
    TulipaEnergyModel.save_solution!(energy_problem; compute_duals = true)
    TulipaEnergyModel.export_solution_to_csv_files(mktempdir(), energy_problem)
end

@testitem "Constraint primal values are saved in constraint tables" setup = [CommonSetup] tags =
    [:integration, :pipeline, :fast] begin
    dir = joinpath(INPUT_FOLDER, "Tiny")
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, dir)
    energy_problem = TulipaEnergyModel.EnergyProblem(connection)
    TulipaEnergyModel.create_model!(energy_problem)
    TulipaEnergyModel.solve_model!(energy_problem)

    # A constraint without attached constraints is skipped with a warning,
    # and an empty constraint is skipped silently
    DuckDB.execute(connection, "CREATE TABLE cons_no_attached (id INTEGER)")
    DuckDB.execute(connection, "INSERT INTO cons_no_attached VALUES (1)")
    energy_problem.constraints[:no_attached] =
        TulipaEnergyModel.TulipaConstraint(connection, "cons_no_attached")
    DuckDB.execute(connection, "CREATE TABLE cons_empty (id INTEGER)")
    energy_problem.constraints[:empty] =
        TulipaEnergyModel.TulipaConstraint(connection, "cons_empty")

    # Primal values are saved even when duals are not computed
    @test_logs (:warn, "Constraint no_attached has no attached constraints!") match_mode = :any TulipaEnergyModel.save_solution!(
        energy_problem;
        compute_duals = false,
    )

    # The consumer balance table has a primal value column
    columns = [
        row.column_name for row in DuckDB.query(
            connection,
            "SELECT column_name FROM duckdb_columns() WHERE table_name = 'cons_balance_consumer'",
        )
    ]
    @test "solution_balance_consumer" in columns
    @test !("dual_balance_consumer" in columns)

    saved_values = [
        row.solution_balance_consumer for row in DuckDB.query(
            connection,
            "SELECT solution_balance_consumer FROM cons_balance_consumer ORDER BY id",
        )
    ]
    @test !any(ismissing.(saved_values))
    @test !any(isnan.(saved_values))

    # The saved values match the primal values of the JuMP constraints
    expected_values = JuMP.value.(energy_problem.model[:balance_consumer])
    @test saved_values ≈ expected_values

    # The consumer balance is an equality constraint in this case study, and
    # JuMP moves the demand term to the right-hand side, so the primal value
    # is the demand met in each time block, which is positive here
    @test all(saved_values .> 0)

    # Computing duals must preserve the saved primal values
    @test_logs (:warn, "Constraint no_attached has no attached constraints!") match_mode = :any TulipaEnergyModel.save_solution!(
        energy_problem;
        compute_duals = true,
    )
    columns = [
        row.column_name for row in DuckDB.query(
            connection,
            "SELECT column_name FROM duckdb_columns() WHERE table_name = 'cons_balance_consumer'",
        )
    ]
    @test "dual_balance_consumer" in columns

    saved_values_after_duals = [
        row.solution_balance_consumer for row in DuckDB.query(
            connection,
            "SELECT solution_balance_consumer FROM cons_balance_consumer ORDER BY id",
        )
    ]
    @test saved_values_after_duals ≈ expected_values
end

@testsnippet PipelineSetup begin
    function run_full_pipeline_test(input_name)
        # Data loading
        dir = joinpath(INPUT_FOLDER, input_name)
        connection = DBInterface.connect(DuckDB.DB)
        _read_csv_folder(connection, dir)

        # Internal data and structures pre-model
        TulipaEnergyModel.create_internal_tables!(connection)
        variables = TulipaEnergyModel.compute_variables_indices(connection)
        constraints = TulipaEnergyModel.compute_constraints_indices(connection)
        profiles = TulipaEnergyModel.prepare_profiles_structure(connection)

        # Create model
        model, expressions =
            TulipaEnergyModel.create_model(connection, variables, constraints, profiles)

        # Solve model
        TulipaEnergyModel.solve_model(model)
        TulipaEnergyModel.save_solution!(
            connection,
            model,
            variables,
            constraints;
            compute_duals = true,
        )
        output_dir = mktempdir()
        TulipaEnergyModel.export_solution_to_csv_files(output_dir, connection)
        return true
    end
end

@testitem "Test pipeline from beginning to end without EnergyProblem struct - Tiny" setup =
    [CommonSetup, PipelineSetup] tags = [:integration, :pipeline, :fast] begin
    @test run_full_pipeline_test("Tiny")
end

@testitem "Test pipeline from beginning to end without EnergyProblem struct - Norse" setup =
    [CommonSetup, PipelineSetup] tags = [:integration, :pipeline, :fast] begin
    @test run_full_pipeline_test("Norse")
end

@testitem "Test pipeline from beginning to end without EnergyProblem struct - Variable Resolution" setup =
    [CommonSetup, PipelineSetup] tags = [:integration, :pipeline, :fast] begin
    @test run_full_pipeline_test("Variable Resolution")
end

@testitem "Test pipeline from beginning to end without EnergyProblem struct - Multi-year Investments" setup =
    [CommonSetup, PipelineSetup] tags = [:integration, :pipeline, :fast] begin
    @test run_full_pipeline_test("Multi-year Investments")
end

@testitem "Test pipeline starting with simplest data and using populate_with_defaults!" setup =
    [CommonSetup, TestData] tags = [:integration, :pipeline, :fast] begin
    # Most basic version of data
    connection = _create_connection_from_dict(TestData.simplest_data)

    # Fix missing columns
    TulipaEnergyModel.populate_with_defaults!(connection)

    # Test that it doesn't fail
    energy_problem =
        TulipaEnergyModel.run_scenario(connection; show_log = :none, output_folder = mktempdir())
end
