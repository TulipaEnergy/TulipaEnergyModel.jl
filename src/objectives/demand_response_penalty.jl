"""
    _add_demand_response_shifting_cost!(connection, model, expressions, objective_expr, lambda)

Add the expected cost of upward demand shifts to the objective by weighting
each scenario cost expression by its probability.
"""
function _add_demand_response_shifting_cost!(connection, model, expressions, objective_expr, lambda)
    expr = expressions[:demand_response_shifting_cost_per_scenario]

    @expression(
        model,
        demand_response_shifting_cost,
        sum(row.probability * expr.expressions[:cost][row.id::Int64] for row in expr.indices),
    )
    _add_to_objective!(
        connection,
        objective_expr,
        "demand_response_shifting_cost",
        (1 - lambda) * demand_response_shifting_cost,
    )

    return nothing
end
