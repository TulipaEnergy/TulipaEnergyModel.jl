@testitem "Ramping constraint ids follow the time blocks of each asset" setup = [CommonSetup] tags =
    [:unit, :fast] begin
    # The ramping constraints use id - 1 as the previous time block of the same asset, milestone
    # year and representative period. This checks that the ids of the ramping tables follow that order.
    connection = DBInterface.connect(DuckDB.DB)
    _read_csv_folder(connection, joinpath(INPUT_FOLDER, "UC-ramping"))
    TulipaEnergyModel.EnergyProblem(connection)

    checked_tables = String[]
    for table_name in (
        "cons_max_ramp_with_unit_commitment",
        "cons_max_ramp_without_unit_commitment_aggregated_vintage_method",
        "cons_max_ramp_without_unit_commitment_compact_vintage_method",
    )
        rows = collect(
            DuckDB.query(
                connection,
                "SELECT id, asset, milestone_year, rep_period, time_block_start, time_block_end
                FROM $table_name
                ORDER BY id",
            ),
        )
        # Not every ramping table has rows in this case study, e.g., the compact vintage method
        isempty(rows) && continue
        push!(checked_tables, table_name)
        @test [row.id for row in rows] == 1:length(rows)
        @test rows[1].time_block_start == 1
        for (previous, row) in zip(rows[1:(end-1)], rows[2:end])
            row.time_block_start == 1 && continue
            @test (previous.asset, previous.milestone_year, previous.rep_period) ==
                  (row.asset, row.milestone_year, row.rep_period)
            @test previous.time_block_end == row.time_block_start - 1
        end
    end
    @test !isempty(checked_tables)
end
