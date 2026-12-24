# [Concepts](@id concepts)

```@contents
Pages = ["30-concepts.md"]
Depth = [2, 3]
```

## [Summary](@id concepts-summary)

_TulipaEnergyModel.jl_ uses two fundamental building blocks as the foundation of the optimization model:

- **Assets**: representation of a physical asset that can produce, consume, balance, store, or convert energy. Some examples of what these assets can represent are:
  - Producer: e.g., wind turbine, solar panel
  - Consumer: e.g., electricity demand, heat demand, energy balance
    - Note that a consumer can have 0 demand and serve as a balance asset
  - Storage: e.g., battery, pumped-hydro storage
  - Conversion: e.g., power plants, electrolyzers
- **Flows**: connections between assets, e.g., pipelines, transmission lines, or simply the energy production that goes from one asset to another.

In a nutshell, the model guarantees a balance of energy for the various types of assets while considering the flow limits. It considers a set of [representative periods](@ref representative-periods) (e.g., days or weeks) for a given [timeframe](@ref timeframe) (e.g., a year) the user wants to analyze. Therefore, the model has two types of temporal (time) constraints to consider the different chronology characteristics of the assets:

- **Rep-period Constraints**: These constraints limit the asset or flow within a representative period. The rep-period constraints help to characterize the short-term operational dynamics of the assets. So far, the model considers balance and flow limitations within the representative period, as well as unit commitment and ramping. In the future, reserve constraints will also be included.
- **Inter-period Constraints**: These constraints combine the information of the representative periods and create limitations between them to recover chronological information across the whole timeframe. The inter-period constraints help to characterize the long-term operational dynamics of the assets (e.g., seasonality). So far, the model uses this type of constraint to model seasonal storage. Future developments will include, for example, maximum or minimum production/consumption for a year (or any timeframe).

!!! info "Are you into the math, objective function terms, and constraints?"
    The [`mathematical formulation`](@ref formulation) shows an overview of all the constraints and the variables in the model.

Another essential concept in the model is the [flexible time resolution](@ref flex-time-res), which allows for each asset to be considered in a single timestep (e.g., 1, 2, 3...) or in a range of timesteps (e.g., 1:3, meaning that the asset's variable represents the value of timesteps 1, 2, and 3). This concept allows the modeling of different dynamics depending on the asset; for instance, electricity assets can be modeled hourly, whereas hydrogen assets can be modeled in a 6-hour resolution (avoiding creating unnecessary constraints and variables).

The model also supports [multi-year investment modeling](@ref multi-year-investment-modeling), where investment decisions are made across multiple milestone years. This involves choosing a [vintage method](@ref vintage-modeling) that determines how units commissioned in different years are tracked in the model, and an [economic representation](@ref economic-representation) that accounts for the time value of money through discounting.

The following sections explain these concepts in more detail.

!!! info "Want to know more about the references used in this section?"
    Please visit the [scientific references](@ref scientific-refs) section for links to the papers that support this section.

## [Flexible Connection of Energy Assets](@id flex-asset-connection)

In energy system modeling, it is becoming common to have hybrid assets like `storage + renewable` (e.g., battery + solar), `electrolyzer + renewable` (e.g., electrolyzer + wind), or `renewable + hydro` (e.g., solar + hydro) that are located at the same site and share a common connection point to the grid. The standard method of modeling these assets requires extra variables and constraints for them to function correctly. For example, flows from the grid are not allowed, as they either avoid charging from the grid or require green hydrogen production. Therefore, hybrid connections typically require an additional node to regulate this connection with the grid.

The representation of the energy system in _TulipaEnergyModel.jl_ is based on [Graph Theory](https://en.wikipedia.org/wiki/Graph_theory), which deals with the connection between vertices by edges. This representation provides a more flexible framework to model energy _assets_ in the system as _vertices_ and _flows_ between energy assets as _edges_. By connecting assets directly to each other (i.e., without having a node in between), we reduce the number of variables and constraints needed to represent hybrid configurations, thus reducing the model size.

Consider the following example to demonstrate the benefits of using a graph theory approach. In the classic connection approach, the nodes play a crucial role in modeling. For instance, every asset must be connected to a node with balance constraints. When a storage asset and a renewable asset are in a hybrid connection like the one described before, a connection point is needed to connect the hybrid configuration to the rest of the system. Therefore, to consider the hybrid configuration of a storage asset and a renewable asset, we must introduce a node (i.e., a connection point) between these assets and the external power grid (i.e., a balance point), as shown in the following figure:

![Classic connection](./figs/flexible-connection-1.png)

In this system, the `phs` storage asset charges and discharges from the `connection point`, while the `wind` turbine produces power that goes directly to the `connection point`. This `connection point` is connected to the external power grid through a transmission line that leads to a `balance` consumer (0 demand) that connects to other assets. Essentially, the `connection point` acts as a balancing point for the assets in this hybrid configuration. Furthermore, these hybrid configurations impose an extra constraint to avoid storage charges from the power grid.

Let's consider the modeling approach in _TulipaEnergyModel.jl_. As nodes are no longer needed to connect assets, we can connect them directly to each other, as shown in the figure below:

![Flexible connection](./figs/flexible-connection-2.png)

By implementing this approach, we can reduce the number of variables and constraints involved. For example, the balance constraint in the intermediate node and the extra constraint to avoid the storage charging from the power grid are no longer needed. Additionally, we can eliminate the variable determining the flow between the intermediate node and the power grid, because the flow from `phs` to `balance` can directly link to the external grid. The section [`comparison of different modeling approaches`](@ref comparison) shows the quantification of these reductions.

This example of a `phs` and a `wind` asset is useful for illustrating the advantages of this modeling approach and will be reused in the following sections. However, please keep in mind that there are other applications of hybrid configurations, such as battery-solar, hydro-solar, and electrolyzer-wind.

### Additional explanation on transport flows

In _TulipaEnergyModel.jl_, flows can be both input/output flows and transport flows (i.e., where you model a transmission asset). In the above illustrative example, `wind-balance` is an energy output flow, representing the production from `wind` directly sent to `balance`. In this case, the flow has a direction from `wind` to `balance`. However, in principle, any flow can be a transport flow and by definition in _TulipaEnergyModel.jl_, transport flows are bidirectional.

Let's zoom in on the `phs-wind-balance` triangle and see what happens in the figure below. To the left, all three flows have transformed into transport flows, and they are now bidirectional. Flows can go towards `wind`, which can be counter-intuitive: what does it mean to have a producer receiving energy? Translating into a standard method may help the thinking, we are essentially modeling the case to the right. The producer cannot receive energy, but transport flows can pass through an extra node with a unidirectional flow from the producer. We reduce this unnecessary node, but the modeling problem is not changed.

![Flexible connection with transport flows](./figs/flexible-connection-3.png)

!!! warning "Be careful with the definition of flows"
    1. Although transport flows are bidirectional, they must be defined in a single direction. For example, a producer like wind can only have outgoing flows. Thus, the flow between `wind` and `balance` must be specified as the flow from `wind` to `balance`, with its sign allowed to be free.
    2. By having transport flows, we now model a different problem because flows can pass through `wind` following the direction from `balance` to `wind` to `phs`. However, this does not affect the unidirectional nature of charging by the flow from `wind` to `phs` and discharging by the flow from `phs` to `balance`, which remain fixed by the definition of the flows.

## [Flexible Time Resolution](@id flex-time-res)

One of the core features of _TulipaEnergyModel.jl_ is that it can handle different time resolutions on the assets and the flows. Typically, the time resolution in an energy model is hourly, like in the following figure where we have a 6-hour energy system:

![Hourly Time Resolution](./figs/variable-time-resolution-1.png)

Therefore, for this simple example, we can determine the number of constraints and variables in the optimization problem:

- _Number of variables_: 42 since we have six connections among assets (i.e., 6 flows x 6 hours = 36 variables) and one storage asset (i.e., 1 storage level x 6 h = 6 variables)
- _Number of constraints_: 72, which are:

  - 24 from the maximum output limit of the assets that produce, convert, or discharge energy (i.e., `H2`, `wind`, `ccgt`, and `phs`) for each hour (i.e., 4 assets x 6 h = 24 constraints)
  - 6 from the maximum input limit of the storage or charging limit for the `phs`
  - 6 from the maximum storage level limit for the `phs`
  - 12 from the import and export limits for the transmission line between the `balance` and the `demand`
  - 24 from the energy balance on the consumer, conversion, and storage assets (i.e., `demand`, `balance`, `ccgt`, and `phs`) for each hour (i.e., 4 assets x 6 h = 24 constraints)

Depending on the input data and the level of detail you want to model, hourly resolution in all the variables might not be necessary. _TulipaEnergyModel.jl_ can have different time resolutions for each asset and flow to simplify the optimization problem and approximate hourly representation. This feature is useful for large-scale energy systems that involve multiple sectors, as detailed granularity is not always necessary due to the unique temporal dynamics of each sector. For instance, we can use hourly resolution for the electricity sector and six-hour resolution for the hydrogen sector. We can couple multiple sectors, each with its own temporal resolution.

Let's explore the flexibility of time resolution with a few examples.

The following table shows the user input data for the definition of asset time resolution. Please note that the values presented in this example are just for illustrative purposes and do not represent a realistic case.

```@example print-partitions
using DataFrames # hide
using CSV # hide
input_asset_file = "../../test/inputs/Variable Resolution/assets-rep-periods-partitions.csv" # hide
assets = CSV.read(input_asset_file, DataFrame, header = 1) # hide
assets = assets[assets.asset .!= "wind", :] # hide
```

The table shows that the `H2` producer and the `phs` storage have a `uniform` definition of 6 hours. This definition means we want to represent the `H2` production profile and the storage level of the `phs` every six hours.

The same time resolution can be specified for the flows, for example (again, the values are for illustrative purposes and do not represent a realistic case):

```@example print-partitions
input_flow_file = "../../test/inputs/Variable Resolution/flows-rep-periods-partitions.csv" # hide
flows_partitions = CSV.read(input_flow_file, DataFrame, header = 1) # hide
```

The table shows a `uniform` definition for the flow from the hydrogen producer (`H2`) to the conversion asset (`ccgt`) of 6 hours, from the wind producer (`wind`) to the storage (`phs`) of 3 hours, and from the consumer (`balance`) to the consumer (`demand`) of 3 hours, too. In addition, the flow from the wind producer (`wind`) to the consumer (`balance`) is defined using the `math` specification of `1x2+1x4`, meaning that there are two time blocks, one of two hours (i.e., `1:2`) and another of four hours (i.e., `3:6`). Finally, the flow from the storage (`phs`) to the consumer (`balance`) is defined using the `math` specification of `1x4+1x2`, meaning that there are two time blocks, one of four hours (i.e., `1:4`) and another of two hours (i.e., `5:6`).

The following figure illustrates these definitions on the example system.

![Variable Time Resolution](./figs/variable-time-resolution-2.png)

So, let's recap:

- The hydrogen producer (`H2`) is in a 6-hour resolution represented by the range `1:6`, meaning that the balance of the hydrogen produced is for every 6 hours.
- The flow from the hydrogen producer to the ccgt power plant (`H2,ccgt`) is also in a 6-hour resolution `1:6`.
- The flow from the ccgt power plant to the balance (`ccgt, balance`) has hourly resolution `[1,2,3,4,5,6]`.
- The `ccgt` is a conversion plant that takes hydrogen to produce electricity. Since both sectors have different time resolutions, the energy balance in the conversion asset is defined in the lowest resolution connecting to the asset. In this case, the energy balance in the `ccgt` is defined every 6 hours, i.e., in the range `1:6`.
- The `wind` producer has an hourly profile of electricity production, so the resolution of the asset is hourly.
- The `wind` producer output has two connections, one to the `balance` and the other to the pumped-hydro storage (`phs`) with different resolutions:
  - The flow from the wind producer to the phs storage (`wind, phs`) has a uniform resolution of two blocks from hours 1 to 3 (i.e., `1:3`) and from hours 4 to 6 (i.e., `4:6`).
  - The flow from the wind producer to the balance (`wind, balance`) has a variable resolution of two blocks, too, but from hours 1 to 2 (i.e., `1:2`) and from hours 3 to 6 (i.e., `3:6`).
- The `phs` is in a 6-hour resolution represented by the range `1:6`, meaning the storage balance is determined every 6 hours.
- The flow from the phs to the balance (`phs, balance`) represents the discharge of the `phs`. This flow has a variable resolution of two blocks from hours 1 to 4 (i.e., `1:4`) and from hours 5 to 6 (i.e., `5:6`), which differs from the one defined for the charging flow from the `wind` asset.
- The `demand` consumption has hourly input data with one connection to the `balance`:
  - The flow from the balance to the demand (`balance, demand`) has a uniform resolution of 3 hours; therefore, it has two blocks, one from hours 1 to 3 (i.e., `1:3`) and the other from hours 4 to 6 (i.e., `4:6`).
- The `balance` integrates all the different assets with their different resolutions. The lowest resolution of all connections determines the balance equation for this asset. Therefore, the resulting resolution is into two blocks, one from hours 1 to 4 (i.e., `1:4`) and the other from hours 5 to 6 (i.e., `5:6`).

!!! tip "Fully flexible temporal resolution"
    This example demonstrates that different time resolutions can be assigned to each asset and flow in the model. Furthermore, the resolutions do not need to be multiples of one another or evenly distributed and they can vary throughout the time horizon.

The complete input data for this example can be found in the [variable resolution example](https://github.com/TulipaEnergy/TulipaEnergyModel.jl/tree/main/test/inputs/Variable%20Resolution).

See the [FFTR constraints table](@ref fftr-table) for a breakdown of how the constraints are constructed.

For this basic example, we can describe the balance and capacity constraints in the model. For the sake of simplicity, we consider only the rep-period constraints, the representative period index is dropped from the equations, and there are no investment variables in the equations.

### Energy Balance Constraints

In the following sections, we lay out all the balance constraints of this example.

#### Storage Balance

As shown in the table, the resolution of the storage balance is energy, which is calculated by _max(asset, min(incoming flows, outgoing flows))_. The resolutions of the incoming and outgoing flows of the storage are `1:3`, `4:6`, `1:4`, and `5:6`, resulting in a minimum resolution of 2. The resolution of the storage is 6. Then, _max(asset, min(incoming flows, outgoing flows))_ becomes _max(6, min(3, (4, 2)))_ which results in 6, and thus this balance is for every 6 hours. The charging and discharging flows are multiplied by their durations to account for the energy in the range `1:6`.

```math
\begin{aligned}
& \text{storage\_balance}_{\text{phs},1:6}: \\
& \qquad v^{\text{rep-period-storage}}_{\text{phs},1:6} = 3 \cdot p^{\text{eff}}_{(\text{wind},\text{phs})} \cdot v^{\text{flow}}_{(\text{wind},\text{phs}),1:3} + 3 \cdot p^{\text{eff}}_{(\text{wind},\text{phs})} \cdot v^{\text{flow}}_{(\text{wind},\text{phs}),4:6} \\
& \qquad \quad - \frac{4}{p^{\text{eff}}_{(\text{phs},\text{balance})}} \cdot v^{\text{flow}}_{(\text{phs},\text{balance}),1:4} - \frac{2}{p^{\text{eff}}_{(\text{phs},\text{balance})}} \cdot v^{\text{flow}}_{(\text{phs},\text{balance}),5:6} \\
\end{aligned}
```

#### Consumer Balance for Demand

The flows coming from `balance` are defined every 3 hours. Then, _min(incoming flows, outgoing flows)_ becomes _min(3, -) = 3_, and thus balanced every 3 hours. The input demand is aggregated as the mean of the hourly values in the input data.

```math
\begin{aligned}
& \text{consumer\_balance}_{\text{demand},1:3}: \\
& \qquad v^{\text{flow}}_{(\text{balance},\text{demand}),1:3} = p^{\text{peak demand}}_{\text{demand}} \cdot \frac{\sum_{b=1}^{3} p^{\text{demand profile}}_{\text{demand},b}}{3} \\
& \text{consumer\_balance}_{\text{demand},4:6}: \\
& \qquad v^{\text{flow}}_{(\text{balance},\text{demand}),4:6} = p^{\text{peak demand}}_{\text{demand}} \cdot \frac{\sum_{b=4}^{6} p^{\text{demand profile}}_{\text{demand},b}}{3} \\
\end{aligned}
```

#### Consumer Balance for the Balance Asset

The balance is quite interesting because it integrates several flow resolutions. Remember that we didn't define any specific time resolution for this asset. Therefore, the highest resolution of all incoming and outgoing flows in the horizon implies that the consumer balance must be imposed for all 6 blocks since _min(incoming flows, outgoing flows)_ becomes _min(1,2,3,4) = 1_

```math
\begin{aligned}
& \text{consumer\_balance}_{\text{balance},1:1}: \\
& \qquad v^{\text{flow}}_{(\text{balance},\text{demand}),1:3} = v^{\text{flow}}_{(\text{ccgt},\text{balance}), 1:1} + v^{\text{flow}}_{(\text{wind},\text{balance}),1:2} + v^{\text{flow}}_{(\text{phs},\text{balance}),1:4} \\
& \text{consumer\_balance}_{\text{balance},2:2}: \\
& \qquad v^{\text{flow}}_{(\text{balance},\text{demand}),1:3} = v^{\text{flow}}_{(\text{ccgt},\text{balance}), 2:2} + v^{\text{flow}}_{(\text{wind},\text{balance}),1:2} + v^{\text{flow}}_{(\text{phs},\text{balance}),1:4} \\
& \text{consumer\_balance}_{\text{balance},3:3}: \\
& \qquad v^{\text{flow}}_{(\text{balance},\text{demand}),1:3} = v^{\text{flow}}_{(\text{ccgt},\text{balance}), 3:3} + v^{\text{flow}}_{(\text{wind},\text{balance}),3:6} + v^{\text{flow}}_{(\text{phs},\text{balance}),1:4} \\
& \text{consumer\_balance}_{\text{balance},4:4}: \\
& \qquad v^{\text{flow}}_{(\text{balance},\text{demand}),4:6} = v^{\text{flow}}_{(\text{ccgt},\text{balance}), 4:4} + v^{\text{flow}}_{(\text{wind},\text{balance}),3:6} + v^{\text{flow}}_{(\text{phs},\text{balance}),1:4}\\
& \text{consumer\_balance}_{\text{balance},5:5}: \\
& \qquad v^{\text{flow}}_{(\text{balance},\text{demand}),4:6} = v^{\text{flow}}_{(\text{ccgt},\text{balance}), 5:5} + v^{\text{flow}}_{(\text{wind},\text{balance}),3:6} + v^{\text{flow}}_{(\text{phs},\text{balance}),5:6} \\
& \text{consumer\_balance}_{\text{balance},6:6}: \\
& \qquad v^{\text{flow}}_{(\text{balance},\text{demand}),4:6} = v^{\text{flow}}_{(\text{ccgt},\text{balance}), 6:6} + v^{\text{flow}}_{(\text{wind},\text{balance}),3:6} + v^{\text{flow}}_{(\text{phs},\text{balance}),5:6} \\
\end{aligned}
```

#### Conversion Balance

The flows connected to the CCGT conversion unit have different resolutions, too. In this case, the hydrogen imposes the lowest resolution; therefore, the energy balance in this asset is also every 6 hours.

```math
\begin{aligned}
& \text{conversion\_balance}_{\text{ccgt},1:6}: \\
& \qquad 6 \cdot p^{\text{eff}}_{(\text{H2},\text{ccgt})} \cdot v^{\text{flow}}_{(\text{H2},\text{ccgt}),1:6} = \frac{1}{p^{\text{eff}}_{(\text{ccgt},\text{balance})}} \sum_{b=1}^{6} v^{\text{flow}}_{(\text{ccgt},\text{balance}),b}  \\
\end{aligned}
```

### Capacity Constraints

All capacity constraints are defined in the highest resolution to guarantee that the flows are below the limits of each asset capacity.

#### Storage Capacity Constraints

Since the storage unit only has one input and output, the capacity limit constraints are in the same resolution as the individual flows. Therefore, the constraints for the outputs of the storage (i.e., discharging capacity limit) are:

```math
\begin{aligned}
& \text{max\_output\_flows\_limit}_{\text{phs},1:4}: \\
& \qquad v^{\text{flow}}_{(\text{phs},\text{balance}),1:4} \leq p^{\text{init capacity}}_{\text{phs}} \\
& \text{max\_output\_flows\_limit}_{\text{phs},5:6}: \\
& \qquad v^{\text{flow}}_{(\text{phs},\text{balance}),5:6} \leq p^{\text{init capacity}}_{\text{phs}} \\
\end{aligned}
```

And the constraints for the inputs of the storage (i.e., charging capacity limit) are:

```math
\begin{aligned}
& \text{max\_input\_flows\_limit}_{\text{phs},1:3}: \\
& \qquad v^{\text{flow}}_{(\text{wind},\text{phs}),1:3} \leq p^{\text{init capacity}}_{\text{phs}} \\
& \text{max\_input\_flows\_limit}_{\text{phs},4:6}: \\
& \qquad v^{\text{flow}}_{(\text{wind},\text{phs}),4:6} \leq p^{\text{init capacity}}_{\text{phs}} \\
\end{aligned}
```

#### Conversion Capacity Constraints

Similarly, each outflow is limited to the `ccgt` capacity for the conversion unit.

```math
\begin{aligned}
& \text{max\_output\_flows\_limit}_{\text{ccgt},b}: \\
& \qquad v^{\text{flow}}_{(\text{ccgt},\text{balance}),b} \leq p^{\text{init capacity}}_{\text{ccgt}} \quad \forall b \in [1,6] \\
\end{aligned}
```

#### Producer Capacity Constraints

The `wind` producer asset is interesting because the output flows are in different resolutions, i.e., `1:2`, `3:6`, `1:3`, and `4:6`. The highest resolution is `1:2`, `3`, and `4:6`.
Therefore, the constraints are as follows:

```math
\begin{aligned}
& \text{max\_output\_flows\_limit}_{\text{wind},1:2}: \\
& \qquad v^{\text{flow}}_{(\text{wind},\text{balance}),1:2} + v^{\text{flow}}_{(\text{wind},\text{phs}),1:3} \leq \frac{p^{\text{init capacity}}_{\text{wind}}}{2} \cdot \sum_{b=1}^{2} p^{\text{availability profile}}_{\text{wind},b} \\
& \text{max\_output\_flows\_limit}_{\text{wind},3}: \\
& \qquad v^{\text{flow}}_{(\text{wind},\text{balance}),3:6} + v^{\text{flow}}_{(\text{wind},\text{phs}),1:3} \leq p^{\text{init capacity}}_{\text{wind}} \cdot p^{\text{availability profile}}_{\text{wind},3} \\
& \text{max\_output\_flows\_limit}_{\text{wind},4:6}: \\
& \qquad v^{\text{flow}}_{(\text{wind},\text{balance}),3:6} + v^{\text{flow}}_{(\text{wind},\text{phs}),4:6} \leq \frac{p^{\text{init capacity}}_{\text{wind}}}{3} \cdot \sum_{b=4}^{6} p^{\text{availability profile}}_{\text{wind},b} \\
\end{aligned}
```

Since the flow variables $v^{\text{flow}}_{(\text{wind}, \text{balance}),1:2}$ and $v^{\text{flow}}_{(\text{wind}, \text{balance}),1:3}$ represent power, the first constraint sets the upper bound of the power for both timestep 1 and 2, by assuming an average capacity across these two timesteps. The same applies to the other two constraints.

The hydrogen (H2) producer capacity limit is straightforward, since both the asset and the flow definitions are in the same time resolution:

```math
\begin{aligned}
& \text{max\_output\_flows\_limit}_{\text{H2},1:6}: \\
& \qquad v^{\text{flow}}_{(\text{H2},\text{ccgt}),1:6} \leq p^{\text{init capacity}}_{\text{H2}} \cdot p^{\text{availability profile}}_{\text{H2},1:6} \\
\end{aligned}
```

#### Transport Capacity Constraints

For the connection from the balance to the demand, there are associated transmission capacity constraints, which are in the same resolution as the flow:

```math
\begin{aligned}
& \text{max\_transport\_flows\_limit}_{(\text{balance},\text{demand}),1:3}: \\
& \qquad v^{\text{flow}}_{(\text{balance},\text{demand}),1:3} \leq p^{\text{init export capacity}}_{(\text{balance},\text{demand})} \\
& \text{max\_transport\_flows\_limit}_{(\text{balance},\text{demand}),4:6}: \\
& \qquad v^{\text{flow}}_{(\text{balance},\text{demand}),4:6} \leq p^{\text{init export capacity}}_{(\text{balance},\text{demand})} \\
\end{aligned}
```

```math
\begin{aligned}
& \text{min\_transport\_flows\_limit}_{(\text{balance},\text{demand}),1:3}: \\
& \qquad v^{\text{flow}}_{(\text{balance},\text{demand}),1:3} \geq - p^{\text{init import capacity}}_{(\text{balance},\text{demand})} \\
& \text{min\_transport\_flows\_limit}_{(\text{balance},\text{demand}),4:6}: \\
& \qquad v^{\text{flow}}_{(\text{balance},\text{demand}),4:6} \geq - p^{\text{init import capacity}}_{(\text{balance},\text{demand})} \\
\end{aligned}
```

### Storage Level limits

Since the system has a storage asset, we must limit the maximum storage level. The `phs` time resolution is defined for every 6 hours, so we only have one constraint.

```math
\begin{aligned}
& \text{max\_storage\_level\_limit}_{\text{phs},1:6}: \\
& \qquad v^{\text{rep-period-storage}}_{\text{phs},1:6} \leq p^{\text{init storage capacity}}_{\text{phs}}
\end{aligned}
```

### [Comparison of Different Modeling Approaches](@id comparison)

This section quantifies the advantages of the [`flexible connection`](@ref flex-asset-connection) and [`flexible time resolution`](@ref flex-time-res) in the _TulipaEnergyModel.jl_ modeling approach. So, let us consider three different approaches based on the same example:

1. Classic approach with hourly resolution: This approach needs an extra asset, `node`, to create the hybrid operation of the `phs` and `wind` assets.
2. Flexible connection with hourly resolution: This approach uses the flexible connection to represent the hybrid operation of the `phs` and `wind` assets.
3. Flexible connection and flexible time: This approach uses both features, the flexible connection and the flexible time resolution.

!!! tip
    The flexibility of _TulipaEnergyModel.jl_ allows any of these three modeling approaches.

The table below shows the constraints and variables for each approach over a 6-hour horizon. These results show the potential of flexible connections and time resolution for reducing the size of the optimization model.

| Modeling approach                          | Nº Variables | Nº Constraints | Objective Function |
| :----------------------------------------- | :----------- | :------------- | :----------------- |
| Classic approach with hourly resolution    | 48           | 84             | 28.4365            |
| Flexible connection with hourly resolution | 42           | 72             | 28.4365            |
| Flexible connection and time resolution    | 16           | 29             | 28.4587            |

By comparing the classic approach with the other methods, we can analyze their differences:

- The flexible connection with hourly resolution reduces 6 variables ($12.5\%$) and 12 constraints ($\approx 14\%$). Notice that we include the 6 extra constraints related to not allowing charging from the grid, although these constraints can also be modeled as bounds. Finally, the objective function value is the same, since we use an hourly time resolution in both cases.
- The combination of features reduces 32 variables ($\approx 67\%$) and 55 constraints ($\approx 65\%$) with an approximation error of $\approx 0.073\%$.

The level of reduction and approximation error will depend on the case study. Some cases that would benefit from this feature include:

- Coupling different energy sectors with various dynamics. For instance, methane, hydrogen, and heat sectors can be represented in energy models with lower resolutions (e.g., 4, 6, or 12h) than the electricity sector, usually modeled in higher resolutions (e.g., 1h, 30 min).

- Having high resolutions for all assets in a large-scale case study may not be necessary. For example, if analyzing a European case study focusing on a specific country like The Netherlands, hourly details for distant countries (such as Portugal and Spain) may not be required. However, one would still want to consider their effect on The Netherlands without causing too much computational burden. In such cases, flexible time resolution can maintain hourly details in the focus country, while reducing the detail in distant countries by increasing their resolution (to two hours or more). This reduction allows a broader scope without over-burdening computation.

## [Flexible Time Resolution in the Unit Commitment and Ramping Constraints](@id flex-time-res-uc)

In the previous section, we have seen how the flexible temporal resolution is handled for the model's flow capacity and balance constraints. Here, we show how flexible time resolution is applied when considering the model's unit commitment and ramping constraints. Let's consider the example in the folder [`test/inputs/UC-ramping`](https://github.com/TulipaEnergy/TulipaEnergyModel.jl/tree/main/test/inputs/UC-ramping) to explain how all these constraints are created in _TulipaEnergyModel.jl_ when having the flexible time resolution.

![unit-commitment-case-study](./figs/unit-commitment-case-study.png)

The example demonstrates various assets that supply demand. Each asset has different input data files, which activates different sets of constraints based on the method. For example, the `gas` producer has ramping constraints but not unit commitment constraints, while the `ocgt` asset has unit commitment constraints but not ramping constraints. Lastly, the `ccgt` and `smr` assets both have unit commitment and ramping constraints. Moreover, `ccgt`, `wind`, `solar`, and `ocgt` are investable, meaning that the investment variable will only appear on the constraints related to those assets.

```@example unit-commitment
using DataFrames # hide
using CSV # hide
input_dir = "../../test/inputs/UC-ramping" # hide
assets_data = CSV.read(joinpath(input_dir, "asset-both.csv"), DataFrame) # hide
graph_assets = CSV.read(joinpath(input_dir, "asset.csv"), DataFrame) # hide
asset_milestone = CSV.read(joinpath(input_dir, "asset-milestone.csv"), DataFrame) # hide
assets = leftjoin(graph_assets, assets_data, on=:asset) # hide
assets = leftjoin(assets, asset_milestone, on=[:asset, :milestone_year]) # hide
filtered_assets = assets[assets.type .== "producer" .|| assets.type .== "conversion", ["asset", "type", "capacity", "initial_units", "investable", "unit_commitment",  "ramping", "max_ramp_up", "max_ramp_down"]] # hide
```

The `assets-rep-periods-partitions` file defines the time resolution for the assets in the `partition` column. For instance, here we can see that the time resolutions are 3h for the `ccgt` and 6h for the `smr`. These values mean that the unit commitment variables (e.g., `units_on`) in the model have three and six hours resolution, respectively.

```@example unit-commitment
assets_partitions_data = CSV.read(joinpath(input_dir, "assets-rep-periods-partitions.csv"), DataFrame, header = 1) # hide
filtered_assets_partitions = assets_partitions_data[!, ["asset", "specification", "partition"]] # hide
```

The `flows-rep-periods-partitions` file defines the time resolution for the flows. In this example, we have that the flows from the `gas` asset to the `ccgt` and from the `ccgt` asset to the `demand` are in a 2h resolution.

```@example unit-commitment
flows_partitions_data = CSV.read(joinpath(input_dir, "flows-rep-periods-partitions.csv"), DataFrame, header = 1) # hide
filtered_flows_partitions = flows_partitions_data[!, ["from_asset", "to_asset", "specification", "partition"]] # hide
```

The default value for the assets and flows partitions is 1 hour. This means that assets and flows not in the previous tables are considered on an hourly basis in the model.

!!! warning "Not every combination of resolutions is viable"
    It's not recommended to set up the input data `partitions` in such a way that the `flow` variables have a lower resolution than the `units_on`. This is because doing so will result in constraints that fix the value of the `units_on` in the timestep block where the `flow` is defined, leading to unnecessary extra variable constraints in the model. For instance, if the `units_on` are hourly and the `flow` is every two hours, then a non-zero `flow` in the timestep block 1:2 will require the `units_on` in timestep blocks 1:1 and 2:2 to be the same and equal to one. Therefore, the time resolution of the `units_on` should always be lower than or equal to the resolution of the `flow` in the asset.

Remember that the section [`mathematical formulation`](@ref formulation) shows the unit commitment and ramping constraints in the model considering an uniform time resolution as a reference.

With this information, we can analyze the constraints in each of the following cases:

- Ramping in assets with multiple outputs
- Unit commitment in assets with constant time resolution
- Unit commitment and ramping in assets with flexible time resolution that are multiples of each other
- Unit commitment and ramping in assets with flexible time resolution that are not multiples of each other
- Three-variable unit commitment with flexible time resolution

We will analyze each case in the following sections, considering the constraints resolution defined in the summary table in the [flexible time resolution](@ref flex-time-res) section. For the sake of simplicity, we only show the asset $a$ and timestep block $b_k$ index and the constraints as they appear in the .lp file of the example, i.e., with all the coefficients and RHS values calculated from the input parameters. The .lp file can be exported using the keyword argument `model_file_name = "model.lp"` in the [`run_scenario`](@ref) function.

### Ramping in Assets with Multiple Outputs

In the case of the `gas` asset, there are two output flows above the minimum operating point with different time resolutions. The ramping constraints follow the highest time resolution of the two flows at each timestep block. Since the highest resolution is always defined by the hourly output of the $v^{\text{flow}}_{(\text{gas,ocgt}),b_k}$, the ramping constraints are also hourly. The figure below illustrates this situation.

![unit-commitment-gas-asset](./figs/unit-commitment-gas.png)

Let's now take a look at the resulting constraints in the model.

`max_ramp_up(gas)`: The first constraint considers the ramping up of output flows of the gas asset from the first hour to the second ($b_{k = 2:2}$ to $b_{k = 1:1}$). Note that since the $v^{\text{flow}}_{(\text{gas,ccgt}),b_k}$ is defined in in blocks of 2 hours, we only need to consider the difference of the $v^{\text{flow}}_{(\text{gas,ocgt}),b_k}$ variable in this constraint. However, the second constraint takes the difference between the output flows from $b_{k = 3:3}$ to $b_{k = 2:2}$. For this constraint, we need to consider the difference in both $v^{\text{flow}}_{(\text{gas,ocgt}),b_k}$ and $v^{\text{flow}}_{(\text{gas,ccgt}),b_k}$.

!!! info
    The duration parameter in the right hand side (RHS) of this constraint, $\text{RHS} = p^{\text{capacity}}_{\text{gas}} \cdot p^{\text{max ramp up}}_{\text{gas}} \cdot p^{\text{duration}}_{b_k}$, is defined by the flow duration with the `highest resolution`, i.e., one hour, which is the duration of the $v^{\text{flow}}_{(\text{gas,ocgt}),b_k}$. We need to multiply by duration since the ramp input values are given as rates, i.e., `p.u./h` or `p.u./min`, so the RHS in the constraint must be multiplied by the duration to match the flow units. So, using the data for this example we have: $\text{RHS} = 1.8 \text{GW} \cdot 0.83 \text{p.u./h} \cdot 1 \text{h} = 1.494 \text{GW}$

```math
\begin{aligned}
& b_{k = 2:2}: - v^{\text{flow}}_{(\text{gas,ocgt}),1:1} + v^{\text{flow}}_{(\text{gas,ocgt}),2:2} \leq 1494 \\
& b_{k = 3:3}: - v^{\text{flow}}_{(\text{gas,ocgt}),2:2} + v^{\text{flow}}_{(\text{gas,ocgt}),3:3} - v^{\text{flow}}_{(\text{gas,ccgt}),1:2} + v^{\text{flow}}_{(\text{gas,ccgt}),3:4} \leq 1494 \\
& ...
\end{aligned}
```

For the maximum ramp down we have similar constraints as the ones shown above.

### Unit Commitment in Assets with Constant Time Resolution

The `ocgt` asset includes both the $v^{\text{flow}}_{(\text{ocgt,demand}),b_k}$ and the asset time resolution, which defines the resolution of the `units_on` variable, with a default setting of one hour. As a result, the unit commitment constraints are also set on an hourly basis. This is the conventional method for representing these types of constraints in power system models. The figure below illustrates this situation.

![unit-commitment-ocgt-asset](./figs/unit-commitment-ocgt.png)

Let's now take a look at the resulting constraints in the model. Because everything is based on an hourly timestep, the equations are simple and easy to understand.

`limit_units_on(ocgt)`: The upper bound of the `units_on` is the investment variable of the `asset`

```math
\begin{aligned}
& b_{k = 1:1}: v^{\text{units on}}_{\text{ocgt},1:1} \leq v^{\text{inv}}_{\text{ocgt}} \\
& b_{k = 2:2}: v^{\text{units on}}_{\text{ocgt},2:2} \leq v^{\text{inv}}_{\text{ocgt}} \\
& ...
\end{aligned}
```

`min_output_flow(ocgt)`: The minimum operating point is 0.01 GW, so the asset must produce an output flow greater than this value when the unit is online.

```math
\begin{aligned}
& b_{k = 1:1}: v^{\text{flow}}_{(\text{ocgt,demand}),1:1} \geq 10 \cdot v^{\text{units on}}_{\text{ocgt},1:1}  \\
& b_{k = 2:2}: v^{\text{flow}}_{(\text{ocgt,demand}),2:2} \geq 10 \cdot v^{\text{units on}}_{\text{ocgt},2:2}  \\
& ...
\end{aligned}
```

`max_output_flow(ocgt)`: The capacity is 0.1 GW, so the asset must produce an output flow lower than this value when the unit is online.

```math
\begin{aligned}
& b_{k = 1:1}: v^{\text{flow}}_{(\text{ocgt,demand}),1:1} \leq 100 \cdot v^{\text{units on}}_{\text{ocgt},1:1} \\
& b_{k = 2:2}: v^{\text{flow}}_{(\text{ocgt,demand}),2:2} \leq 100 \cdot v^{\text{units on}}_{\text{ocgt},2:2} \\
& ...
\end{aligned}
```

### Unit Commitment and Ramping in Assets with Flexible Time Resolution that are Multiples of Each Other

In this case, the `smr` asset has an output $v^{\text{flow}}_{(\text{smr,demand}),b_k}$ on an hourly basis, but its time resolution (i.e., partition) is every six hours. Therefore, the `units_on` variables are defined in timestep blocks of six hours. As a result, the unit commitment and ramping constraints are set at the highest resolution of both, i.e., the hourly resolution of the $v^{\text{flow}}_{(\text{smr,demand}),b_k}$. The figure below illustrates this situation.

![unit-commitment-smr-asset](./figs/unit-commitment-smr.png)

Let's now take a look at the resulting constraints in the model.

`limit_units_on(smr)`: The `units_on` variables are defined every 6h; therefore, the upper bound of the variable is also every 6h. In addition, the `smr` is not investable and has one existing unit that limits the commitment variables.

```math
\begin{aligned}
& b_{k = 1:6}:  v^{\text{units on}}_{\text{smr},1:6}  \leq 1 \\
& b_{k = 7:12}: v^{\text{units on}}_{\text{smr},7:12} \leq 1 \\
& ...
\end{aligned}
```

`min_output_flow(smr)`: The minimum operating point is 0.15 GW, so the asset must produce an output flow greater than this value when the unit is online. Since the `units_on` variables are defined every 6h, the first six constraints show that the minimum operating point is multiplied by the variable in block `1:6`. The next six constraints are multiplied by the `units_on` in block `7:12`, and so on.

```math
\begin{aligned}
& b_{k = 1:1}: v^{\text{flow}}_{(\text{smr,demand}),1:1} \geq 150 \cdot v^{\text{units on}}_{\text{smr},1:6} \\
& b_{k = 2:2}: v^{\text{flow}}_{(\text{smr,demand}),2:2} \geq 150 \cdot v^{\text{units on}}_{\text{smr},1:6} \\
& ... \\
& b_{k = 6:6}: v^{\text{flow}}_{(\text{smr,demand}),6:6} \geq 150 \cdot v^{\text{units on}}_{\text{smr},1:6}  \\
& b_{k = 7:7}: v^{\text{flow}}_{(\text{smr,demand}),7:7} \geq 150 \cdot v^{\text{units on}}_{\text{smr},7:12} \\
& ...
\end{aligned}
```

`max_output_flow(smr)`: The capacity is 0.2 GW, so the asset must produce an output flow lower than this value when the unit is online. Similiar to the minimum operating point constraint, here the `units_on` for the timestep block `1:6` are used in the first six constraints, the `units_on` for the timestep block `7:12` are used in the next six constraints, and so on.

```math
\begin{aligned}
& b_{k = 1:1}: v^{\text{flow}}_{(\text{smr,demand}),1:1} \leq 200 \cdot v^{\text{units on}}_{\text{smr},1:6}  \\
& b_{k = 2:2}: v^{\text{flow}}_{(\text{smr,demand}),2:2} \leq 200 \cdot v^{\text{units on}}_{\text{smr},1:6}  \\
& ... \\
& b_{k = 6:6}: v^{\text{flow}}_{(\text{smr,demand}),6:6} \leq 200 \cdot v^{\text{units on}}_{\text{smr},1:6}  \\
& b_{k = 7:7}: v^{\text{flow}}_{(\text{smr,demand}),7:7} \leq 200 \cdot v^{\text{units on}}_{\text{smr},7:12} \\
& ...
\end{aligned}
```

`max_ramp_up(smr)`: The ramping capacity is 0.02GW, so the change in the output flow above the minimum operating point needs to be below that value when the asset is online. For constraints from `2:2` to `6:6`, the `units_on` variable is the same, i.e., `units_on` at timestep block `1:6`. The ramping constraint at timestep block `7:7` shows the `units_on` from the timestep block `1:6` and `7:12` since the change in the flow includes both variables. Note that if the `units_on` variable is zero in the timestep block `1:6`, then the ramping constraint at timestep block `7:7` allows the asset to go from zero flow to the minimum operating point plus the ramping capacity (i.e., 0.15 + 0.02 = 0.17).

```math
\begin{aligned}
& b_{k = 2:2}: - v^{\text{flow}}_{(\text{smr,demand}),1:1} + v^{\text{flow}}_{(\text{smr,demand}),2:2} \leq 20 \cdot v^{\text{units on}}_{\text{smr},1:6} \\
& b_{k = 3:3}: - v^{\text{flow}}_{(\text{smr,demand}),2:2} + v^{\text{flow}}_{(\text{smr,demand}),3:3} \leq 20 \cdot v^{\text{units on}}_{\text{smr},1:6} \\
& ... \\
& b_{k = 6:6}: - v^{\text{flow}}_{(\text{smr,demand}),5:5} + v^{\text{flow}}_{(\text{smr,demand}),6:6} \leq 20 \cdot v^{\text{units on}}_{\text{smr},1:6} \\
& b_{k = 7:7}: - v^{\text{flow}}_{(\text{smr,demand}),6:6} + v^{\text{flow}}_{(\text{smr,demand}),7:7} \leq - 150 \cdot v^{\text{units on}}_{\text{smr},1:6} + 170 \cdot v^{\text{units on}}_{\text{smr},7:12} \\
& b_{k = 8:8}: - v^{\text{flow}}_{(\text{smr,demand}),7:7} + v^{\text{flow}}_{(\text{smr,demand}),8:8} \leq 20 \cdot v^{\text{units on}}_{\text{smr},7:12} \\
& ...
\end{aligned}
```

The ramp-difference constraint is not sufficient by itself when several units are represented by the same `units_on` variable. The model also limits output during start-up and shut-down. At the transition from `1:6` to `7:12`, these limits are

```math
\begin{aligned}
& b_{k = 7:7}: v^{\text{flow}}_{(\text{smr,demand}),7:7}
\leq 170 \cdot v^{\text{units on}}_{\text{smr},7:12}
+ 30 \cdot v^{\text{units on}}_{\text{smr},1:6}, \\
& b_{k = 7:7}: v^{\text{flow}}_{(\text{smr,demand}),6:6}
\leq 170 \cdot v^{\text{units on}}_{\text{smr},1:6}
+ 30 \cdot v^{\text{units on}}_{\text{smr},7:12}.
\end{aligned}
```

!!! info "Start-Up and Shut-Down Output Limits in Clustered Unit Commitment"
    For a hypothetical clustered asset (i.e., initial units greater than 1 or investment limit that allows to invest more than 1 unit) with the same per-unit parameters, suppose one unit is online in `1:6` and two units are online in `7:12`. The ramp-difference constraint alone permits $v^{\text{flow}}_{7:7} = 0.39$ GW after $v^{\text{flow}}_{6:6} = 0.2$ GW. The start-up output limit instead gives $v^{\text{flow}}_{7:7} \leq 0.17 \cdot 2 + 0.03 \cdot 1 = 0.37$ GW: the unit that remains online can produce up to 0.2 GW, while the newly started unit can produce up to 0.17 GW. The second inequality applies the same logic to a unit that shuts down.

### Unit Commitment and Ramping in Assets with Flexible Time Resolution that are NOT Multiples of Each Other

In this case, the `ccgt` asset has an output $v^{\text{flow}}_{(\text{ccgt,demand}),b_k}$ on a two-hour basis, but its time resolution (i.e., partition) is every three hours. Therefore, the `unist_on` variables are defined in a timestep block every three hours. This setup means that the flow and unit commitment variables are not multiples of each other. As a result, the unit commitment and ramping constraints are defined on the highest resolution, meaning that we also need the intersections of both resolutions. The figure below illustrates this situation.

![unit-commitment-ccgt-asset](./figs/unit-commitment-ccgt.png)

Let's now take a look at the resulting constraints in the model.

`limit_units_on(ccgt)`: The `units_on` variables are defined every 3h; therefore, the upper bound of the variable is also every 3h. In addition, the `ccgt` is investable and has one existing unit that limits the commitment variables.

```math
\begin{aligned}
&  b_{k = 1:3}:  v^{\text{units on}}_{\text{ccgt},1:3} \leq 1 + v^{\text{inv}}_{\text{ccgt}} \\
&  b_{k = 4:6}:  v^{\text{units on}}_{\text{ccgt},4:6} \leq 1 + v^{\text{inv}}_{\text{ccgt}} \\
& ...
\end{aligned}
```

`min_output_flow(ccgt)`: The minimum operating point is 0.05 GW, so the asset must produce an output flow greater than this value when the unit is online. Here, we can see the impact of the constraints of having different temporal resolutions that are not multiples of each other. For instance, the constraint is defined for all the intersections, so `1:2`, `3:3`, `4:4`, `5:6`, etc., to ensure that the minimum operating point is correctly defined considering all the timestep blocks of the `flow` and the `units_on` variables.

```math
\begin{aligned}
& b_{k = 1:2}: v^{\text{flow}}_{(\text{ccgt,demand}),1:2} \geq 50 \cdot v^{\text{units on}}_{\text{ccgt},1:3} \\
& b_{k = 3:3}: v^{\text{flow}}_{(\text{ccgt,demand}),3:4} \geq 50 \cdot v^{\text{units on}}_{\text{ccgt},1:3} \\
& b_{k = 4:4}: v^{\text{flow}}_{(\text{ccgt,demand}),3:4} \geq 50 \cdot v^{\text{units on}}_{\text{ccgt},4:6} \\
& b_{k = 5:6}: v^{\text{flow}}_{(\text{ccgt,demand}),5:6} \geq 50 \cdot v^{\text{units on}}_{\text{ccgt},4:6} \\
& ...
\end{aligned}
```

`max_output_flows(ccgt)`: The capacity is 0.2 GW, so the asset must produce an output flow lower than this value when the unit is online. The situation is similar as in the minimum operating point constraint, we have constraints for all the intersections of the resolutions to ensure the correct definition of the maximum capacity.

```math
\begin{aligned}
& b_{k = 1:2}: v^{\text{flow}}_{(\text{ccgt,demand}),1:2} \leq 200 \cdot v^{\text{units on}}_{\text{ccgt},1:3} \\
& b_{k = 3:3}: v^{\text{flow}}_{(\text{ccgt,demand}),3:4} \leq 200 \cdot v^{\text{units on}}_{\text{ccgt},1:3} \\
& b_{k = 4:4}: v^{\text{flow}}_{(\text{ccgt,demand}),3:4} \leq 200 \cdot v^{\text{units on}}_{\text{ccgt},4:6} \\
& b_{k = 5:6}: v^{\text{flow}}_{(\text{ccgt,demand}),5:6} \leq 200 \cdot v^{\text{units on}}_{\text{ccgt},4:6} \\
& ...
\end{aligned}
```

`max_ramp_up(ccgt)`: The ramp-up rate is $0.3$ p.u./h. For a 0.2 GW unit and a two-hour output-flow block, the duration-scaled allowance is $0.3 \cdot 0.2 \cdot 2 = 0.12$ GW. The change in output above the minimum operating point must remain below this value when the asset is online. When the time resolutions of the flow and `units_on` are not multiples of each other, we encounter some counterintuitive constraints. For example, consider the constraint at timestep block `4:4`. This constraint only involves `units_on` variables because the flow above the minimum operating point at timestep block `4:4` differs from the previous timestep block `3:3` only in terms of the `units_on` variables. As a result, the ramping-up constraint establishes a relationship between the `units_on` variable at `1:3` and `4:6`.
This means that if the unit is on at timestep `1:3`, then it must also be on at timestep `4:6`. However, this is redundant because there is already a flow variable defined for `3:4` that ensures this, thanks to the minimum operating point and maximum capacity constraints. Therefore, although this constraint is not incorrect, it is unnecessary due to the flexible time resolutions that are not multiples of each other.

```math
\begin{aligned}
& b_{k = 3:3}: - v^{\text{flow}}_{(\text{ccgt,demand}),1:2} + v^{\text{flow}}_{(\text{ccgt,demand}),3:4} \leq 120 \cdot v^{\text{units on}}_{\text{ccgt},1:3} \\
& b_{k = 4:4}: 0 \leq - 50 \cdot v^{\text{units on}}_{\text{ccgt},1:3} + 170 \cdot v^{\text{units on}}_{\text{ccgt},4:6} \\
& b_{k = 5:6}: - v^{\text{flow}}_{(\text{ccgt,demand}),3:4} + v^{\text{flow}}_{(\text{ccgt,demand}),5:6} \leq 120 \cdot v^{\text{units on}}_{\text{ccgt},4:6} \\
& b_{k = 7:8}: - v^{\text{flow}}_{(\text{ccgt,demand}),5:6} + v^{\text{flow}}_{(\text{ccgt,demand}),7:8} \leq - 50 \cdot v^{\text{units on}}_{\text{ccgt},4:6} + 170 \cdot v^{\text{units on}}_{\text{ccgt},7:9} \\
& b_{k = 9:9}: - v^{\text{flow}}_{(\text{ccgt,demand}),7:8} + v^{\text{flow}}_{(\text{ccgt,demand}),9:10} \leq 120 \cdot v^{\text{units on}}_{\text{ccgt},7:9} \\
& ...
\end{aligned}
```

The start-up output bound uses the same duration-scaled allowance. The commitment state changes at the `4:4` intersection, where the bound constrains the shared `3:4` flow variable:

```math
\begin{aligned}
& b_{k = 4:4}: v^{\text{flow}}_{(\text{ccgt,demand}),3:4}
\leq 170 \cdot v^{\text{units on}}_{\text{ccgt},4:6}
+ 30 \cdot v^{\text{units on}}_{\text{ccgt},1:3}.
\end{aligned}
```

At `5:6`, the current and previous intersections use the same `units_on` block, so the start-up output bound reduces to the ordinary maximum-output bound. The model applies the ramp rate to the minimum duration of the outgoing flow variables in the block. Thus, the coefficient remains 0.12 GW for the `3:3`, `4:4`, and `5:6` intersections because each refers to a two-hour flow variable. This convention treats each flow variable as the average power over its complete block; it does not replace the duration-scaled allowance with an average reachable-output calculation.

Maximum ramp-down constraints and shut-down output bounds follow the same construction. Here, the two-hour ramp-down allowance is $0.4 \cdot 0.2 \cdot 2 = 0.16$ GW, which exceeds the 0.15 GW range above minimum output. The effective allowance is therefore capped at 0.15 GW, making the shut-down output bound equivalent to the ordinary maximum-output bound.

!!! warning "Avoiding redundant constraints"
    The time resolutions of the unit commitment constraints do not have to be multiples of each other. However, using multiples of each other can help avoid extra redundant constraints, such as the `4:4` ramp-difference constraint shown above. That constraint is harmless and distinct from the start-up output bound at the same intersection, which provides the clustered-unit tightening.

### Unit Commitment and Ramping Case Study Results

Let's now optimize the model for the data in the example [`test/inputs/UC-ramping`](https://github.com/TulipaEnergy/TulipaEnergyModel.jl/tree/main/test/inputs/UC-ramping) and explore the results. The first result is the unit commitment of the assets with this method, i.e., `ocgt`, `ccgt`, and `smr`. One of the characteristics of having flexible time resolution on the unit commitment variables (e.g., `units_on`) is that it allows us to consider implicitly minimum up/down times in a simplified manner. For instance, the `ccgt` asset can only increase the number of units every 3h, and the `smr` can only start up again after 6h.

![unit-commitment-results](./figs/unit-commitment-results.png)

Let's now examine the hourly production balance in the results. We can see that the assets with a unit commitment method only produce electricity (e.g., flow to the demand asset) when they are on (`units_on >= 1`). In addition, the `smr` has a slow flow change due to its ramping limits.

![unit-commitment-balance](./figs/unit-commitment-balance.png)

In this example, we demonstrated the use of unit commitment and ramping constraints with flexible time resolution in the model, and we illustrated what the results look like. The flexible time resolution applied to the unit commitment variables aids in minimizing the number of binary/integer variables in the model and simplifies the representation of the assets' minimum up and down times.

### Three-Variable Unit Commitment with Flexible Time Resolution

The previous examples use the `units_on` variable to show how basic unit commitment follows the asset resolution. The `3var` method adds `start_up` and `shut_down` variables and uses them to enforce minimum up and down times and, optionally, maximum up times. We keep the `test/inputs/UC-ramping` files unchanged and change only the relevant asset parameters in this example, so the effect of the temporal resolution is easy to isolate.

Optional `start_up_cost` and `shut_down_cost` values in `asset_milestone` add per-unit event costs for `3var` assets. Each represented transition is weighted by its representative-period scenario weight and operating-cost discount factor, but not by block duration. Start-up and shut-down variables represent transitions at asset time-block boundaries, not within a block. For example, a four-hour commitment block cannot represent a unit starting or stopping partway through those four hours. Transitions in the first block of each representative period are also charged; the commitment state before that block is given by the [initial and boundary conditions](@ref uc-initial-conditions).

```@example unit-commitment-3var
using DuckDB
using DataFrames
using Plots
import TulipaIO as TIO
import TulipaEnergyModel as TEM

input_dir = "../../test/inputs/UC-ramping"
connection_3var = DBInterface.connect(DuckDB.DB)
TIO.read_csv_folder(connection_3var, input_dir)

DuckDB.query(connection_3var, """
    UPDATE asset
    SET unit_commitment = '3var',
        minimum_up_time = CASE asset
            WHEN 'ccgt' THEN 5
            WHEN 'smr' THEN 12
            WHEN 'ocgt' THEN 3
            ELSE minimum_up_time
        END,
        minimum_down_time = CASE asset
            WHEN 'ccgt' THEN 1
            WHEN 'smr' THEN 6
            WHEN 'ocgt' THEN 2
            ELSE minimum_down_time
        END,
        maximum_up_time = CASE asset
            WHEN 'ccgt' THEN 7
            WHEN 'ocgt' THEN 4
        END
    WHERE asset IN ('ccgt', 'smr', 'ocgt')
""")

TIO.get_table(connection_3var, "asset")
```

After the update, `ocgt` has hourly commitment blocks, `smr` has six-hour commitment blocks, and `ccgt` has three-hour commitment blocks. The output flows remain at their original resolutions: hourly for `smr`, and two-hour blocks for `ccgt`. The `smr` asset keeps an empty `maximum_up_time`, so it has no maximum up time constraints.

```@example unit-commitment-3var
TEM.populate_with_defaults!(connection_3var)
energy_problem_3var = TEM.EnergyProblem(connection_3var)
TEM.create_model!(energy_problem_3var)

DataFrame(DuckDB.query(connection_3var, """
    SELECT asset, time_block_start, time_block_end
    FROM var_units_on
    WHERE asset IN ('ocgt', 'smr', 'ccgt')
    ORDER BY asset, time_block_start
"""))
```

!!! info "Where do start-ups and shut-downs live?"
    There is one `start_up` and one `shut_down` variable for each `units_on` block. The variables are indexed by the start of the commitment block, but their displayed `time_block_end` follows the highest-resolution block used to create the constraint. Therefore, a `ccgt` transition can be labelled `7:8` even though its `units_on` block is `7:9`. In the first block, the previous units on value is `initial_units_on` if it is defined, or the last block of the representative period (cyclic condition) otherwise.

The three-variable method links the variables with the following logical equation for every commitment block, where $b-1$ is the initial state or the last block of the representative period when $b$ is the first block:

```math
v^{\text{units on}}_{a,b} - v^{\text{units on}}_{a,b-1} = v^{\text{start up}}_{a,b} - v^{\text{shut down}}_{a,b}
```

Minimum up and down times define look-back windows in base timesteps. These windows select start-ups and shut-downs at commitment-block boundaries:

```math
\sum_{i:\,\text{start}(b)-\lceil T^{\text{up}}_a / \rho \rceil+1 \leq \text{start}(i) \leq \text{start}(b)} v^{\text{start up}}_{a,i} \leq v^{\text{units on}}_{a,b}
```

```math
\sum_{i:\,\text{start}(b)-\lceil T^{\text{down}}_a / \rho \rceil+1 \leq \text{start}(i) \leq \text{start}(b)} v^{\text{shut down}}_{a,i} \leq v^{\text{available units}}_{a,b} - v^{\text{units on}}_{a,b}
```

Here, $\rho$ is the duration of a base timestep in hours (`rep_periods_data.resolution`), and $\text{start}(i)$ is a base-timestep index. For uniform commitment blocks of duration $\Delta_a$, a window contains up to $\lceil T_a / \Delta_a \rceil$ commitment blocks. A five-hour minimum up time on a three-hour commitment resolution therefore occupies two commitment blocks, or six hours in the discretized model.

The optional maximum up time uses the same window, but reverses the roles of the variables: a unit can only be on if it started within the last $T^{\text{max up}}_a$ hours. The model adds this constraint only for assets with a `maximum_up_time` value, which must be greater than or equal to `minimum_up_time`:

```math
v^{\text{units on}}_{a,b} \leq \sum_{i:\,\text{start}(b)-\lceil T^{\text{max up}}_a / \rho \rceil+1 \leq \text{start}(i) \leq \text{start}(b)} v^{\text{start up}}_{a,i}
```

Windows that reach before the first block wrap around to the end of the representative period, or use the initial state (`initial_units_on`, `initial_units_on_duration`, and `initial_units_off_duration`) when `initial_units_on` is defined. See the [initial and boundary conditions](@ref uc-initial-conditions). With coarse commitment blocks, the effective maximum up time can exceed the requested number of hours.

!!! warning "Maximum up time with several units"
    For assets with several units, the constraint applies to the total number of start-ups and units on, rather than tracking individual units. The single-unit convex-hull result concerns the isolated temporal commitment constraints under the assumptions described in the [maximum up time constraint](@ref maximum-up-time-constraint). It does not guarantee a tight relaxation for the full model with dispatch, ramping, or investment decisions.

#### Hourly 3var: `ocgt`

The `ocgt` commitment and flow variables are hourly. With a three-hour minimum up time, the block `5:5` includes the start-ups in blocks `3:3`, `4:4`, and `5:5`:

```math
v^{\text{start up}}_{\text{ocgt},3:3} + v^{\text{start up}}_{\text{ocgt},4:4} + v^{\text{start up}}_{\text{ocgt},5:5} \leq v^{\text{units on}}_{\text{ocgt},5:5}
```

With a two-hour minimum down time, the same block includes the shut-downs in blocks `4:4` and `5:5`:

```math
v^{\text{shut down}}_{\text{ocgt},4:4} + v^{\text{shut down}}_{\text{ocgt},5:5} \leq v^{\text{available units}}_{\text{ocgt},5:5} - v^{\text{units on}}_{\text{ocgt},5:5}
```

With a four-hour maximum up time, a unit can only be on in the same block if it started in one of the blocks from `2:2` to `5:5`:

```math
v^{\text{units on}}_{\text{ocgt},5:5} \leq v^{\text{start up}}_{\text{ocgt},2:2} + v^{\text{start up}}_{\text{ocgt},3:3} + v^{\text{start up}}_{\text{ocgt},4:4} + v^{\text{start up}}_{\text{ocgt},5:5}
```

These are representative instances; the model creates the corresponding minimum up-time, minimum down-time, and maximum up-time constraints for every applicable hourly block.

#### Six-hour 3var: `smr`

The `smr` `units_on`, `start_up`, and `shut_down` variables use blocks `1:6`, `7:12`, `13:18`, and `19:24`, while its output flow remains hourly. A 12-hour minimum up time therefore spans two commitment blocks. At the second block:

```math
v^{\text{start up}}_{\text{smr},1:6} + v^{\text{start up}}_{\text{smr},7:12} \leq v^{\text{units on}}_{\text{smr},7:12}
```

The six-hour minimum down time spans one commitment block:

```math
v^{\text{shut down}}_{\text{smr},7:12} \leq v^{\text{available units}}_{\text{smr},7:12} - v^{\text{units on}}_{\text{smr},7:12}
```

The output constraints still use the hourly flow blocks and the `units_on` value belonging to the six-hour block that contains each hour. Since `smr` has no `maximum_up_time`, it can stay on for the whole representative period.

#### Three-hour 3var with two-hour flows: `ccgt`

The `ccgt` commitment blocks are `1:3`, `4:6`, `7:9`, and so on. Its two-hour output flow creates the highest-resolution blocks used by the output, logic, and ramping constraints. This is why the transition variables can be displayed with ranges such as `1:2`, `4:4`, and `7:8`, while the commitment variables remain indexed by `1:3`, `4:6`, and `7:9`.

The five-hour minimum up time becomes two three-hour commitment blocks. At the block starting at hour 7:

```math
v^{\text{start up}}_{\text{ccgt},4:4} + v^{\text{start up}}_{\text{ccgt},7:8} \leq v^{\text{units on}}_{\text{ccgt},7:9}
```

The one-hour minimum down time occupies only the current commitment block:

```math
v^{\text{shut down}}_{\text{ccgt},7:8} \leq v^{\text{available units}}_{\text{ccgt},7:9} - v^{\text{units on}}_{\text{ccgt},7:9}
```

The seven-hour maximum up time becomes three commitment blocks, so a unit that is on in the block starting at hour 7 must have started in one of the blocks starting at hours 1, 4, or 7:

```math
v^{\text{units on}}_{\text{ccgt},7:9} \leq v^{\text{start up}}_{\text{ccgt},1:2} + v^{\text{start up}}_{\text{ccgt},4:4} + v^{\text{start up}}_{\text{ccgt},7:8}
```

The rounding makes the effective maximum up time nine hours instead of seven. This example shows why minimum and maximum times should be chosen with the asset resolution in mind. If a five-hour minimum is materially different from six hours, or a seven-hour maximum from nine hours, a three-hour commitment resolution is too coarse to represent it exactly.

The three cases can be summarized as follows:

- `ocgt`: hourly commitment and output blocks; 3 h minimum up time occupies three blocks, 2 h minimum down time occupies two blocks, and 4 h maximum up time occupies four blocks.
- `smr`: six-hour commitment blocks with hourly output; 12 h minimum up time occupies two commitment blocks, 6 h minimum down time occupies one block, and there is no maximum up time.
- `ccgt`: three-hour commitment blocks with two-hour output; 5 h minimum up time occupies two commitment blocks (an effective 6 h), 1 h minimum down time occupies one block, and 7 h maximum up time occupies three commitment blocks (an effective 9 h).

Finally, solve the modified case and inspect the transition variables. The plots use the same timeline as the previous examples, but now the markers identify the discrete transition decisions explicitly.

```@example unit-commitment-3var
TEM.solve_model!(energy_problem_3var)
TEM.save_solution!(energy_problem_3var)

units_on_3var = TIO.get_table(connection_3var, "var_units_on")
start_up_3var = TIO.get_table(connection_3var, "var_start_up")
shut_down_3var = TIO.get_table(connection_3var, "var_shut_down")

p_3var = plot(; layout = (3, 1), size = (900, 750), link = :x)
for (subplot, asset) in enumerate(("ocgt", "smr", "ccgt"))
    on = filter(row -> row.asset == asset, units_on_3var)
    startup = filter(row -> row.asset == asset, start_up_3var)
    shutdown = filter(row -> row.asset == asset, shut_down_3var)
    plot!(p_3var[subplot], on.time_block_start, on.solution; seriestype = :steppost, label = "units on", xlabel = "Hour", ylabel = asset)
    scatter!(p_3var[subplot], startup.time_block_start, startup.solution; label = "start-up", marker = :utriangle)
    scatter!(p_3var[subplot], shutdown.time_block_start, shutdown.solution; label = "shut-down", marker = :dtriangle)
end
p_3var
```

The key rules are therefore: asset partitions determine the commitment variables, flow partitions determine the output and ramping blocks, and minimum up/down times and maximum up times are rounded to whole commitment blocks. The `3var` formulation adds transition logic to the same flexible-resolution structure; it does not change how the underlying temporal intersections are constructed.

## [Storage Modeling](@id storage-modeling)

Energy storage systems can be broadly classified into two categories: seasonal and non-seasonal storage. Seasonal storage refers to assets that can store energy for more extended periods, usually spanning months or even years. Examples of such assets include hydro reservoirs, hydrogen storage in salt caverns, or empty gas fields. On the other hand, non-seasonal storage refers to assets that can store energy only for a few hours, such as batteries or small pumped-hydro storage units.

Both storage categories can be represented in _TulipaEnergyModel.jl_ using the representative periods approach:

- _Non-seasonal storage_: When the storage capacity of an asset is lower than the total length of representative periods, like in the case of a battery with a storage capacity of 4 hours and representative periods of 24-hour timesteps, rep-period constraints should be applied.
- _Seasonal storage_: When the storage capacity of an asset is greater than the total length of representative periods, like in the case of a hydroplant with a storage capacity of a month and representative periods of 24-hour timesteps, inter-period constraints should be applied.

The equations of rep-period and inter-period constraints for energy storage are available in the [`mathematical formulation`](@ref formulation). An example is shown in the following section to explain these concepts. In addition, the section [`seasonal and non-seasonal storage setup`](@ref seasonal-setup) shows how to set the parameters in the model to consider each type in the storage assets.

### Example to Model Seasonal and Non-seasonal Storage

We use the example in the folder [`test/inputs/Storage`](https://github.com/TulipaEnergy/TulipaEnergyModel.jl/tree/main/test/inputs/Storage) to explain how all these concepts come together in _TulipaEnergyModel.jl_.

Let's first look at this feature's most relevant input data in the input files. Here, we show only the storage assets and the appropriate columns for this example, but all the input data can be found in the previously mentioned folder.

```@example seasonal-storage
using DataFrames # hide
using CSV # hide
input_dir = "../../test/inputs/Storage" # hide
assets_data = CSV.read(joinpath(input_dir, "asset-both.csv"), DataFrame) # hide
graph_assets = CSV.read(joinpath(input_dir, "asset.csv"), DataFrame) # hide
assets = leftjoin(graph_assets, assets_data, on=:asset) # hide
filtered_assets = assets[assets.type .== "storage", ["asset", "type", "capacity", "capacity_storage_energy", "use_inter_period_constraints", "inter_period_storage_level_bounds"]] # hide
```

The `use_inter_period_constraints` parameter specifies whether a storage asset employs inter-period constraints. The `phs` has a capacity of 0.1 GW and a storage capacity of 4.8 GWh, corresponding to a 48-hour discharge duration, and utilizes `inter_period_only` bounds. The `flow_battery` has a capacity of 0.05 GW and 0.5 GWh of storage capacity, equating to a 10-hour discharge duration, and employs `inter_and_intra_rep_period` because it manages energy both within and across periods. This option applies conservative intra-representative-period envelopes on top of the inter-period storage bounds, enabling the mid-duration flow battery to use the inter-period storage-level formulation while maintaining intra-period chronological tracking. As a result, the 10-hour flow battery can transfer energy between periods while keeping storage levels within the specified bounds inside each period.

In contrast, the `battery` and the `caes` only use rep-period constraints with rep-period-storage level variables (i.e., $v^{\text{rep-period-storage}}_{\text{battery},k,b_k}$ and $v^{\text{rep-period-storage}}_{\text{caes},k,b_k}$), so they cannot shift energy between periods. In addition, both have 0.01 GW capacity with 0.02 GWh of storage capacity (i.e., 2-hour discharge duration). The `caes` also has an auxiliary output that is kept out of its storage balance to represent its CO2 emissions; see the [flow coefficients](@ref coefficient-for-storage-constraints) section of the user guide.

The `rep-periods-data` file has information on the representative periods in the example. We have three representative periods, each with 24 timesteps and hourly resolution, representing a day. The figure below shows the availability profile of the renewable energy sources in the example.

```@example seasonal-storage
rp_file = "../../test/inputs/Storage/rep-periods-data.csv" # hide
rp = CSV.read(rp_file, DataFrame, header = 1) # hide
```

```@example seasonal-storage
using Plots # hide
plot_style = ( # hide
    fontfamily = "Computer Modern", # hide
    titlefontsize = 16, # hide
    guidefontsize = 14, # hide
    tickfontsize = 11, # hide
    legendfontsize = 12, # hide
    left_margin = 6Plots.mm, # hide
    bottom_margin = 4Plots.mm, # hide
) # hide
assets_profiles = CSV.read(joinpath(input_dir, "assets-profiles.csv"), DataFrame, header = 1) # hide
profiles = CSV.read(joinpath(input_dir, "profiles-rep-periods.csv"), DataFrame, header = 1) # hide
availability = innerjoin( # hide
    profiles, # hide
    assets_profiles[assets_profiles.profile_type .== "availability", ["asset", "profile_name"]], # hide
    on = :profile_name, # hide
) # hide
rep_periods = sort(unique(availability.rep_period)) # hide
p = plot(; layout = grid(length(rep_periods), 1), size = (800, 800), plot_style...) # hide
for (i, k) in enumerate(rep_periods) # hide
    df = availability[availability.rep_period .== k, :] # hide
    for (a, c) in (("solar", :orange), ("wind", :darkgreen)) # hide
        rows = df[df.asset .== a, :] # hide
        plot!(p[i], rows.timestep, rows.value; label = a, color = c, linewidth = 3) # hide
    end # hide
    plot!( # hide
        p[i]; # hide
        title = "Representative period \$k = $k\$", # hide
        ylabel = "[p.u.]", # hide
        ylims = (0, 1), # hide
        xticks = 1:24, # hide
        legend = (i == 1 ? :topleft : false), # hide
        xlabel = (i == length(rep_periods) ? "Timesteps \$b_k\$ [h]" : ""), # hide
    ) # hide
end # hide
p # hide
```

The `rep-periods-mapping` relates each representative period with the periods in the timeframe. We have seven periods in this case, meaning the timeframe is a week. Each value in the file indicates the weight of each representative period in the timeframe period. Notice that each period is composed of a linear combination of the representative periods. For more details on obtaining the representative periods and the weights, please look at [_TulipaClustering.jl_](https://github.com/TulipaEnergy/TulipaClustering.jl). For the sake of readability, we show here the information in the file in tabular form:

```@example seasonal-storage
map_file = "../../test/inputs/Storage/rep-periods-mapping.csv" # hide
map = CSV.read(map_file, DataFrame, header = 1) # hide
unstacked_map = unstack(map, :period, :rep_period, :weight) # hide
rename!(unstacked_map, ["period", "k=1", "k=2", "k=3"]) # hide
unstacked_map[!,["k=1", "k=2", "k=3"]] = convert.(Float64, unstacked_map[!,["k=1", "k=2", "k=3"]]) # hide
unstacked_map # hide
```

The file `assets-timeframe-partitions` has the information on how often we want to evaluate the inter-period constraints that combine the information of the representative periods. In this example, the file is missing in the folder, meaning that the default of a `uniform` distribution of one period will be use in the model, see [model parameters](@ref table-schemas) section. This assumption implies that the model will check the inter-period-storage level every day of the week timeframe.

!!! info
    For the sake of simplicity, we show how using three representative days can recover part of the chronological information of one week. The same method can be applied to more representative periods to analyze the seasonality across a year or longer timeframe.

Now let's solve the example and explore the results:

```@example seasonal-storage
using DuckDB, TulipaIO, TulipaEnergyModel

input_dir = "../../test/inputs/Storage" # hide
# input_dir should be the path to the Storage example
connection = DBInterface.connect(DuckDB.DB)
read_csv_folder(connection, input_dir; schemas = TulipaEnergyModel.schema_per_table_name)
energy_problem = run_scenario(connection; show_log = :none)
```

Since the `battery` and the `caes` are not seasonal, they only have results for the rep-period-storage level of each representative period, as shown in the following figure:

```@example seasonal-storage
storage_levels = TulipaIO.get_table(connection, "var_storage_level_intra_rep_period") # hide
rep_period_assets = sort(unique(storage_levels.asset)) # hide
p = plot(; # hide
    layout = grid(length(rep_period_assets), 1), # hide
    size = (800, 400 * length(rep_period_assets)), # hide
    plot_style..., # hide
) # hide
for (i, a) in enumerate(rep_period_assets) # hide
    df = storage_levels[storage_levels.asset .== a, :] # hide
    for k in sort(unique(df.rep_period)) # hide
        rows = df[df.rep_period .== k, :] # hide
        plot!(p[i], rows.time_block_end, rows.solution; label = "\$k = $k\$", linewidth = 3) # hide
    end # hide
    plot!( # hide
        p[i]; # hide
        title = "Intra-storage level for the $a", # hide
        ylabel = "[GWh]", # hide
        xticks = 1:24, # hide
        legend = :topleft, # hide
        legendtitle = "Representative period", # hide
        xlabel = (i == length(rep_period_assets) ? "Timesteps \$b_k\$ [h]" : ""), # hide
    ) # hide
end # hide
p # hide
```

The `phs` and `flow_battery` have results for the inter-period-storage level. Since we defined the period partition as 1, we get results for each period (i.e., day). We can see that the inter-period constraints in the model keep track of their storage levels through the whole timeframe definition (i.e., week). The `flow_battery` additionally uses the intra-representative-period envelopes that enforces its storage-level to be within bounds also within periods.

```@example seasonal-storage
seasonal_storage_levels = TulipaIO.get_table(connection, "var_storage_level_inter_period") # hide
p = plot(; size = (800, 500), plot_style...) # hide
for a in sort(unique(seasonal_storage_levels.asset)) # hide
    df = seasonal_storage_levels[seasonal_storage_levels.asset .== a, :] # hide
    plot!(p, df.period_block_end, df.solution; label = a, linewidth = 3) # hide
end # hide
plot!( # hide
    p; # hide
    title = "Inter-storage level", # hide
    xlabel = "Periods \$p\$ [days]", # hide
    ylabel = "[GWh]", # hide
    xticks = 1:7, # hide
    legend = :topleft, # hide
) # hide
p # hide
```

In this example, we have demonstrated how to partially recover chronological information for both a storage asset with a longer discharge duration than the representative period (`phs`) and a short-duration asset using conservative inter- and intra-representative-period bounds (`flow_battery`). This feature enables us to model both short- and long-term storage in _TulipaEnergyModel.jl_.

## [Multi-year Investment Modeling](@id multi-year-investment-modeling)

_TulipaEnergyModel.jl_ supports multi-year investment planning, where investment and decommissioning decisions are made across multiple milestone years (e.g., 2030 and 2050) to model long-term pathways. Two fundamental aspects govern how the model handles these decisions: the **vintage method**, which determines how units from different commissioning years are represented in the model, and the **economic representation**, which ensures that costs occurring at different points in time are properly discounted and compared.

### [Vintage Modeling](@id vintage-modeling)

When an energy system is modeled over multiple years, assets commissioned at different times may coexist in the same milestone year. For example, in milestone year 2050, the system may include wind turbines built in 2020, 2030, and 2050 — each potentially having different performance characteristics (e.g., capacity factors or efficiencies) due to technological evolution. The **vintage method** controls how the model treats these coexisting units from different commissioning years (vintages).

The `vintage_method` parameter in the `asset` table determines which method is used. There are three options:

- **Aggregated** (`vintage_method = "aggregated"`): All units available in a milestone year are treated identically, regardless of when they were commissioned. Their profiles and efficiencies are assumed to be the same. This is the simplest and most compact approach, producing the fewest variables and constraints. It is the **default** method and is suitable when vintage-specific differences are negligible.

- **Compact profiles** (`vintage_method = "compact_profiles"`): Units are tracked by commission year, allowing each vintage to have its own availability profile. For instance, a wind turbine built in 2020 can use a different capacity factor profile than one built in 2050. This method introduces additional terms in the capacity constraints but does not add new flow variables, and hence the the model size is comparable to that of the aggregated method. It is the go-to choice for **capacity-factor-constrained producers** such as wind and solar producers.

- **Compact efficiencies** (`vintage_method = "compact_efficiencies"`): This method allows vintage-specific **efficiencies for conversion assets**. It introduces **vintage flow variables** that represent the output of each vintage separately, which are then linked to the standard flow variables through a summation constraint. This is the most detailed method and produces the largest model. It is the choice if efficiencies for conversion vintages matter.

!!! info "Which asset types support which methods?"
    The `compact_profiles` methods can only be applied to **producer** and the `compact_efficiencies` method to **conversion** assets. **Consumer**, **storage**, and **transport** assets always use the `aggregated` method.

The aggregated method keeps the model small by not tracking which vintage the decommissioned units belong to. This is exact as long as no decommissioned vintage reaches the end of its technical lifetime within the planning horizon. When the planning horizon is longer than the technical lifetime of a decommissionable asset, the units invested in a year and decommissioned later leave the available units twice: once when they are decommissioned, and again when their vintage reaches the end of its technical lifetime. The available units are then underestimated, which discourages decommissioning or leads to extra investments.

For example, take an asset with a technical lifetime of 20 years and milestone years: 2030, 2040, and 2050, as shown in the table below. (w/o considering initial units) The model invests in 2 units in 2030, then invests in another 2 units and decommissions 1 of the 2030 units in 2040. In 2050, the remaining unit of 2030 vintage has expired, so 2 units should remain available. However, the aggregated method subtracts again the earlier decommissioned 2030 vintage unit and computes $2 - 1 = 1$, because it doesn't distinguish the origin (vintage) of units decommissioned in milestone year 2040. The compact methods track decommissioning by vintage and do not have this issue.

| milestone_year | $v^{inv}$ | $v^{decom}$        | $v_{a,y}^{avail}$ (aggregated) | $v_{a,y}^{avail}$ (compact vintage) |
|:--------------:|:---------:|:------------------:|:------------------------------:|:-----------------------------------:|
| 2030 (10Y)     | 2 [v30]   | 0                  | 2                              | 2                                   |
| 2040 (10Y)     | 2 [v40]   | 1 [v30], 0 [v40]   | 3 = 2 + 2 - 1                  | 3 = (2 - 1) [v30] + (2 - 0) [v40]   |
| 2050 (10Y)     | 0         | 0                  | 1 = 2 - 1                      | 2 = 2 - 0 [v40]                     |

!!! warning "Decommissioning when the planning horizon is longer than the technical lifetime"
    Choose the vintage method as follows when the planning horizon is longer than the technical lifetime of a decommissionable asset:
    - For **producer** and **conversion** assets, use `compact_profiles` or `compact_efficiencies`.
    - For **storage** and **transport** assets, which only support the `aggregated` method, either keep the planning horizon within their technical lifetime or do not make them decommissionable.
    - **Consumer** assets are not affected, because the model neither invests in nor decommissions them.

!!! tip "Vintage method vs. investment decisions"
    The `vintage_method` parameter only controls **how vintage units are represented** in the model (i.e., whether they are aggregated or tracked individually). It does **not** control whether investment or decommissioning occurs. Those decisions are governed by separate parameters:
    - `investable` (in `asset_milestone`): whether new investment is allowed at a given milestone year.
    - `decommissionable` (in `asset_both`): whether existing or invested units can be decommissioned.

For the full mathematical formulation of the vintage methods, including the expressions for available units and the capacity constraints under each method, see the [`mathematical formulation`](@ref formulation). For instructions on how to set up the input data, see [multi-year investments setup](@ref multi-year-setup). For more details on the theory, see [Wang and Morales-España (2025)](@ref scientific-refs).

### [Economic Representation](@id economic-representation)

In a multi-year investment model, costs incurred at different points in time are not directly comparable. An investment made in 2030 and one made in 2050 must be brought to a common reference point to be meaningfully compared in the objective function. _TulipaEnergyModel.jl_ handles this through **discounting**, which converts all costs to their present value at a chosen reference year.

The model uses two types of discount rates:

- **Social discount rate** (`discount_rate` in the `model_parameters` table): A system-wide rate that reflects the societal time preference for money. It is used to discount all costs — investment, fixed, and operational — to a common **discount year** (`discount_year` in the same table). By default, the discount rate is 0 and the discount year is the earliest milestone year.

- **Technology-specific discount rate** (`discount_rate` in the `asset` table): A rate specific to each technology that captures its financing cost or risk premium. It is used internally for two purposes:
  - **Annualizing investment costs**: Converting a lump-sum investment cost into equivalent annual payments over the asset's economic lifetime.
  - **Computing salvage values**: Determining the residual value of an investment whose economic lifetime extends beyond the last modeled year.

The key derived quantities in the economic representation are:

- **Annualized cost**: The investment cost of an asset spread over its `economic_lifetime` using the technology-specific discount rate. This converts a one-time capital expenditure into a series of equal annual payments.
- **Salvage value**: If an asset invested in a milestone year has an economic lifetime that extends past the modeling horizon, the portion of the annualized cost falling beyond the last milestone year is credited back as a salvage value, ensuring that the model does not overcharge for assets that outlive the study period.
- **Discount year**: The reference year to which all costs are discounted. It defaults to the minimum of the user-provided value and the first milestone year.

!!! warning "Nominal cost inputs"
    Since the model explicitly discounts costs, all input cost parameters (e.g., `investment_cost`, `fixed_cost`, `variable_cost`) should be provided in the nominal costs of the relevant year. For example, if modeling investments in 2030 and 2050, the `investment_cost` for each year should reflect the expected cost at that time.

For the full mathematical formulation of the discounting factors, annualized costs, and salvage values, see the [`mathematical formulation`](@ref formulation). For instructions on how to set up the economic parameters, see [multi-year investments setup](@ref multi-year-setup). For more details on the theory, see [Wang and Tejada-Arango (2025)](@ref scientific-refs).

## [Flexible Time Resolution in the Direct Current Optimal Power Flow Constraints](@id flex-time-res-dc-opf)

In this section, we show how flexible time resolution is applied when considering the model's direct current optimal power flow (DC-OPF) constraint. Let's consider the example in the folder [`test/inputs/Power-flow`](https://github.com/TulipaEnergy/TulipaEnergyModel.jl/tree/main/test/inputs/Power-flow) to explain how this constraint is created in _TulipaEnergyModel.jl_ when having the flexible time resolution.

The following example demonstrates the impact of the DC-OPF constraints on system behavior. In this setup, demand can be met by two sources: `ccgt`and `hub`. The `hub` itself can receive energy from both `ccgt` and `electricity imports`. In the absence of power flow constraints, the model may choose to satisfy 100% of the demand directly via the `ccgt` to `demand` flow. However, when DC-OPF constraints are enforced, all three transport flows — `ccgt` to `demand`, `ccgt` to `hub`, and `hub` to `demand` must comply with the physical laws governing power flow. As a result, it becomes infeasible to supply the entire demand solely through the `ccgt` to `demand` path. Instead, the solution must account for the distribution of flows in accordance with the DC-OPF model.

![power-flow-example](./figs/power_flow_example.png)

The `assets-rep-periods-partitions` file defines the time resolution for the assets in the `partition` column. Here we set the time resolution to 8h for the `ccgt`, 4h for the `demand`, 2h for the `hub`, and 1h for the `import`.

```@example power-flow
using DataFrames # hide
using CSV # hide
input_dir = "../../test/inputs/Power-flow" # hide
assets_partitions_data = CSV.read(joinpath(input_dir, "assets-rep-periods-partitions.csv"), DataFrame, header = 1) # hide
filtered_assets_partitions = assets_partitions_data[!, ["asset", "specification", "partition"]] # hide
```

!!! info "Do you still remember what resolution of the assets is used for?"
    1. The resolutions of the assets determine the resolution of the unit commitment variables (when UC constraints are applied), storage level variables, and electricity angle variables (when DC-OPF constraints are applied).
    2. It is important to note that these resolutions do not dictate the resolution of the balance constraints. Instead, the resolution of balance constraints is derived from the rules outlined in the table under the section [`flexible time resolution`](@ref flex-time-res).

The `flows-rep-periods-partitions` file defines the time resolution for the flows, as shown below.

```@example power-flow
using DataFrames # hide
using CSV # hide
input_dir = "../../test/inputs/Power-flow" # hide
flows_partitions_data = CSV.read(joinpath(input_dir, "flows-rep-periods-partitions.csv"), DataFrame, header = 1) # hide
filtered_flows_partitions = flows_partitions_data[!, ["from_asset", "to_asset", "specification", "partition"]] # hide
```

### The Core Model

#### DC-OPF Constraints

The DC-OPF constraint is applied to every transport flow that utilizes the DC-OPF method. The resolution at which this constraint is enforced is determined by the highest resolution among the flow itself and its adjacent (neighboring) assets. To illustrate how this works in practice, we now examine each relevant flow individually.

The resolution of the DC-OPF constraint for flow `ccgt` to `hub` is 2h:

```math
\begin{aligned}
& \text{DC-OPF}_{(\text{ccgt}, \text{hub}),1:2}: \\
& \qquad v^{\text{flow}}_{(\text{ccgt},\text{hub}),1:2} = \frac{p^{\text{power system base}}}{p^{\text{reactance}}_{\text{ccgt},\text{hub}}} (v^{\text{electricity angle}}_{\text{ccgt},1:8} - v^{\text{electricity angle}}_{\text{hub},1:2}) \\
\end{aligned}
```

The resolution of the DC-OPF constraint for flow `ccgt` to `demand` is 4h:

```math
\begin{aligned}
& \text{DC-OPF}_{(\text{ccgt}, \text{demand}),1:4}: \\
& \qquad v^{\text{flow}}_{(\text{ccgt},\text{demand}),1:4} = \frac{p^{\text{power system base}}}{p^{\text{reactance}}_{\text{ccgt},\text{demand}}} (v^{\text{electricity angle}}_{\text{ccgt},1:8} - v^{\text{electricity angle}}_{\text{demand},1:4}) \\
\end{aligned}
```

The resolution of the DC-OPF constraint for flow `hub` to `demand` is 2h:

```math
\begin{aligned}
& \text{DC-OPF}_{(\text{hub}, \text{demand}),1:2}: \\
& \qquad v^{\text{flow}}_{(\text{hub},\text{demand}),1:2} = \frac{p^{\text{power system base}}}{p^{\text{reactance}}_{\text{hub},\text{demand}}} (v^{\text{electricity angle}}_{\text{hub},1:2} - v^{\text{electricity angle}}_{\text{demand},1:4}) \\
\end{aligned}
```

#### Consumer Balance Constraints

For `demand`, consumer balance applies. This constraint operates at the highest resolution among all incoming and outgoing flows connected to the asset. In this case, `demand` receives two incoming flows: `ccgt` to `demand` in 4h and `hub` to `demand` in 2h. As a result, the consumer balance is enforced in 2h resolution, which is the highest of the two.

```math
\begin{aligned}
& \text{consumer\_balance}_{\text{demand},1:2}: \\
& \qquad v^{\text{flow}}_{(\text{ccgt},\text{demand}),1:4} + v^{\text{flow}}_{(\text{hub},\text{demand}),1:2} \leq p^{\text{peak demand}}_{\text{demand}} \cdot \frac{\sum_{b=1}^{2} p^{\text{demand profile}}_{\text{demand},b}}{2} \\\\
\end{aligned}
```

#### Consumer Balance Constraints for the Hub

For `hub`, consumer balance applies. This constraint also operates at the highest resolution among all incoming and outgoing flows connected to the asset. In this case, `hub` receives two incoming flows: `ccgt` to `hub` in 2h and `import` to `hub` in 2h, and an outgoing flow `hub` to `demand` in 2h. As a result, the consumer balance is enforced in 2h resolution, which is the highest of the three.

```math
\begin{aligned}
& \text{consumer\_balance}_{\text{demand},1:2}: \\
& \qquad v^{\text{flow}}_{(\text{ccgt},\text{hub}),1:2} + v^{\text{flow}}_{(\text{import},\text{hub}),1:2} = v^{\text{flow}}_{(\text{hub},\text{demand}),1:2}  \\
\end{aligned}
```

The abovementioned constraints are functioning as intended, resulting in a feasible optimization problem.

### Model Feasibility Issues

Model feasibility can be compromised in two key ways:

- Incorrect flow resolutions — If the temporal resolutions of flows are not aligned with those of their neighboring assets, or if they violate resolution consistency rules, the model may become infeasible or produce redundant variables.

- Poorly defined problem topology — If the graph structure (i.e., the set of assets and their connecting flows) is not well-constructed — such as having insufficient connectivity at key assets like balancing consumers — the model may lack the necessary degrees of freedom to satisfy constraints, particularly under DC-OPF formulations.

Let's first elaborate on the first case.

#### Incorrect Flow Resolutions: Why Enforce the Flow Resolution This Way?

This raises a valid question. To explore this further, let’s consider a scenario with an even higher resolution. Suppose we now set the resolution of the flow from `ccgt` to `hub` to 1h. According to the modeling rules, this means the DC-OPF constraint must also be enforced at 1h resolution, as it must match the highest resolution among the flow and its neighboring assets.

```math
\begin{aligned}
& \text{DC-OPF}_{(\text{ccgt}, \text{hub}),1:1}: \\
& \qquad v^{\text{flow}}_{(\text{ccgt},\text{hub}),1:1} = \frac{p^{\text{power system base}}}{p^{\text{reactance}}_{\text{ccgt},\text{hub}}} (v^{\text{electricity angle}}_{\text{ccgt},1:8} - v^{\text{electricity angle}}_{\text{hub},1:2}) \\
& \text{DC-OPF}_{(\text{ccgt}, \text{hub}),2:2}: \\
& \qquad v^{\text{flow}}_{(\text{ccgt},\text{hub}),2:2} = \frac{p^{\text{power system base}}}{p^{\text{reactance}}_{\text{ccgt},\text{hub}}} (v^{\text{electricity angle}}_{\text{ccgt},1:8} - v^{\text{electricity angle}}_{\text{hub},1:2}) \\
\end{aligned}
```

Interestingly, in this setup, the right-hand sides (RHS) of the DC-OPF equations remain the same across time steps. This leads to the creation of two separate flow variables $v^{\text{flow}}_{(\text{ccgt},\text{hub}),1:1}$ and $v^{\text{flow}}_{(\text{ccgt},\text{hub}),2:2}$.

However, since the RHS values are identical, one of these variables becomes redundant. This redundancy highlights a key modeling insight: not every combination of resolutions is viable or meaningful. Introducing unnecessarily high resolution without corresponding variation in the system can lead to inefficient formulations.

!!! warning "The flow resolution must be defined as the highest between the resolutions of its adjacent (neighboring) assets!"
    1. Higher resolution can improve temporal accuracy but may lead to formulation inefficiencies, such as redundant variables or unnecessarily large problem sizes, as illustrated in the previous example.
    2. Lower resolution, on the other hand, may result in an infeasible model if it fails to capture the necessary dynamics or violates resolution consistency rules (e.g., with neighboring assets or constraints).

#### Poorly Defined Problem Topology: Why Include Import?

It is considered good modeling practice to connect the balancing consumer asset to more than two flows.

- Without DC-OPF constraints, having only two flows connected to the consumer is not ideal but still valid. In such cases, the consumer simply acts as a passive energy transfer point.
- With DC-OPF constraints, however, having only two flows connected to the consumer (e.g., `ccgt` to `hub` and `hub` to `demand`, without import) becomes incorrect. Let's show the issue below.

Firstly of all, we list the consumer balance and the two DC-OPF constraints for `1:2` and `3:4` as follows.

```math
\begin{aligned}
& \text{consumer\_balance}_{\text{demand},1:2}: \\
& \qquad v^{\text{flow}}_{(\text{ccgt},\text{hub}),1:2} = v^{\text{flow}}_{(\text{hub},\text{demand}),1:2}  \\
& \text{consumer\_balance}_{\text{demand},3:4}: \\
& \qquad v^{\text{flow}}_{(\text{ccgt},\text{hub}),3:4} = v^{\text{flow}}_{(\text{hub},\text{demand}),3:4}  \\
& \text{DC-OPF}_{(\text{ccgt}, \text{hub}),1:2}: \\
& \qquad v^{\text{flow}}_{(\text{ccgt},\text{hub}),1:2} = \frac{p^{\text{power system base}}}{p^{\text{reactance}}_{\text{ccgt},\text{hub}}} (v^{\text{electricity angle}}_{\text{ccgt},1:8} - v^{\text{electricity angle}}_{\text{hub},1:2}) \\
& \text{DC-OPF}_{(\text{ccgt}, \text{hub}),3:4}: \\
& \qquad v^{\text{flow}}_{(\text{ccgt},\text{hub}),3:4} = \frac{p^{\text{power system base}}}{p^{\text{reactance}}_{\text{ccgt},\text{hub}}} (v^{\text{electricity angle}}_{\text{ccgt},1:8} - v^{\text{electricity angle}}_{\text{hub},3:4}) \\
& \text{DC-OPF}_{(\text{hub}, \text{demand}),1:2}: \\
& \qquad v^{\text{flow}}_{(\text{hub},\text{demand}),1:2} = \frac{p^{\text{power system base}}}{p^{\text{reactance}}_{\text{hub},\text{demand}}} (v^{\text{electricity angle}}_{\text{hub},1:2} - v^{\text{electricity angle}}_{\text{demand},1:4}) \\
& \text{DC-OPF}_{(\text{hub}, \text{demand}),3:4}: \\
& \qquad v^{\text{flow}}_{(\text{hub},\text{demand}),3:4} = \frac{p^{\text{power system base}}}{p^{\text{reactance}}_{\text{hub},\text{demand}}} (v^{\text{electricity angle}}_{\text{hub},3:4} - v^{\text{electricity angle}}_{\text{demand},1:4}) \\
\end{aligned}
```

Next, we substitute the DC-OPF constraints into the consumer balance. After some algebraic rearrangements, we obtain the following simplified expression:

```math
\begin{aligned}
& \qquad v^{\text{electricity angle}}_{\text{hub},1:2} = v^{\text{electricity angle}}_{\text{hub},3:4}
\end{aligned}
```

Guess what? We have identified one redundant variable. Now, by examining the following two DC-OPF constraints more closely, we may uncover additional issues:

```math
\begin{aligned}
& \text{DC-OPF}_{(\text{hub}, \text{demand}),1:2}: \\
& \qquad v^{\text{flow}}_{(\text{hub},\text{demand}),1:2} = \frac{p^{\text{power system base}}}{p^{\text{reactance}}_{\text{hub},\text{demand}}} (v^{\text{electricity angle}}_{\text{hub},1:2} - v^{\text{electricity angle}}_{\text{demand},1:4}) \\
& \text{DC-OPF}_{(\text{hub}, \text{demand}),3:4}: \\
& \qquad v^{\text{flow}}_{(\text{hub},\text{demand}),3:4} = \frac{p^{\text{power system base}}}{p^{\text{reactance}}_{\text{hub},\text{demand}}} (v^{\text{electricity angle}}_{\text{hub},3:4} - v^{\text{electricity angle}}_{\text{demand},1:4}) \\
\end{aligned}
```

We now actually have:

```math
\begin{aligned}
& \qquad v^{\text{flow}}_{(\text{hub},\text{demand}),1:2} = v^{\text{flow}}_{(\text{hub},\text{demand}),3:4}
\end{aligned}
```

Leading to somewhere? Let's list the consumer balance:

```math
\begin{aligned}
& \text{consumer\_balance}_{\text{demand},1:2}: \\
& \qquad v^{\text{flow}}_{(\text{ccgt},\text{demand}),1:4} + v^{\text{flow}}_{(\text{hub},\text{demand}),1:2} \leq p^{\text{peak demand}}_{\text{demand}} \cdot \frac{\sum_{b=1}^{2} p^{\text{demand profile}}_{\text{demand},b}}{2} \\
& \text{consumer\_balance}_{\text{demand},3:4}: \\
& \qquad v^{\text{flow}}_{(\text{ccgt},\text{demand}),1:4} + v^{\text{flow}}_{(\text{hub},\text{demand}),3:4} \leq p^{\text{peak demand}}_{\text{demand}} \cdot \frac{\sum_{b=3}^{4} p^{\text{demand profile}}_{\text{demand},b}}{2} \\
\end{aligned}
```

Although the LHS of the two DC-OPF constraints are identical, their RHS differ. This discrepancy implies that the same variables are being forced to satisfy two conflicting conditions simultaneously. As a result, the model becomes infeasible.

## [Flexible Time Resolution in Assets with Multiple Input and Multiple Output (MIMO) and Flows Relationships](@id flex-time-res-mimo)

In this section, we show how flexible time resolution is applied when considering assets with Multiple Inputs and Multiple Outputs (MIMO) and flows relationship constraints. Let's consider the example in the folder [`test/inputs/MIMO`](https://github.com/TulipaEnergy/TulipaEnergyModel.jl/tree/main/test/inputs/MIMO) to explain how these constraints are created in _TulipaEnergyModel.jl_ when having the flexible time resolution. Here is a representation of the energy system in the example.

![mimo-example](./figs/mimo-example.png)

The example has two sources of energy `biomass` and `gas_market`, three conversion assets `power_plant`, `chp_backpressure`, and `chp_extraction`, two demands of energy represented by `electricity_demand` and `heat_demand`, and finally a by-product CO2 emissions that goes to the asset `atmosphere`. The table below shows the type of each asset. Notice that the `biomass` asset is modeled as a storage and the `atmosphere` as a consumer. We will return to these definitions later in this section, but bear with us and keep this in mind.

```@example mimo
using DataFrames # hide
using CSV # hide
input_dir = "../../test/inputs/MIMO" # hide
assets_data = CSV.read(joinpath(input_dir, "asset.csv"), DataFrame, header = 1) # hide
filtered_assets_data = assets_data[!, ["asset", "type", "capacity", "consumer_balance_sense"]] # hide
```

Notice that the `heat_demand` and the `atmosphere` are modeled as consumer assets with a sense $\geq$, meaning that the sum

As for the flexible time resolution, the `flows-rep-periods-partitions` file defines them for the flows in the energy system, as shown below. Here, the flows that go to the `atmosphere` have a uniform 24h resolution (i.e., daily); this will reduce the number of variables we need to account for the CO2 emissions and consider only one variable per day. The flows going out of the `gas_market` are every two hours, and the ones from the `biomass` every three hours. Why? Because we want to showcase in this example the fully flexible resolution in the model, however, in a real-life case study, the resolution will often be related to the energy carrier's dynamics or another expert's criteria to reduce the number of constraints.

```@example mimo
flows_partitions_data = CSV.read(joinpath(input_dir, "flows-rep-periods-partitions.csv"), DataFrame, header = 1) # hide
filtered_flows_partitions = flows_partitions_data[!, ["from_asset", "to_asset", "specification", "partition"]] # hide
```

!!! info "Do you still remember what resolution of the flows is used for?"
    The assets and flows resolution determine the resolution of the model constraints considering the rules outlined in the table under the section [`flexible time resolution`](@ref flex-time-res).

### Constraints for Flows Relationships

Thanks to the [`flexible asset connection`](@ref flex-asset-connection) in the model, any asset can have multiple inputs and outputs, as illustrated in the figure at the beginning of this section. By default, the flows corresponding to these inputs and outputs are independent of each other within the model. However, there are situations where these flows are related to each other. For example, by-products like CO2 emissions depend on the fuel consumption. Another instance is the residual heat produced by power plants, such as small modular reactors, when generating electricity. Additionally, combined heat and power (CHP) technologies can yield residual heat during electricity production and may have a more complex operational feasible region when generating both electricity and heat.

To model these interactions, we use a linear combination of flow variables known as flow relationships. These are outlined in the constraints found in the [`formulation section`](@ref flows-relationships-constraints). The relationships are defined in the `flows_relationships` file located in the example folder. In this section, we present these relationships in accordance with the constraints established in the model.

```@example mimo
flows_relationships_data = CSV.read(joinpath(input_dir, "flows-relationships.csv"), DataFrame, header = 1) # hide
flows_relationships_data[!, :flow_1] = "(" .* string.(flows_relationships_data.flow_1_from_asset) .* ", " .* string.(flows_relationships_data.flow_1_to_asset) .* ")" # hide
flows_relationships_data[!, :flow_2] = "(" .* string.(flows_relationships_data.flow_2_from_asset) .* ", " .* string.(flows_relationships_data.flow_2_to_asset) .* ")" # hide
filtered_flows_relationships = flows_relationships_data[!, ["flow_1", "sense", "constant", "ratio", "flow_2"]] # hide
```

The table illustrates that the `power_plant` asset has three flow relationships: one connecting electricity and heat outputs, and two relating to CO2 emissions released into the atmosphere, which vary depending on the fuel used for energy production. For the `chp_backpressure` asset, there are two relationships: one representing the fixed ratio between electricity and heat, and another concerning CO2 emissions. Lastly, the `chp_extraction` asset features a fixed ratio for CO2 emissions, along with a set of inequalities that define the feasible operating region for heat and electricity production. The following figure displays this feasible region:

![chp-extraction](./figs/chp-extraction.png)

```@example mimo
"""                                                                                        #hide
# To reproduce the chp extraction plot in Julia, use the following script                  #hide
using Plots                                                                                #hide
function plot_chp_extraction(                                                              #hide
    cb,                                                                                    #hide
    upper_cv_slope,                                                                        #hide
    lower_cv_slope,                                                                        #hide
    upper_cv_intercept,                                                                    #hide
    lower_cv_intercept,                                                                    #hide
    max_heat,                                                                              #hide
)                                                                                          #hide
    plot(;                                                                                 #hide
        dpi = 300,                                                                         #hide
        xlabel = "Heat (Q)",                                                               #hide
        ylabel = "Electricity (P)",                                                        #hide
        title = "CHP Extraction",                                                          #hide
        xlim = (0, round(max_heat) + 1),                                                   #hide
        ylim = (0, round(upper_cv_intercept) + 5),                                         #hide
    )                                                                                      #hide
    heat_1 = [lower_cv_intercept / (cb - lower_cv_slope), max_heat]                        #hide
    elec_1 = [cb * heat_1[1], cb * heat_1[2]]                                              #hide
    heat_2 = [0, max_heat]                                                                 #hide
    elec_2 = [                                                                             #hide
        upper_cv_intercept + upper_cv_slope * heat_2[1],                                   #hide
        upper_cv_intercept + upper_cv_slope * heat_2[2],                                   #hide
    ]                                                                                      #hide
    heat_3 = [0, lower_cv_intercept / (cb - lower_cv_slope)]                               #hide
    elec_3 = [                                                                             #hide
        lower_cv_intercept + lower_cv_slope * heat_3[1],                                   #hide
        lower_cv_intercept + lower_cv_slope * heat_3[2],                                   #hide
    ]                                                                                      #hide
    heat_4 = [max_heat, max_heat]                                                          #hide
    elec_4 = [cb * heat_4[2], upper_cv_intercept + upper_cv_slope * heat_4[2]]             #hide
    plot!(heat_1, elec_1; label = "")                                                      #hide
    plot!(heat_2, elec_2; label = "")                                                      #hide
    plot!(heat_3, elec_3; label = "")                                                      #hide
    plot!(heat_4, elec_4; label = "")                                                      #hide
    heat_filling = [0, lower_cv_intercept / (cb - lower_cv_slope), max_heat]               #hide
    elec_filling_lb = [upper_cv_intercept + lower_cv_slope * heat_filling[i] for i in 1:3] #hide
    elec_filling_ub = [                                                                    #hide
        lower_cv_intercept + lower_cv_slope * heat_filling[1],                             #hide
        lower_cv_intercept + lower_cv_slope * heat_filling[2],                             #hide
        cb * heat_filling[3],                                                              #hide
    ]                                                                                      #hide
    return plot!(                                                                          #hide
        heat_filling,                                                                      #hide
        elec_filling_lb;                                                                   #hide
        linewidth = 0,                                                                     #hide
        fillrange = elec_filling_ub,                                                       #hide
        fillalpha = 0.1,                                                                   #hide
        c = :grey,                                                                         #hide
        label = "Feasible operating region",                                               #hide
        fg_legend = :false,                                                                #hide
    )                                                                                      #hide
end                                                                                        #hide
cb = 1.8                                                                                   #hide
upper_cv_slope = -0.15                                                                     #hide
lower_cv_slope = -0.15                                                                     #hide
upper_cv_intercept = 35                                                                    #hide
lower_cv_intercept = 15                                                                    #hide
max_heat = 13.61                                                                           #hide
plot_chp_extraction(                                                                       #hide
    cb,                                                                                    #hide
    upper_cv_slope,                                                                        #hide
    lower_cv_slope,                                                                        #hide
    upper_cv_intercept,                                                                    #hide
    lower_cv_intercept,                                                                    #hide
    max_heat,                                                                              #hide
)                                                                                          #hide
savefig("chp-extraction.png")                                                              #hide
"""                                                                                        #hide
```

That looks cool 🤓 but, wait a minute! What about the flexible temporal resolution?

It's straightforward: When it comes to the constraints created by the flow relationships, the resulting resolution follows the highest resolution of the flows involved in the relationship. In simpler terms, this means it is determined by `max(flow1 resolution, flow2 resolution)`. Consequently, the resulting constraints are considered as energy constraints. Where do I find this information? Remember, the table in the section titled [`flexible time resolution`](@ref flex-time-res) summarizes all the rules 😉 .Now, let’s examine each relationship ($x \in \mathcal{X}$) closely:

- Relationship $x_1$ = **flow_1(power_plant, electricity_demand) and flow_2(power_plant, heat_demand)**: both flows have an hourly resolution (i.e., default value) since they don't have any definition in the `flows-rep-periods-partitions` file. Therefore, the flows relationship constraint is also hourly.

```math
\begin{aligned}
& \text{flows\_relationship}_{x_1, 1, 1:1}: \\
& v^{\text{flow}}_{(\text{power\_plant},\text{electricity\_demand}),1,1:1} =  4.0 \cdot v^{\text{flow}}_{(\text{power\_plant},\text{heat\_demand}),1,1:1} \\
& \text{flows\_relationship}_{x_1, 1, 2:2}: \\
& v^{\text{flow}}_{(\text{power\_plant},\text{electricity\_demand}),1,2:2} =  4.0 \cdot v^{\text{flow}}_{(\text{power\_plant},\text{heat\_demand}),1,2:2} \\
& ...
\end{aligned}
```

- Relationship `x_2` = **flow_1(power_plant, atmosphere) and flow_2(gas_market, power_plant)**: The first flow has an uniform resolution of 24h and the second flow has an uniform resolution of 2h in their definitions. Therefore, the flows relationship constraint is in the highest resolution of both, i.e., every 24h. In addition, the constraint accounts for the durations, so each flow variable is then multiply by the it.

```math
\begin{aligned}
& \text{flows\_relationship}_{x_2, 1, 1:24}: \\
& 24 \cdot v^{\text{flow}}_{(\text{power\_plant},\text{atmosphere}),1,1:24} =  0.1575 \cdot \sum_{b=1}^{12} 2 \cdot v^{\text{flow}}_{(\text{gas\_market},\text{power\_plant}),1,(2b-1):(2b)}
\end{aligned}
```

- Relationship $x_3$ = **flow_1(power_plant, atmosphere) and flow_2(biomass, power_plant)**: The first flow has an uniform resolution of 24h and the second flow has an uniform resolution of 3h in their definitions. Therefore, the flows relationship constraint is in the highest resolution of both, i.e., every 24h. In addition, the constraint accounts for the durations, so each flow variable is then multiply by the it.

```math
\begin{aligned}
& \text{flows\_relationship}_{x_3, 1, 1:24}: \\
& 24 \cdot v^{\text{flow}}_{(\text{power\_plant},\text{atmosphere}),1,1:24} =  0.15 \cdot \sum_{b=1}^{8} 3 \cdot v^{\text{flow}}_{(\text{biomass},\text{power\_plant}),1,(3b-2):(3b)}
\end{aligned}
```

- Relationship $x_4$ = **flow_1(chp_backpressure, electricity_demand) and flow_2(chp_backpressure, heat_demand)**: both flows have an hourly resolution (i.e., deafult value). Therefore, the flows relationship constraint is also hourly.

```math
\begin{aligned}
& \text{flows\_relationship}_{x_4, 1, 1:1}: \\
& v^{\text{flow}}_{(\text{chp\_backpressure},\text{electricity\_demand}),1,1:1} =  2.0 \cdot v^{\text{flow}}_{(\text{chp\_backpressure},\text{heat\_demand}),1,1:1} \\
& \text{flows\_relationship}_{x_4, 1, 2:2}: \\
& v^{\text{flow}}_{(\text{chp\_backpressure},\text{electricity\_demand}),1,2:2} =  2.0 \cdot v^{\text{flow}}_{(\text{chp\_backpressure},\text{heat\_demand}),1,2:2} \\
& ...
\end{aligned}
```

- Relationship $x_5$ = **flow_1(chp_backpressure, atmosphere) and flow_2(chp_backpressure, electricity_demand)**: The first flow has an uniform resolution of 24h and the second flow has an uniform resolution of 1h in their definitions. Therefore, the flows relationship constraint is in the highest resolution of both, i.e., every 24h. In addition, the constraint accounts for the durations, so each flow variable is then multiply by the it.

```math
\begin{aligned}
& \text{flows\_relationship}_{x_5, 1, 1:24}: \\
& 24 \cdot v^{\text{flow}}_{(\text{chp\_backpressure},\text{atmosphere}),1,1:24} =  0.18 \cdot \sum_{b=1}^{24} v^{\text{flow}}_{(\text{chp\_backpressure},\text{electricity\_demand}),1,b:b}
\end{aligned}
```

- Relationship $x_6$ = **flow_1(chp_extraction, electricity_demand) and flow_2(chp_extraction, heat_demand)**: both flows have an hourly resolution (i.e., deafult value). Therefore, the flows relationship constraint is also hourly.

```math
\begin{aligned}
& \text{flows\_relationship}_{x_6, 1, 1:1}: \\
& v^{\text{flow}}_{(\text{chp\_extraction},\text{electricity\_demand}),1,1:1} \geq  1.8 \cdot v^{\text{flow}}_{(\text{chp\_extraction},\text{heat\_demand}),1,1:1} \\
& \text{flows\_relationship}_{x_6, 1, 2:2}: \\
& v^{\text{flow}}_{(\text{chp\_extraction},\text{electricity\_demand}),1,2:2} \geq  1.8 \cdot v^{\text{flow}}_{(\text{chp\_extraction},\text{heat\_demand}),1,2:2} \\
& ...
\end{aligned}
```

- Relationship $x_7$ = **flow_1(chp_extraction, electricity_demand) and flow_2(chp_extraction, heat_demand)**: both flows have an hourly resolution (i.e., deafult value). Therefore, the flows relationship constraint is also hourly.

```math
\begin{aligned}
& \text{flows\_relationship}_{x_7, 1, 1:1}: \\
& v^{\text{flow}}_{(\text{chp\_extraction},\text{electricity\_demand}),1,1:1} \leq  35 - 0.15 \cdot v^{\text{flow}}_{(\text{chp\_extraction},\text{heat\_demand}),1,1:1} \\
& \text{flows\_relationship}_{x_7, 1, 2:2}: \\
& v^{\text{flow}}_{(\text{chp\_extraction},\text{electricity\_demand}),1,2:2} \leq  35 - 0.15 \cdot v^{\text{flow}}_{(\text{chp\_extraction},\text{heat\_demand}),1,2:2} \\
& ...
\end{aligned}
```

- Relationship $x_8$ = **flow_1(chp_extraction, electricity_demand) and flow_2(chp_extraction, heat_demand)**: both flows have an hourly resolution (i.e., deafult value). Therefore, the flows relationship constraint is also hourly.

```math
\begin{aligned}
& \text{flows\_relationship}_{x_8, 1, 1:1}: \\
& v^{\text{flow}}_{(\text{chp\_extraction},\text{electricity\_demand}),1,1:1} \geq  15 - 0.15 \cdot v^{\text{flow}}_{(\text{chp\_extraction},\text{heat\_demand}),1,1:1} \\
& \text{flows\_relationship}_{x_8, 1, 2:2}: \\
& v^{\text{flow}}_{(\text{chp\_extraction},\text{electricity\_demand}),1,2:2} \geq  15 - 0.15 \cdot v^{\text{flow}}_{(\text{chp\_extraction},\text{heat\_demand}),1,2:2} \\
& ...
\end{aligned}
```

- Relationship $x_9$ = **flow_1(chp_extraction, heat_demand) and flow_2(chp_extraction, electricity_demand)**: both flows have an hourly resolution (i.e., deafult value). Therefore, the flows relationship constraint is also hourly. This constraint represents a simple limit for the maximum heat flow.

```math
\begin{aligned}
& \text{flows\_relationship}_{x_9, 1, 1:1}: \\
& v^{\text{flow}}_{(\text{chp\_extraction},\text{heat\_demand}),1,1:1} \leq  13.61 \\
& \text{flows\_relationship}_{x_9, 1, 2:2}: \\
& v^{\text{flow}}_{(\text{chp\_extraction},\text{heat\_demand}),1,2:2} \leq  13.61 \\
& ...
\end{aligned}
```

- Relationship $x_{10}$ = **flow_1(chp_extraction, atmosphere) and flow_2(chp_extraction, electricity_demand)**: The first flow has an uniform resolution of 24h and the second flow has an uniform resolution of 1h in their definitions. Therefore, the flows relationship constraint is in the highest resolution of both, i.e., every 24h. In addition, the constraint accounts for the durations, so each flow variable is then multiply by the it.

```math
\begin{aligned}
& \text{flows\_relationship}_{x_{10}, 1, 1:24}: \\
& 24 \cdot v^{\text{flow}}_{(\text{chp\_extraction},\text{atmosphere}),1,1:24} =  0.108 \cdot \sum_{b=1}^{24} v^{\text{flow}}_{(\text{chp\_extraction},\text{electricity\_demand}),1,b:b}
\end{aligned}
```

### The Conversion Coefficient and the Conversion Balance Constraints

The [`conversion coefficient`](@ref coefficient-for-conversion-constraints) is a key parameter in the [`conversion balance constraints`](@ref conversion-balance-constraints), especially for assets with MIMO and flexible temporal resolution. Remember that only flows with conversion coefficient greater than zero are considered to determine the resolution of the conversion balance constraint. So, let's explore each conversion asset in the example.

- **power_plant**: This asset has two inputs and three outputs. However, the outputs to `heat_demand` and the `atmosphere` have a conversion coefficient of zero, as shown in the table below. This indicates that the constraint's resolution will be determined by the flows coming from the `biomass` and `gas_market`, alongside the output flow to `electricity_demand`. Therefore, the resolution for the conversion balance of this asset is: `max(3h, 2h, 1h) = 3h`.

```@example mimo
flows_commission_data = CSV.read(joinpath(input_dir, "flow-commission.csv"), DataFrame, header = 1) # hide
function filtered_asset(asset_to_filter::String) #hide
  return (flows_commission_data[!,"from_asset"] .== asset_to_filter) .||  #hide
         (flows_commission_data[!,"to_asset"] .== asset_to_filter)        #hide
end #hide
asset_to_filter = "power_plant" #hide
columns_to_filter = ["from_asset", "to_asset", "conversion_coefficient"] #hide
filtered_flows_commission_data = flows_commission_data[filtered_asset(asset_to_filter), columns_to_filter] # hide
```

- **chp_backpressure**: This asset has one input and three outputs. However, the output to `atmosphere` has a conversion coefficient of zero, as shown in the table below. This indicates that the constraint's resolution will be determined by the flow coming from the `gas_market`, alongside the outputs flows to `electricity_demand` and `heat_demand`. Therefore, the resolution for the conversion balance of this asset is: `max(2h, 1h, 1h) = 2h`.

```@example mimo
asset_to_filter = "chp_backpressure" #hide
filtered_flows_commission_data = flows_commission_data[filtered_asset(asset_to_filter), columns_to_filter] # hide
```

- **chp_extraction**: This asset has one input and three outputs. However, the output to `atmosphere` has a conversion coefficient of zero, as shown in the table below. This indicates that the constraint's resolution will be determined by the flow coming from the `gas_market`, alongside the outputs flows to `electricity_demand` and `heat_demand`. Therefore, the resolution for the conversion balance of this asset is: `max(2h, 1h, 1h) = 2h`.

```@example mimo
asset_to_filter = "chp_extraction" #hide
filtered_flows_commission_data = flows_commission_data[filtered_asset(asset_to_filter), columns_to_filter] # hide
```

### The Capacity Coefficient and the Maximum Capacity Constraints

The [`capacity_coefficient`](@ref coefficient-for-capacity-constraints) determines which output flows of an asset will be included in the [`capacity constraints`](@ref cap-constraints) for that asset. This parameter is particularly important when an asset has outputs that are by-products, such as CO2 emissions. For example, all outputs from conversion assets to the atmosphere have a coefficient of zero (as shown in the table below), indicating that they will not be considered in the capacity constraints.

```@example mimo
asset_to_filter = "atmosphere" #hide
columns_to_filter = ["from_asset", "to_asset", "capacity_coefficient"] #hide
filtered_flows_commission_data = flows_commission_data[filtered_asset(asset_to_filter), columns_to_filter] # hide
```

Remember that the capacity constraints resolution are defined in the lowest resolution of the output flows since it is a power constraint. Notice that all the conversion assets have three outputs `electricity_demand`, `heat_demand`, and `atmosphere`. Therefore, the resolution for the output capacity constraint of those assets is: `min(1h, 1h, 24h) = 1h`.

### The Atmosphere as a Consumer Asset

From the following table, you can see that the `atmosphere` asset is modeled as a consumer assets with a sense $\geq$, meaning that the sum of all inputs needs to be greater than the `peak_demand`, i.e., greater than zero in this case.

```@example mimo
assets_milestone_data = CSV.read(joinpath(input_dir, "asset-milestone.csv"), DataFrame, header = 1) # hide
df_joined = leftjoin(assets_data, assets_milestone_data, on = :asset) #hide
consumers = assets_data[!,"type"] .== "consumer" #hide
filtered_df_joined = df_joined[consumers, ["asset", "consumer_balance_sense", "peak_demand"]] # hide
```

In addition, the resolution of all the flows coming into the `atmosphere` asset is 24h, i.e., daily, meaning that the resolution of the consumer balance for this asset is also 24h:

```math
\begin{aligned}
& \text{consumer\_balance}_{\text{atmosphere}, 1, 1:24}: \\
& v^{\text{flow}}_{(\text{power\_plant},\text{atmosphere}),1,1:24} + v^{\text{flow}}_{(\text{chp\_backpressure},\text{atmosphere}),1,1:24} + v^{\text{flow}}_{(\text{chp\_extraction},\text{atmosphere}),1,1:24} \geq 0
\end{aligned}
```

Notice that the flows are defined as power (i.e., instantaneous value); therefore, the result of all the flows going to the `atmosphere` will represent the average CO2 emissions within the day. To compute the total daily emissions, multiply the flow by the duration (i.e., 24h) and then get the total daily value.

As explained in the [modeling greenhouse gas emissions](@ref greenhouse-gas-emissions) section, you can alternatively model the `atmosphere` as a storage asset and account for the total emissions as the storage level of the asset.

## [Two-Stage Stochastic Optimization](@id stochastic-concept)

_TulipaEnergyModel.jl_ formulates energy system planning as a **two-stage stochastic optimization** problem:

- **First stage** (investment decisions): capacity investments are decided before the uncertainty is realized and are therefore the same across all scenarios.
- **Second stage** (operational decisions): dispatch, storage levels, and other operational variables are determined after the scenario is revealed and can therefore differ between scenarios.

The set of stochastic scenarios $\mathcal{S}$ represents, for example, different weather years or demand outcomes. Each scenario $s \in \mathcal{S}$ is assigned a probability $p^{\text{probability}}_s \in [0,1]$ with $\sum_{s \in \mathcal{S}} p^{\text{probability}}_s = 1$, and the model minimizes the **expected total system cost** across all scenarios.

Scenarios are linked to representative periods through the `rep_periods_mapping` table. Depending on how representative periods are clustered, two structural approaches are possible:

- **Per-scenario clustering**: each scenario has its own set of representative periods (diagonal block structure in the mapping matrix).
- **Cross-scenario clustering**: representative periods are shared across all scenarios (full matrix structure), which reduces the total number of representative periods.

!!! info
    By default (single scenario), _TulipaEnergyModel.jl_ behaves as a standard deterministic model. Multi-scenario optimization is activated by providing multiple scenario identifiers in `rep_periods_mapping`. If no probabilities are specified, Tulipa assigns uniform probabilities ($1 / \lvert \mathcal{S} \rvert$) to all scenarios automatically.

See the [two-stage stochastic setup](@ref stochastic-setup) section for instructions on how to configure the model for this feature, and the [mathematical formulation](@ref formulation) for the full objective function and constraints.

## [Risk-Averse Optimization with Conditional Value at Risk (CVaR)](@id cvar-concept)

By default, _TulipaEnergyModel.jl_ minimizes the **expected total system cost** across stochastic scenarios, which is a risk-neutral objective. When the spread of costs across scenarios matters — for example, when avoiding high-cost outcomes is valued — the model supports a **mean-CVaR** (Conditional Value at Risk) objective.

The mean-CVaR objective is a convex combination of the expected cost and the CVaR at confidence level $\alpha$:

$$\text{minimize} \quad (1 - \lambda) \cdot \mathbb{E}[C] + \lambda \cdot \text{CVaR}_{\alpha}$$

where:

- $\lambda \in [0,1]$ is the **risk aversion weight**: $\lambda = 0$ recovers the fully risk-neutral expected cost, while $\lambda = 1$ minimizes only the CVaR.
- $\alpha \in (0,1)$ is the **confidence level**: the CVaR focuses on the worst $(1-\alpha)$ fraction of scenarios.

The CVaR is computed using the [Rockafellar-Uryasev convex formulation](https://www.risk.net/journal-risk/2161159/optimization-conditional-value-risk), which introduces a scalar Value at Risk threshold variable $v^{\mu}$ and a tail excess slack variable $v^{\xi}_s$ per scenario $s$.

!!! info
    The CVaR feature only changes the objective function and adds two sets of variables and one set of constraints. All capacity, balance, and storage constraints remain the same.

See the [CVaR setup](@ref cvar-setup) section for instructions on how to activate and configure this feature, and the [mathematical formulation](@ref formulation) for the full formulation.
