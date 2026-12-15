"""
    add_demand_response_variables!(connection, model, variables)

Creates nonnegative demand increase and decrease variables for each DR-enabled
consumer time block.
"""
function add_demand_response_variables!(connection, model, variables)
    dr_demand_increase_indices = variables[:dr_demand_increase].indices
    dr_demand_decrease_indices = variables[:dr_demand_decrease].indices

    variables[:dr_demand_increase].container = [
        @variable(
            model,
            lower_bound = 0.0,
            base_name = "dr_demand_increase[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
        ) for row in dr_demand_increase_indices
    ]

    variables[:dr_demand_decrease].container = [
        @variable(
            model,
            lower_bound = 0.0,
            base_name = "dr_demand_decrease[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
        ) for row in dr_demand_decrease_indices
    ]

    variables[:dr_saturation].container = [
        @variable(
            model,
            base_name = "dr_saturation[$(row.asset),$(row.milestone_year),$(row.rep_period),$(row.time_block_start):$(row.time_block_end)]"
        ) for row in variables[:dr_saturation].indices
    ]

    return
end
