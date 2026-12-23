using BenchmarkTools: @benchmark
using InteractiveUtils: code_warntype
using Statistics: median
using TulipaEnergyModel: TulipaEnergyModel as TEM

include("../benchmarks.jl")

function benchmark_ramping_build(input_folder; samples = 5)
    problem = create_model_setup(input_folder)
    TEM.create_model!(problem; show_log = :none)
    println("Variables: ", TEM.JuMP.num_variables(problem.model))
    println(
        "Constraints: ",
        TEM.JuMP.num_constraints(problem.model; count_variable_in_set_constraints = true),
    )
    for name in (
        :max_ramp_with_unit_commitment,
        :max_ramp_without_unit_commitment_aggregated_vintage_method,
        :max_ramp_without_unit_commitment_compact_vintage_method,
    )
        println(name, ": ", problem.constraints[name].num_rows, " rows")
    end
    code_warntype(
        TEM._ramping_profile_times_capacity,
        Tuple{TEM.DuckDB.QueryResult,TEM.ProfileLookup,Type{Float64}},
    )
    problem = nothing
    GC.gc()

    ramp_times = Float64[]
    ramp_bytes = Int[]
    timer_outputs = parentmodule(TEM.TimerOutput)
    function build_and_record!(problem)
        TEM.reset_timer!(TEM.to)
        TEM.create_model!(problem; show_log = :none)
        ramp_timer = TEM.to["create_model"]["add_ramping_constraints!"]
        push!(ramp_times, timer_outputs.time(ramp_timer) / 1e6)
        push!(ramp_bytes, timer_outputs.allocated(ramp_timer))
        return nothing
    end
    trial =
        @benchmark $build_and_record!(problem) setup = (problem = create_model_setup($input_folder)) samples =
            samples evals = 1 seconds = 86400
    println("Full model construction: ", median(trial))
    # BenchmarkTools records one warm-up evaluation before the measured samples.
    println("Ramping median (ms): ", median(ramp_times[2:end]))
    println("Ramping median (bytes): ", median(ramp_bytes[2:end]))
    return nothing
end

for name in (isempty(ARGS) ? ["UC-ramping", "Norse"] : ARGS)
    input_folder = if name == "EU"
        joinpath(@__DIR__, "..", "EU")
    else
        joinpath(@__DIR__, "..", "..", "test", "inputs", name)
    end
    println("\nDataset: ", name)
    benchmark_ramping_build(input_folder)
end
