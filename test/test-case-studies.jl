@testitem "Norse Case Study" setup = [CommonSetup] tags = [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "Norse")
    parameters_dict = Dict(
        HiGHS.Optimizer => Dict("mip_rel_gap" => 0.01, "output_flag" => false),
        # TODO: Find a different way to test parameters of GLPK
        # Removing because it's finding bad bases (ill-conditioned) randomly
        # GLPK.Optimizer => Dict("mip_gap" => 0.01, "msg_lev" => 0, "presolve" => GLPK.GLP_ON),
    )
    for (optimizer, optimizer_parameters) in parameters_dict
        connection = DBInterface.connect(DuckDB.DB)
        _read_csv_folder(connection, dir)
        energy_problem = TulipaEnergyModel.run_scenario(
            connection;
            optimizer,
            optimizer_parameters,
            show_log = :none,
        )
        @test JuMP.is_solved_and_feasible(energy_problem.model)
    end
end

@testitem "Tiny Case Study" setup = [CommonSetup] tags = [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "Tiny")
    optimizer_list = [HiGHS.Optimizer, GLPK.Optimizer]
    for optimizer in optimizer_list
        connection = DBInterface.connect(DuckDB.DB)
        _read_csv_folder(connection, dir)
        energy_problem = TulipaEnergyModel.run_scenario(connection; optimizer, show_log = :none)
        @test energy_problem.objective_value ≈ 0.27806719298 rtol = 1e-8
        # populate_with_defaults shouldn't change the solution
        TulipaEnergyModel.populate_with_defaults!(connection)
        energy_problem = TulipaEnergyModel.run_scenario(connection; optimizer, show_log = :none)
        @test energy_problem.objective_value ≈ 0.27806719298 rtol = 1e-8
    end
end

@testitem "Tinier Case Study" setup = [CommonSetup] tags = [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "Tinier")
    connection = DBInterface.connect(DuckDB.DB)
    TulipaIO.read_csv_folder(connection, dir)
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.27806719298 rtol = 1e-8
    # populate_with_defaults shouldn't change the solution
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.27806719298 rtol = 1e-8
end

@testitem "Storage Assets Case Study" setup = [CommonSetup] tags =
    [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "Storage")
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, dir)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.004498400658 atol = 1e-11
    @test only(
        DuckDB.query(
            connection,
            "SELECT COUNT(*) AS n FROM duckdb_tables() WHERE table_name = 'var_storage_level_inter_period'",
        ),
    ).n == 1
    # populate_with_defaults shouldn't change the solution
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.004498400658 atol = 1e-11
end

@testitem "UC ramping Case Study" setup = [CommonSetup] tags = [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "UC-ramping")
    optimizer = HiGHS.Optimizer
    optimizer_parameters =
        Dict("output_flag" => false, "mip_rel_gap" => 0.0, "mip_feasibility_tolerance" => 1e-5)
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, dir)
    energy_problem = TulipaEnergyModel.run_scenario(
        connection;
        optimizer,
        optimizer_parameters,
        show_log = :none,
    )
    @test energy_problem.objective_value ≈ 0.30241952581 atol = 1e-11
    # populate_with_defaults shouldn't change the solution
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem = TulipaEnergyModel.run_scenario(
        connection;
        optimizer,
        optimizer_parameters,
        show_log = :none,
    )
    @test energy_problem.objective_value ≈ 0.30241952581 atol = 1e-11
end

@testitem "UC ramping Case Study with ramping ids not in time order" setup = [CommonSetup] tags =
    [:case_study, :integration, :slow] begin
    # On large instances, DuckDB may assign the ramping constraint ids in any order,
    # which must not change the solution.
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "UC-ramping"))
    energy_problem = TulipaEnergyModel.EnergyProblem(connection; show_log = :none)
    _reverse_ramping_constraint_ids!(connection)
    TulipaEnergyModel.create_model!(
        energy_problem;
        optimizer = HiGHS.Optimizer,
        optimizer_parameters = Dict(
            "output_flag" => false,
            "mip_rel_gap" => 0.0,
            "mip_feasibility_tolerance" => 1e-5,
        ),
        show_log = :none,
    )
    TulipaEnergyModel.solve_model!(energy_problem)
    @test energy_problem.objective_value ≈ 0.30241952581 atol = 1e-11
end

@testitem "Tiny Variable Resolution Case Study" setup = [CommonSetup] tags =
    [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "Variable Resolution")
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, dir)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.00002845872 atol = 1e-11
    # populate_with_defaults shouldn't change the solution
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.00002845872 atol = 1e-11
end

@testitem "Multi-year Case Study" setup = [CommonSetup] tags = [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "Multi-year Investments")
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, dir)
    optimizer_parameters = Dict("mip_rel_gap" => 0.0, "output_flag" => false)
    energy_problem =
        TulipaEnergyModel.run_scenario(connection; optimizer_parameters, show_log = :none)
    @test energy_problem.objective_value ≈ 4.63370287318 atol = 1e-11
    # populate_with_defaults shouldn't change the solution
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem =
        TulipaEnergyModel.run_scenario(connection; optimizer_parameters, show_log = :none)
    @test energy_problem.objective_value ≈ 4.63370287318 atol = 1e-11
end

@testitem "Power Flow Case Study" setup = [CommonSetup] tags = [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "Power-flow")
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, dir)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.41748699986 atol = 1e-11
    # populate_with_defaults shouldn't change the solution
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.41748699986 atol = 1e-11
end

@testitem "Multiple Inputs Multiple Outputs Case Study" setup = [CommonSetup] tags =
    [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "MIMO")
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, dir)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.08936063814 atol = 1e-11
    # populate_with_defaults shouldn't change the solution
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.08936063814 atol = 1e-11
end

@testitem "Two-stage Stochastic Optimization Cross Scenario Case Study" setup = [CommonSetup] tags =
    [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "TwoStage-StochOpt RPs cross Scenario")
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, dir)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 10488.05237910485 rtol = 1e-12
    # populate_with_defaults shouldn't change the solution
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 10488.05237910485 rtol = 1e-12
end

@testitem "Two-stage Stochastic Optimization Per Scenario Case Study" setup = [CommonSetup] tags =
    [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "TwoStage-StochOpt RPs per Scenario")
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, dir)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 11904.85842581369 rtol = 1e-12
    # populate_with_defaults shouldn't change the solution
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 11904.85842581369 rtol = 1e-12
end

@testitem "CVaR Case Study" setup = [CommonSetup] tags = [:case_study, :integration, :slow, :cvar] begin
    dir = joinpath(INPUT_FOLDER, "CVaR")
    connection = DBInterface.connect(DuckDB.DB)
    TulipaIO.read_csv_folder(connection, dir)
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.03105 atol = 1e-11
    # CVaR variables and constraints should be created (lambda > 0, n_scenarios > 1)
    @test haskey(energy_problem.model, :conditional_value_at_risk_term)
    @test !isempty(energy_problem.variables[:value_at_risk_threshold_mu].container)
    @test !isempty(energy_problem.variables[:tail_excess_slack_xi].container)
    # populate_with_defaults shouldn't change the solution
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.03105 atol = 1e-11
end

@testitem "Rolling horizon Case Study" setup = [CommonSetup] tags =
    [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "Rolling Horizon")
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, dir)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.4108739 rtol = 1e-5
    # populate_with_defaults shouldn't change the solution
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ 0.4108739 rtol = 1e-5

    # We only check the rolling horizon objectives since we cannot easily obtain
    # the objective of the full problem
    expected_objective_values =
        [0.103424, 0.1208936, 0.109303, 0.108443, 0.1234104, 0.1377682, 0.1185066]

    energy_problem = TulipaEnergyModel.run_rolling_horizon(
        connection,
        24,
        48;
        optimizer_parameters = Dict(
            "mip_rel_gap" => 0.0,
            "output_flag" => false,
            "primal_feasibility_tolerance" => 1e-9,
            "dual_feasibility_tolerance" => 1e-9,
            "mip_feasibility_tolerance" => 1e-9,
        ),
        show_log = :none,
    )
    for row in DuckDB.query(connection, "FROM rolling_horizon_window")
        @test row.objective_value ≈ expected_objective_values[row.id] rtol = 1e-5
    end

    io = IOBuffer()
    print(io, energy_problem)
    @test split(String(take!(io))) ==
          split(read("io-outputs/energy-problem-rolling-horizon.txt", String))
end

@testitem "Infeasible Case Study" setup = [CommonSetup] tags = [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "Tiny")
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, dir)
    # Make it infeasible
    DuckDB.execute(
        connection,
        "UPDATE asset_milestone
            SET peak_demand = 1.2
            WHERE
                asset = 'demand'
                AND milestone_year = 2030
        ",
    )
    DuckDB.execute(
        connection,
        "UPDATE asset_commission
            SET investment_max_limit = 0.001
        ",
    )
    energy_problem = TulipaEnergyModel.EnergyProblem(connection)
    TulipaEnergyModel.create_model!(energy_problem)
    @test_logs (:warn, "Model status different from optimal") TulipaEnergyModel.solve_model!(
        energy_problem;
    )
    @test energy_problem.termination_status == JuMP.INFEASIBLE
    io = IOBuffer()
    print(io, energy_problem)
    @test split(String(take!(io))) ==
          split(read("io-outputs/energy-problem-model-infeasible.txt", String))

    # Test that export solution warning is present in logs
    output_folder = mktempdir()
    @test_logs (:warn, "The energy problem has not been solved yet. Skipping export solution.") match_mode =
        :any TulipaEnergyModel.run_scenario(connection; output_folder)
end

@testitem "DEMOSES 7 bids 1 day Case Study" setup = [CommonSetup] tags =
    [:case_study, :integration, :slow] begin
    dir = joinpath(INPUT_FOLDER, "DEMOSES-bids-7bids-1hour")

    connection = DBInterface.connect(DuckDB.DB)
    TulipaIO.read_csv_folder(connection, dir)

    # Populating with defaults is expected, as these
    TulipaEnergyModel.populate_with_defaults!(connection)
    energy_problem = TulipaEnergyModel.run_scenario(connection; show_log = :none)
    @test energy_problem.objective_value ≈ -0.000404 rtol = 1e-8
end
