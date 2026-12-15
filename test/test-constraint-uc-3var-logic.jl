@testsnippet UC3varLogicSetup begin
    using TulipaClustering: TulipaClustering as TC

    function create_uc_3var_problem()
        tulipa = TB.TulipaData()
        for (asset, vintage_method) in (
            ("input_1", "aggregated"),
            ("input_2", "compact_profiles"),
            ("death_star", "aggregated"),
        )
            TB.add_asset!(
                tulipa,
                asset,
                :conversion;
                vintage_method,
                unit_commitment = "3var",
                unit_commitment_integer = true,
                initial_units = 1.0,
            )
            TB.attach_profile!(tulipa, asset, :availability, 2050, ones(7))
        end

        connection = TB.create_connection(tulipa, TEM.schema)
        layout = TC.ProfilesTableLayout(; year = :milestone_year)
        TC.dummy_cluster!(connection; layout)
        TEM.populate_with_defaults!(connection)
        energy_problem = TEM.EnergyProblem(connection)
        TEM.create_model!(energy_problem)

        return energy_problem
    end
end

@testitem "Test unit-commitment 3var logic constraint" setup = [CommonSetup, UC3varLogicSetup] tags =
    [:unit, :validation, :fast] begin
    energy_problem = create_uc_3var_problem()
    model = energy_problem.model
    var_units_on = energy_problem.variables[:units_on].container
    var_start_up = energy_problem.variables[:start_up].container
    var_shut_down = energy_problem.variables[:shut_down].container
    blocks = (1:7, 8:14, 15:21)

    expected_logic = [
        if i == first(block)
            JuMP.@build_constraint(
                var_units_on[i] - var_units_on[last(block)] == var_start_up[i] - var_shut_down[i]
            )
        else
            JuMP.@build_constraint(
                var_units_on[i] - var_units_on[i-1] == var_start_up[i] - var_shut_down[i]
            )
        end for block in blocks for i in block
    ]

    @test _is_constraint_equal(expected_logic, _get_cons_object(model, :unit_commitment_logic))
end
