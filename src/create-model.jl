"""
    create_model!(energy_problem; kwargs...)

Create the internal model of a [`TulipaEnergyModel.EnergyProblem`](@ref).
Any keyword argument will be passed to the underlying [`create_model`](@ref).
     Set `show_log = :none` to silence progress logging, `:minimal` for
     lifecycle logging, or `:detailed` for model-construction logging.
"""
function create_model!(energy_problem; show_log = :minimal, kwargs...)
    _validate_show_log(show_log)
    _log_detailed(show_log, "[$(timestamp())] Creating optimization model")
    energy_problem.model, energy_problem.expressions = @timeit to "create_model" create_model(
        energy_problem.db_connection,
        energy_problem.variables,
        energy_problem.constraints,
        energy_problem.profiles;
        show_log = show_log,
        kwargs...,
    )
    energy_problem.termination_status = JuMP.OPTIMIZE_NOT_CALLED
    energy_problem.solved = false
    energy_problem.objective_value = NaN

    return energy_problem
end

"""
    model, expressions = create_model(
        connection,
        variables,
        constraints,
        profiles;
        optimizer = HiGHS.Optimizer,
        optimizer_parameters = default_parameters(optimizer),
        model_file_name = "",
        enable_names = true
        direct_model = false,
        show_log = :minimal,
    )

Create the energy model manually. We recommend using [`create_model!`](@ref) instead.

The `optimizer` argument should be an MILP solver from the JuMP
list of [supported solvers](https://jump.dev/JuMP.jl/stable/installation/#Supported-solvers).
By default we use HiGHS.

The keyword argument `optimizer_parameters` should be passed as a dictionary of `key => value` pairs.
These can be created manually, obtained using [`default_parameters`](@ref), or read from a file
using [`read_parameters_from_file`](@ref).

```julia
parameters = Dict{String,Any}("presolve" => "on", "time_limit" => 60.0, "output_flag" => true)
solve_model(model; optimizer = HiGHS.Optimizer, optimizer_parameters = parameters)
```

Set `enable_names = false` to avoid assigning names to variables and constraints, which improves speed but reduces the readability of log messages.
For more information, see [`JuMP.set_string_names_on_creation`](https://jump.dev/JuMP.jl/stable/api/JuMP/#set_string_names_on_creation).

Set `direct_model = true` to create a JuMP `direct_model` using `optimizer_with_attributes`, which has memory improvements.
For more information, see [`JuMP.direct_model`](https://jump.dev/JuMP.jl/stable/api/JuMP/#direct_model).

Set `show_log = :none` to silence progress logging, `:minimal` for lifecycle
logging, or `:detailed` for model-construction logging.

"""
function create_model(
    connection,
    variables,
    constraints,
    profiles;
    optimizer = HiGHS.Optimizer,
    optimizer_parameters = default_parameters(optimizer),
    model_file_name = "",
    enable_names = true,
    direct_model = false,
    rolling_horizon = false,
    rolling_horizon_window_length = 0,
    show_log = :minimal,
)
    _validate_show_log(show_log)
    _log_detailed(show_log, "[$(timestamp())] Preparing optimization model")
    if rolling_horizon
        @assert rolling_horizon_window_length > 0
    end

    ## Optimizer
    optimizer_with_attributes = if rolling_horizon
        JuMP.optimizer_with_attributes(() -> POI.Optimizer(optimizer()), optimizer_parameters...)
    else
        JuMP.optimizer_with_attributes(optimizer, optimizer_parameters...)
    end

    ## Model
    if direct_model
        model = JuMP.direct_model(optimizer_with_attributes)
    else
        model = JuMP.Model(optimizer_with_attributes)
    end

    JuMP.set_string_names_on_creation(model, enable_names)

    # Cleanup temporary t_grouped_% tables so they don't conflict with future ones
    # t_grouped_% are special because they are created inside the `add_expression_terms_rep_period_constraints`
    # and reused if they exist. It's easier to delete them if they exist,
    # instead of keeping track of their existence in a possible exception state.
    for row in DuckDB.query(connection, "FROM duckdb_tables() WHERE table_name LIKE 't_grouped_%'")
        DuckDB.query(connection, "DROP TABLE $(row.table_name)")
    end

    ## Model Parameters
    _log_detailed(show_log, "[$(timestamp())] Preparing model parameters")
    @timeit to "get_model_parameters!" model_parameters = get_model_parameters(connection)

    ## Variables
    _log_detailed(show_log, "[$(timestamp())] Adding flow variables")
    @timeit to "add_flow_variables!" add_flow_variables!(connection, model, variables)
    _log_detailed(show_log, "[$(timestamp())] Adding vintage flow variables")
    @timeit to "add_vintage_flow_variables!" add_vintage_flow_variables!(
        connection,
        model,
        variables,
    )
    _log_detailed(show_log, "[$(timestamp())] Adding investment variables")
    @timeit to "add_investment_variables!" add_investment_variables!(model, variables)
    _log_detailed(show_log, "[$(timestamp())] Adding decommission variables")
    @timeit to "add_decommission_variables!" add_decommission_variables!(model, variables)
    _log_detailed(show_log, "[$(timestamp())] Adding unit commitment variables")
    @timeit to "add_unit_commitment_variables!" add_unit_commitment_variables!(model, variables)
    _log_detailed(show_log, "[$(timestamp())] Adding start-up and shut-down variables")
    @timeit to "add_start_up_and_shut_down_variables!" add_start_up_and_shut_down_variables!(
        model,
        variables,
    )
    _log_detailed(show_log, "[$(timestamp())] Adding power flow variables")
    @timeit to "add_power_flow_variables!" add_power_flow_variables!(model, variables)
    _log_detailed(show_log, "[$(timestamp())] Adding storage variables")
    @timeit to "add_storage_variables!" add_storage_variables!(connection, model, variables)
    @timeit to "add_demand_response_variables!" add_demand_response_variables!(
        connection,
        model,
        variables,
    )
    _log_detailed(show_log, "[$(timestamp())] Adding conditional value-at-risk variables")
    @timeit to "add_conditional_value_at_risk_variables!" add_conditional_value_at_risk_variables!(
        model,
        variables,
    )
    _log_detailed(show_log, "[$(timestamp())] Adding expressions to constraints")
    @timeit to "add_expressions_to_constraints!" add_expressions_to_constraints!(
        connection,
        variables,
        constraints,
    )

    ## Expressions
    _log_detailed(show_log, "[$(timestamp())] Creating model expressions")
    expressions = Dict{Symbol,TulipaExpression}()

    ## Expressions for multi-year investment
    _log_detailed(show_log, "[$(timestamp())] Creating multi-year expressions")
    @timeit to "create_multi_year_expressions!" create_multi_year_expressions!(
        connection,
        model,
        variables,
        expressions,
    )

    ## Expressions for storage assets
    _log_detailed(show_log, "[$(timestamp())] Adding storage expressions")
    @timeit to "add_storage_expressions!" add_storage_expressions!(connection, model, expressions)

    ## Rolling Horizon Parameters
    if rolling_horizon
        add_rolling_horizon_parameters!(
            connection,
            model,
            variables,
            profiles,
            rolling_horizon_window_length,
        )
    end

    ## Tables for the objective function
    _log_detailed(show_log, "[$(timestamp())] Preparing objective tables")
    @timeit to "prepare_objective_tables!" prepare_objective_tables!(connection, model_parameters)

    ## Expressions for operational costs
    _log_detailed(show_log, "[$(timestamp())] Adding operational cost expressions")
    @timeit to "add_operational_cost_expressions!" add_operational_cost_expressions!(
        connection,
        model,
        variables,
        expressions,
        profiles,
    )

    ## Expressions for the objective function
    _log_detailed(show_log, "[$(timestamp())] Adding objective")
    @timeit to "add_objective!" add_objective!(
        connection,
        model,
        variables,
        expressions,
        model_parameters,
    )

    ## Expressions for the scenario tail excess (conditional value at risk constraints)
    _log_detailed(show_log, "[$(timestamp())] Adding scenario tail excess expressions")
    @timeit to "add_scenario_tail_excess_expressions!" add_scenario_tail_excess_expressions!(
        connection,
        model,
        variables,
        expressions,
    )

    ## Constraints
    _log_detailed(show_log, "[$(timestamp())] Adding capacity constraints")
    @timeit to "add_capacity_constraints!" add_capacity_constraints!(
        connection,
        model,
        expressions,
        constraints,
        profiles,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding energy constraints")
    @timeit to "add_energy_constraints!" add_energy_constraints!(
        connection,
        model,
        constraints,
        profiles,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding consumer constraints")
    @timeit to "add_consumer_constraints!" add_consumer_constraints!(
        connection,
        model,
        variables,
        constraints,
        profiles,
    )

    @timeit to "add_demand_response_constraints!" add_demand_response_constraints!(
        connection,
        model,
        variables,
        constraints,
        profiles,
    )
    _log_detailed(show_log, "[$(timestamp())] Adding storage constraints")
    @timeit to "add_storage_constraints!" add_storage_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints,
        profiles;
        rolling_horizon,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding conversion constraints")
    @timeit to "add_conversion_constraints!" add_conversion_constraints!(
        connection,
        model,
        constraints,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding transport constraints")
    @timeit to "add_transport_constraints!" add_transport_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints,
        profiles,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding investment group constraints")
    @timeit to "add_investment_group_constraints!" add_investment_group_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding available asset units constraints")
    @timeit to "add_available_asset_units_constraints!" add_available_asset_units_constraints!(
        connection,
        model,
        expressions,
        constraints,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding ramping constraints")
    @timeit to "add_ramping_constraints!" add_ramping_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints,
        profiles;
        rolling_horizon,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding minimum output flow constraints")
    @timeit to "add_min_output_flow_without_unit_commitment_constraints!" add_min_output_flow_without_unit_commitment_constraints!(
        connection,
        model,
        expressions,
        constraints,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding flow relationship constraints")
    @timeit to "add_flows_relationships_constraints!" add_flows_relationships_constraints!(
        connection,
        model,
        variables,
        constraints,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding DC power flow constraints")
    @timeit to "add_dc_power_flow_constraints!" add_dc_power_flow_constraints!(
        connection,
        model,
        variables,
        constraints,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding vintage flow sum constraints")
    @timeit to "add_vintage_flow_sum_constraints!" add_vintage_flow_sum_constraints!(
        connection,
        model,
        variables,
        constraints,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding unit commitment logic constraints")
    @timeit to "add_uc_logic_constraints!" add_uc_logic_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints;
        rolling_horizon,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding scenario tail excess constraints")
    @timeit to "add_scenario_tail_excess_constraints!" add_scenario_tail_excess_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding minimum up time constraints")
    @timeit to "add_minimum_up_time_constraints!" add_minimum_up_time_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints;
        rolling_horizon,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding maximum up time constraints")
    @timeit to "add_maximum_up_time_constraints!" add_maximum_up_time_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints;
        rolling_horizon,
    )

    _log_detailed(show_log, "[$(timestamp())] Adding minimum down time constraints")
    @timeit to "add_minimum_down_time_constraints!" add_minimum_down_time_constraints!(
        connection,
        model,
        variables,
        expressions,
        constraints;
        rolling_horizon,
    )

    if model_file_name != ""
        _log_detailed(show_log, "[$(timestamp())] Writing model file to $model_file_name")
        @timeit to "save model file" JuMP.write_to_file(model, model_file_name)
    end

    _log_detailed(show_log, "[$(timestamp())] Optimization model creation finished")
    return model, expressions
end
