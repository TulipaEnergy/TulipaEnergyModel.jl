# [The Basics](@id basic-example)

Welcome to the first tutorial, here you will learn the basics of how to run TulipaEnergyModel. Good luck! 🌷

## Load data and run Tulipa

If you have not done so already, please follow the steps in the pre-tutorial first.
You should have a VS Code project set up before starting this tutorial.

Ensure you are using the necessary packages by running the lines below:

```@example basic
import TulipaIO as TIO
import TulipaEnergyModel as TEM
using DuckDB
using DataFrames
using Plots
```

!!! tip
    Follow along in this section, copy-pasting into your my_workflow.jl file.\
    In VS Code, you can press (CTRL+ENTER) to run the current line,\
    (SHIFT+ENTER) to run the current line and go to the next line.\
    To run multiple lines together, you need to highlight the part you want to run first,\
    and then hit (CTRL+ENTER) or (SHIFT+ENTER).\
    Or paste everything and press the run arrow (top right in VS Code) to run the entire file.

We need to create a connection to DuckDB and point to the input and output folders:

```@example basic
input_dir = joinpath(@__DIR__, "my-awesome-energy-system/tutorial-1")
output_dir = tempdir()
connection = DBInterface.connect(DuckDB.DB)
```

Here we create a temporary directory for the output. But, you can point to any directory you want. But! remember that if the output directory does not exist yet, you need to create the 'results' folder, otherwise it will error later.

!!! tip
    You can make an output directory in julia using the mkpath function:
    ```julia
    mkpath(output_dir)
    ```

Let's use TulipaIO to read the files and list them:

```@example basic
TIO.read_csv_folder(connection, input_dir)

TIO.show_tables(connection)  # View all the table names in the DuckDB connection
# If your output window isn't large enough, it'll be cut-off
# Just expand the window and rerun the line
```

Now try viewing a specific table:

```@example basic
TIO.get_table(connection, "asset") # Or any other table name
```

Add any missing columns and fill them with defaults:

```@example basic
TEM.populate_with_defaults!(connection)

# Explore the tables in DuckDB (again)
TIO.get_table(connection, "asset")
# Notice there are now a lot of new columns filled with default values
```

Run, baby run!

```@example basic
energy_problem =
    TEM.run_scenario(connection; output_folder=output_dir, show_log = :none)
```

## Explore the results

*Which files were created in the output folder?*\
Take a minute to explore them.

Because we specified an output folder to run_scenario, it automatically exported the CSVs.\
But instead of exporting, you can also explore results in Julia!

### Basic Plots in Julia

Take a look at the electricity production from the "wind" asset that flows to the "e_demand" asset:

```@example basic
using DataFrames
using Plots

flows = TIO.get_table(connection, "var_flow") # Put the "var_flow" table from DuckDB into a Julia dataframe called "flows"

from_asset = "wind"
to_asset = "e_demand"
year = 2030
rep_period = 1


filtered_flow = filter(
    row ->
        row.from_asset == from_asset &&
            row.to_asset == to_asset &&
            row.milestone_year == year &&
            row.rep_period == rep_period,
    flows,
)

plot(
    filtered_flow.time_block_start,
    filtered_flow.solution;
    label=string(from_asset, " -> ", to_asset),
    xlabel="Hour",
    ylabel="[GWh]",
    #dpi=600, # uncomment this line to save the plot in high resolution
)
```

For the prices, work with the dual of the constraint.

```@example basic
balance = TIO.get_table(connection, "cons_balance_consumer")

asset = "e_demand"
year = 2030
rep_period = 1

filtered_asset = filter(
    row ->
        row.asset == asset &&
            row.milestone_year == year &&
            row.rep_period == rep_period,
    balance,
)

plot(
    filtered_asset.time_block_start,
    filtered_asset.dual_balance_consumer;
    label=string(from_asset, " -> ", to_asset),
    xlabel="Hour",
    ylabel="[M€/GWh]",
    ylims=(0,0.2),
    #dpi=600, # uncomment this line to save the plot in high resolution
)
```

!!! info "Test Your Knowledge"
    Inspect the prices in the plot. Notice how the prices mostly match the operational costs of the dispatchable assets. However, there is an outlier. Can you explain the prices of 0.1538462 M€/GWh in the e_demand? Hint: consider the interlinkage between hydrogen and electricity demand

Another important aspect to consider is that we are currently not allowing the model to invest in any of the technologies. It has to solve the energy problem with the currently allocated capacities. There is a column in the `asset-milestone.csv` file that requires true or false values for whether an asset is investable or not. Try changing the value in this column for the wind asset to true and run the model again. What differences do you see?
