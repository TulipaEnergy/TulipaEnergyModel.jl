# [Mathematical Formulation](@id formulation)

This section shows the mathematical formulation of _TulipaEnergyModel.jl_, assuming that the temporal definition of timesteps is the same for all the elements in the model (e.g., hourly). The [concepts section](@ref concepts) shows how the model handles the [`flexible temporal resolution`](@ref flex-time-res) of assets and flows in the model.

```@contents
Pages = ["40-formulation.md"]
Depth = [2,3]
```

## [Sets](@id math-sets)

### Sets for Assets

| Name                      | Description                             | Elements            | Superset                                        | Notes                                                                                                  |
| ------------------------- | --------------------------------------- | ------------------- | ----------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| $\mathcal{A}$             | Energy assets                           | $a \in \mathcal{A}$ |                                                 | The Energy asset types (i.e., consumer, producer, storage, and conversion) are mutually exclusive      |
| $\mathcal{A}^{\text{c}}$  | Consumer energy assets                  |                     | $\mathcal{A}^{\text{c}}  \subseteq \mathcal{A}$ |                                                                                                        |
| $\mathcal{A}^{\text{p}}$  | Producer energy assets                  |                     | $\mathcal{A}^{\text{p}}  \subseteq \mathcal{A}$ |                                                                                                        |
| $\mathcal{A}^{\text{s}}$  | Storage energy assets                   |                     | $\mathcal{A}^{\text{s}}  \subseteq \mathcal{A}$ |                                                                                                        |
| $\mathcal{A}^{\text{cv}}$ | Conversion energy assets                |                     | $\mathcal{A}^{\text{cv}} \subseteq \mathcal{A}$ |                                                                                                        |

In addition, the following asset sets represent methods for incorporating additional variables and constraints in the model.

| Name                                           | Description                                                   | Elements | Superset                                                                                         | Notes                                                                                                                                                                                                                                                           |
| ---------------------------------------------- | ------------------------------------------------------------- | -------- | ------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| $\mathcal{A}^{\text{i}}_y$                     | Energy assets with vintage method at year $y$                 |          | $\mathcal{A}^{\text{i}}_y  \subseteq \mathcal{A}$                                                |                                                                                                                                                                                                                                                                 |
| $\mathcal{A}^{\text{operation}}$               | Energy assets with operation mode at year $y$                 |          | $\mathcal{A}^{\text{operation}}  \subseteq \mathcal{A}$                                          |                                                                                                                                                                                                                                                                 |
| $\mathcal{A}^{\text{aggregated}}$              | Energy assets with aggregated method at year $y$              |          | $\mathcal{A}^{\text{aggregated}}  \subseteq \mathcal{A}$                                         |                                                                                                                                                                                                                                                                 |
| $\mathcal{A}^{\text{compact profiles}}$        | Energy assets with compact profiles method at year $y$        |          | $\mathcal{A}^{\text{compact profiles}}  \subseteq \mathcal{A}$                                   |                                                                                                                                                                                                                                                                 |
| $\mathcal{A}^{\text{compact efficiencies}}$    | Energy assets with compact efficiencies method at year $y$    |          | $\mathcal{A}^{\text{compact efficiencies}}  \subseteq \mathcal{A}$                               |                                                                                                                                                                                                                                                                 |
| $\mathcal{A}^{\text{ss}}_y$                    | Energy assets with seasonal method at year $y$                |          | $\mathcal{A}^{\text{ss}}_y \subseteq \mathcal{A}$                                                | This set contains assets that use the seasonal method method. Please visit the how-to sections for [seasonal storage](@ref seasonal-setup) and [maximum/minimum outgoing energy limit](@ref max-min-outgoing-energy-setup) to learn how to set up this feature. |
| $\mathcal{A}^{\text{se}}_y$                    | Storage energy assets with energy method at year $y$          |          | $\mathcal{A}^{\text{se}}_y \subseteq \mathcal{A}^{\text{s}}$                                     | This set contains storage assets that use investment energy method. Please visit the [how-to section](@ref storage-investment-setup) to learn how to set up this feature.                                                                                       |
| $\mathcal{A}^{\text{sb}}_y$                    | Storage energy assets with binary method at year $y$          |          | $\mathcal{A}^{\text{sb}}_y \subseteq \mathcal{A}^{\text{s}} \setminus \mathcal{A}^{\text{ss}}_y$ | This set contains storage assets that use an extra binary variable to avoid charging and discharging simultaneously. Please visit the [how-to section](@ref storage-binary-method-setup) to learn how to set up this feature.                                   |
| $\mathcal{A}^{\text{max e}}_y$                 | Energy assets with maximum outgoing energy method at year $y$ |          | $\mathcal{A}^{\text{max e}}_y \subseteq \mathcal{A}$                                             | This set contains assets that use the maximum outgoing energy method. Please visit the [how-to section](@ref max-min-outgoing-energy-setup) to learn how to set up this feature.                                                                                |
| $\mathcal{A}^{\text{min e}}_y$                 | Energy assets with minimum outgoing energy method at year $y$ |          | $\mathcal{A}^{\text{min e}} _y\subseteq \mathcal{A}$                                             | This set contains assets that use the minimum outgoing energy method. Please visit the [how-to section](@ref max-min-outgoing-energy-setup) to learn how to set up this feature.                                                                                |
| $\mathcal{A}^{\text{uc}}_y$                    | Energy assets with unit commitment method at year $y$         |          | $\mathcal{A}^{\text{uc}}_y  \subseteq \mathcal{A}^{\text{cv}} \cup \mathcal{A}^{\text{p}}$       | This set contains conversion and production assets that have a unit commitment method. Please visit the [how-to section](@ref unit-commitment-setup) to learn how to set up this feature.                                                                       |
| $\mathcal{A}^{\text{uc basic}}_y$              | Energy assets with a basic unit commitment method at year $y$ |          | $\mathcal{A}^{\text{uc basic}}_y \subseteq \mathcal{A}^{\text{uc}}_y$                            | This set contains the assets that have a basic unit commitment method that uses only the units on variable. Please visit the [how-to section](@ref unit-commitment-setup) to learn how to set up this feature.                                                  |
| $\mathcal{A}^{\text{uc 3var}}_y$               | Energy assets with a 3var unit commitment method at year $y$  |          | $\mathcal{A}^{\text{uc 3var}}_y \subseteq \mathcal{A}^{\text{uc}}_y$                             | This set contains the assets that have a unit commitment method using three variables: units on, start-up, and shut-down. Please visit the [how-to section](@ref unit-commitment-setup) to learn how to set up this feature.                                    |
| $\mathcal{A}^{\text{uc max up}}_y$             | Energy assets with a maximum up time at year $y$              |          | $\mathcal{A}^{\text{uc max up}}_y \subseteq \mathcal{A}^{\text{uc 3var}}_y$                      | This set contains the 3var unit commitment assets with a `maximum_up_time` value. Assets with an empty `maximum_up_time` are not in this set. Please visit the [how-to section](@ref unit-commitment-setup) to learn how to set up this feature.                |
| $\mathcal{A}^{\text{ramp}}_y$                  | Energy assets with ramping method at year $y$                 |          | $\mathcal{A}^{\text{ramp}}_y  \subseteq \mathcal{A}^{\text{cv}} \cup \mathcal{A}^{\text{p}}$     | This set contains conversion and production assets that have a ramping method. Please visit the [how-to section](@ref ramping-setup) to learn how to set up this feature.                                                                                       |
| $\mathcal{A}^{\text{dc-opf}}_y$                | Energy assets with a DC power flow method at year $y$         |          | $\mathcal{A}^{\text{dc-opf}}_y \subseteq \mathcal{A}$                                            | This set contains the assets that have that use the dc-opf method.                                                                                                                                                                                              |

### Sets for Flows

| Name                             | Description                                     | Elements            | Superset                                               | Notes |
| -------------------------------- | ----------------------------------------------- | ------------------- | ------------------------------------------------------ | ----- |
| $\mathcal{F}$                    | Flow connections between two assets             | $f \in \mathcal{F}$ |                                                        |       |
| $\mathcal{F}^{\text{in}}_{a,y}$  | Set of flows going into asset $a$ at year $y$   |                     | $\mathcal{F}^{\text{in}}_{a,y}  \subseteq \mathcal{F}$ |       |
| $\mathcal{F}^{\text{out}}_{a,y}$ | Set of flows going out of asset $a$ at year $y$ |                     | $\mathcal{F}^{\text{out}}_{a,y} \subseteq \mathcal{F}$ |       |

In addition, the following flow sets represent methods for incorporating additional variables and constraints in the model.

| Name                            | Description                                                     | Elements | Superset                                                     | Notes                                               |
| ------------------------------- | --------------------------------------------------------------- | -------- | ------------------------------------------------------------ | --------------------------------------------------- |
| $\mathcal{F}^{\text{t}}$        | Flow between two assets with a transport method                 |          | $\mathcal{F}^{\text{t}} \subseteq \mathcal{F}$               |                                                     |
| $\mathcal{F}^{\text{ti}}_y$     | Transport flow with vintage method at year $y$                  |          | $\mathcal{F}^{\text{ti}}_y \subseteq \mathcal{F}^{\text{t}}$ |                                                     |
| $\mathcal{F}^{\text{dc-opf}}_y$ | Flow between two assets with a DC power flow method at year $y$ |          | $\mathcal{F}^{\text{dc-opf}}_y \subseteq \mathcal{F}$        | This set contains flows that use the dc-opf method. |
| $\mathcal{F}^{\text{1}}_{x,y}$  | First flow in the relationship $x$ at year $y$                  |          | $\mathcal{F}^{\text{1}}_{x,y} \subseteq \mathcal{F}$         |                                                     |
| $\mathcal{F}^{\text{2}}_{x,y}$  | Second flow in the relationship $x$ at year $y$                 |          | $\mathcal{F}^{\text{2}}_{x,y} \subseteq \mathcal{F}$         |                                                     |

### Sets for Temporal Structures

| Name                       | Description                                                       | Elements                         | Superset                            | Notes                                                                            |
| -------------------------- | ----------------------------------------------------------------- | -------------------------------- | ----------------------------------- | -------------------------------------------------------------------------------- |
| $\mathcal{Y}$              | Milestone years                                                   | $y \in \mathcal{Y}$              | $\mathcal{Y} \subset \mathbb{N}$    |                                                                                  |
| $\mathcal{Y}^{\text{i}}_a$ | Milestone years where asset $a$ is investable                     | $y \in \mathcal{Y}^{\text{i}}_a$ | $\mathcal{Y} \subseteq \mathcal{Y}$ |                                                                                  |
| $\mathcal{Y}^{\text{i}}_f$ | Milestone years where flow $f$ is investable                      | $y \in \mathcal{Y}^{\text{i}}_f$ | $\mathcal{Y} \subseteq \mathcal{Y}$ |                                                                                  |
| $\mathcal{V}$              | All years                                                         | $v \in \mathcal{V}$              | $\mathcal{V} \subset \mathbb{N}$    |                                                                                  |
| $\mathcal{P}_y$            | Periods in the timeframe at year $y$                              | $p_y \in \mathcal{P}_y$          | $\mathcal{P}_y \subset \mathbb{N}$  |                                                                                  |
| $\mathcal{K}_y$            | Representative periods (rp) at year $y$                           | $k_y \in \mathcal{K}_y$          | $\mathcal{K}_y \subset \mathbb{N}$  | $\mathcal{K}_y$ does not have to be a subset of $\mathcal{P}_y$                  |
| $\mathcal{B}_{k_y}$        | Timesteps blocks within a representative period $k_y$ at year $y$ | $b_{k_y} \in \mathcal{B}_{k_y}$  |                                     | $\mathcal{B}_{k_y}$ is a partition of timesteps in a representative period $k_y$ |

### Sets for Stochastic Scenarios

| Name           | Description           | Elements             | Superset | Notes |
| -------------- | --------------------- | -------------------- | -------- | ----- |
| $\mathcal{S}$  | Stochastic scenarios  | $s \in \mathcal{S}$  |          |       |

### Sets for Groups

| Name                     | Description             | Elements                       | Superset | Notes |
| ------------------------ | ----------------------- | ------------------------------ | -------- | ----- |
| $\mathcal{G}^{\text{a}}$ | Groups of energy assets | $g \in \mathcal{G}^{\text{a}}$ |          |       |

In addition, the following subsets represent methods for incorporating additional constraints in the model.

| Name                        | Description                                         | Elements | Superset                                                     | Notes                                                                                                                                                            |
| --------------------------- | --------------------------------------------------- | -------- | ------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| $\mathcal{G}^{\text{ai}}_y$ | Group of assets that share a constraint             |          | $\mathcal{G}^{\text{ai}}_y \subseteq \mathcal{G}^{\text{a}}$ | Groups with investment-units or available-units limits. See the [how-to section](@ref investment-group-setup) for configuration.                                 |

### Sets for Flows Relationships

| Name             | Description                    | Elements             | Superset | Notes |
| ---------------- | ------------------------------ | -------------------- | -------- | ----- |
| $\mathcal{X}$    | Relationship between two flows | $x \in \mathcal{X}$  |          |       |

## [Parameters](@id math-parameters)

### Parameters for Assets

#### General Parameters for Assets

| Name                                                 | Domain                   | Domains of Indices                                                                                 | Description                                                                                                            | Units                     |
| ---------------------------------------------------- | ------------------------ | -------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------- | ------------------------- |
| $p^{\text{inv cost}}_{a,y}$                          | $\mathbb{R}_{+}$         | $a \in \mathcal{A}$, $y \in \mathcal{Y}$                                                           | Overnight cost of a unit of asset $a$ at year $y$                                                                      | [kEUR/MW]                 |
| $p^{\text{annualized inv cost}}_{a,y}$               | $\mathbb{R}_{+}$         | $a \in \mathcal{A}$, $y \in \mathcal{Y}$                                                           | Annualized investment cost of a unit of asset $a$ at year $y$                                                          | [kEUR/MW/year]            |
| $p^{\text{salvage value}}_{a,y}$                     | $\mathbb{R}_{+}$         | $a \in \mathcal{A}$, $y \in \mathcal{Y}$                                                           | Salvage value of a unit of asset $a$ at year $y$                                                                       | [kEUR/MW]                 |
| $p^{\text{discounting factor asset inv cost}}_{a,y}$ | $\mathbb{R}_{+}$         | $a \in \mathcal{A}$, $y \in \mathcal{Y}$                                                           | Discounting factor for investment cost of a unit of asset $a$ at year $y$                                              | [-]                       |
| $p^{\text{fixed cost}}_{a,y}$                        | $\mathbb{R}_{+}$         | $a \in \mathcal{A}$, $y \in \mathcal{Y}$                                                           | Fixed cost of a unit of asset $a$ at year $y$                                                                          | [kEUR/MW/year]            |
| $p^{\text{min inv limit}}_{a,y}$                     | $\mathbb{R}_{+}$         | $a \in \mathcal{A}$, $y \in \mathcal{Y}$                                                           | Minimum investment of asset $a$ at year $y$                                                                            | [MW]                      |
| $p^{\text{max inv limit}}_{a,y}$                     | $\mathbb{R}_{+}$         | $a \in \mathcal{A}$, $y \in \mathcal{Y}$                                                           | Maximum investment of asset $a$ at year $y$                                                                            | [MW]                      |
| $p^{\text{capacity}}_{a}$                            | $\mathbb{R}_{+}$         | $a \in \mathcal{A}$                                                                                | Capacity per unit of asset $a$                                                                                         | [MW]                      |
| $p^{\text{technical lifetime}}_{a}$                  | $\mathbb{Z}_{+}$         | $a \in \mathcal{A}$                                                                                | Technical lifetime of asset $a$                                                                                        | [year]                    |
| $p^{\text{economic lifetime}}_{a}$                   | $\mathbb{Z}_{+}$         | $a \in \mathcal{A}$                                                                                | Economic lifetime of asset $a$                                                                                         | [year]                    |
| $p^{\text{technology-specific discount rate}}_{a}$   | $\mathbb{R}_{+}$         | $a \in \mathcal{A}$                                                                                | Technology-specific discount rate of asset $a$                                                                         | [year]                    |
| $p^{\text{init units}}_{a,y}$                        | $\mathbb{R}_{+}$         | $a \in \mathcal{A}$, $y \in \mathcal{Y}$                                                           | Initial number of units of asset $a$ available at year $y$                                                             | [units]                   |
| $p^{\text{init units}}_{a,y,v}$                      | $\mathbb{R}_{+}$         | $ (a,y,v) \in \mathcal{D}^{\text{compact profiles}}$                                               | Initial number of units of asset $a$ available at year $y$ commissioned in year $v$                                    | [units]                   |
| $p^{\text{min available units}}_{a,y}$               | $\mathbb{R}_{+}$         | $a \in \mathcal{A}$, $y \in \mathcal{Y}$                                                           | Optional minimum number of available units of asset $a$ at year $y$                                                    | [units]                   |
| $p^{\text{max available units}}_{a,y}$               | $\mathbb{R}_{+}$         | $a \in \mathcal{A}$, $y \in \mathcal{Y}$                                                           | Optional maximum number of available units of asset $a$ at year $y$                                                    | [units]                   |
| $p^{\text{availability profile}}_{a,v,k_y,b_{k_y}}$  | $\mathbb{R}_{+}$         | $a \in \mathcal{A}$, $v \in \mathcal{V}$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$ | Availability profile of asset $a$ invested in year $v$ in the representative period $k_y$ and timestep block $b_{k_y}$ | [p.u.]                    |
| $p^{\text{group}}_{a}$                               | $\mathcal{G}^{\text{a}}$ | $a \in \mathcal{A}$                                                                                | Group $g$ to which the asset $a$ belongs                                                                               | [-]                       |

#### Extra Parameters for Consumer Assets

| Name                                        | Domain           | Domains of Indices                                                                                              | Description                                                                                          | Units  |
| ------------------------------------------- | ---------------- | --------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- | ------ |
| $p^{\text{peak demand}}_{a,y}$              | $\mathbb{R}_{+}$ | $a \in \mathcal{A}^{\text{c}}$, $y \in \mathcal{Y}$                                                             | Peak demand of consumer asset $a$ at year $y$                                                        | [MW]   |
| $p^{\text{demand profile}}_{a,k_y,b_{k_y}}$ | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{c}}}$, , $y \in \mathcal{Y}$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$ | Demand profile of consumer asset $a$ in the representative period $k_y$ and timestep block $b_{k_y}$ | [p.u.] |

#### Extra Parameters for Storage Assets

| Name                                                                  | Domain           | Domains of Indices                                                                                                           | Description                                                                                                                  | Units           |
| --------------------------------------------------------------------- | ---------------- | ---------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- | --------------- |
| $p^{\text{init storage units}}_{a,y}$                                 | $\mathbb{R}_{+}$ | $a \in \mathcal{A}^{\text{s}}$, $y \in \mathcal{Y}$                                                                          | Initial storage units of storage asset $a$ available at year $y$                                                             | [units]         |
| $p^{\text{init storage level}}_{a,y}$                                 | $[0,1]$          | $a \in \mathcal{A}^{\text{s}}$, $y \in \mathcal{Y}$                                                                          | Initial storage level as a fraction of the available storage-energy capacity of asset $a$ at year $y$                        | [p.u.]          |
| $p^{\text{inflows}}_{a,k_y,b_{k_y}}$                                  | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{s}}}$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$                                     | Inflows of storage asset $a$ in the representative period $k_y$ and timestep block $b_{k_y}$                                 | [MWh]           |
| $p^{\text{charging eff}}_{a,y}$                                       | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{s}}}$, $y \in \mathcal{Y}$                                                                          | Charging efficiency of storage asset $a$ at year $y$                                                                         | [p.u.]          |
| $p^{\text{discharging eff}}_{a,y}$                                    | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{s}}}$, $y \in \mathcal{Y}$                                                                          | Discharging efficiency of storage asset $a$ at year $y$                                                                      | [p.u.]          |
| $p^{\text{inv cost energy}}_{a,y}$                                    | $\mathbb{R}_{+}$ | $a \in \mathcal{A}^{\text{se}}$, $y \in \mathcal{Y}$                                                                         | Overnight cost of a energy unit of asset $a$ at year $y$                                                                     | [kEUR/MWh]      |
| $p^{\text{annualized inv cost energy}}_{a,y}$                         | $\mathbb{R}_{+}$ | $a \in \mathcal{A}^{\text{se}}$, $y \in \mathcal{Y}$                                                                         | Annualized investment cost of a energy unit of asset $a$ at year $y$                                                         | [kEUR/MWh/year] |
| $p^{\text{salvage value energy}}_{a,y}$                               | $\mathbb{R}_{+}$ | $a \in \mathcal{A}^{\text{se}}$, $y \in \mathcal{Y}$                                                                         | Salvage value of a energy unit of asset $a$ at year $y$                                                                      | [kEUR/MWh]      |
| $p^{\text{discounting factor asset energy inv cost}}_{a,y}$           | $\mathbb{R}_{+}$ | $a \in \mathcal{A}^{\text{se}}$, $y \in \mathcal{Y}$                                                                         | Discounting factor for storage-energy investment cost of a energy unit of asset $a$ at year $y$                              | [-]             |
| $p^{\text{fixed cost energy}}_{a,y}$                                  | $\mathbb{R}_{+}$ | $a \in \mathcal{A}^{\text{se}}$, $y \in \mathcal{Y}$                                                                         | Fixed cost of a energy unit of asset $a$ at year $y$                                                                         | [kEUR/MWh/year] |
| $p^{\text{min inv limit energy}}_{a,y}$                               | $\mathbb{R}_{+}$ | $a \in \mathcal{A}^{\text{se}}$, $y \in \mathcal{Y}$                                                                         | Minimum storage-energy investment of asset $a$ at year $y$                                                                   | [MWh]           |
| $p^{\text{max inv limit energy}}_{a,y}$                               | $\mathbb{R}_{+}$ | $a \in \mathcal{A}^{\text{se}}$, $y \in \mathcal{Y}$                                                                         | Maximum storage-energy investment of asset $a$ at year $y$                                                                   | [MWh]           |
| $p^{\text{capacity storage energy}}_{a}$                              | $\mathbb{R}_{+}$ | $a \in \mathcal{A}^{\text{se}}$                                                                                              | Capacity storage energy of a unit of investment of the asset $a$                                                             | [MWh]           |
| $p^{\text{energy to power ratio}}_{a,y}$                              | $\mathbb{R}_{+}$ | $a \in \mathcal{A}^{\text{s}} \setminus \mathcal{A}^{\text{se}}_y$                                                           | Energy to power ratio of storage asset $a$ at year $y$                                                                       | [h]             |
| $p^{\text{max rep-period-storage level}}_{a,k_y,b_{k_y}}$             | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{s}}} \setminus \mathcal{A^{\text{ss}}}_y$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$ | Maximum rep-period-storage level profile of storage asset $a$ in representative period $k_y$ and timestep block $b_{k_y}$    | [p.u.]          |
| $p^{\text{min rep-period-storage level}}_{a,k_y,b_{k_y}}$             | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{s}}} \setminus \mathcal{A^{\text{ss}}}_y$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$ | Minimum rep-period-storage level profile of storage asset $a$ in representative period $k_y$ and timestep block $b_{k_y}$    | [p.u.]          |
| $p^{\text{max inter-period-storage level}}_{a,s,p_y}$                 | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{ss}}}_y$, $s \in \mathcal{S}$, $p_y \in \mathcal{P}_y$                                              | Maximum inter-period-storage level profile of storage asset $a$ in scenario $s$ and the period $p_y$ of the timeframe        | [p.u.]          |
| $p^{\text{min inter-period-storage level}}_{a,s,p_y}$                 | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{ss}}}_y$, $s \in \mathcal{S}$, $p_y \in \mathcal{P}_y$                                              | Minimum inter-period-storage level profile of storage asset $a$ in scenario $s$ and the period $p_y$ of the timeframe        | [p.u.]          |
| $p^{\text{storage loss from stored energy}}_{a,y}$                    | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{s}}}$, $y \in \mathcal{Y}_y$                                                                        | [e.g. 0.01 means 1% every hour] Loss of stored energy over time.                                                             | [p.u./h]        |

#### Extra Parameters for Conversion Assets

| Name                                     | Domain           | Domains of Indices                                             | Description                                                       | Units           |
| ---------------------------------------- | ---------------- | -------------------------------------------------------------- | ----------------------------------------------------------------- | --------------- |
| $p^{\text{conversion efficiency}}_{a,y}$ | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{cv}}}$, $y \in \mathcal{Y}$           | efficiency of conversion asset $a$ at year $y$                    | [p.u.]          |

#### Extra Parameters for Energy Constraints

| Name                                                         | Domain           | Domains of Indices                                            | Description                                                                                           | Units  |
| ------------------------------------------------------------ | ---------------- | ------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------- | ------ |
| $p^{\text{min inter-period-storage profile}}_{a,p_y}$        | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{min e}}}_y$, $p_y \in \mathcal{P}_y$ | Minimum outgoing inter-period energy profile of asset $a$ in the period $p_y$ of the timeframe        | [p.u.] |
| $p^{\text{max inter-period-storage profile}}_{a,p_y}$        | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{max e}}}_y$, $p_y \in \mathcal{P}_y$ | Maximum outgoing inter-period energy profile of asset $a$ in the period $p_y$ of the timeframe        | [p.u.] |
| $p^{\text{max energy}}_{a,p_y}$                              | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{max e}}}_y$                          | Maximum outgoing inter-period energy value of asset $a$                                               | [MWh]  |
| $p^{\text{min energy}}_{a,p_y}$                              | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{min e}}}_y$                          | Minimum outgoing inter-period energy value of asset $a$                                               | [MWh]  |

#### Extra Parameters for Unit Commitment and Ramping Constraints

The parameter $p^{\text{min operating point}}_{a,y}$ is also used for producer and conversion assets without unit commitment when `unit_commitment = 'none'` and `min_operating_point > 0`.

| Name                                   | Domain           | Domains of Indices                       | Description                                                                                                              | Units          |
| -------------------------------------- | ---------------- | ---------------------------------------- | ------------------------------------------------------------------------------------------------------------------------ | -------------- |
| $p^{\text{min operating point}}_{a,y}$ | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{uc}}}_y$        | Minimum operating point or minimum stable generation level defined as a portion of the capacity of asset $a$ at year $y$ | [p.u.]         |
| $p^{\text{units on cost}}_{a,y}$       | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{uc}}}_y$        | Objective function coefficient on `units_on` variable. e.g., no-load cost or idling cost of asset $a$ at year $y$        | [kEUR/h/units] |
| $p^{\text{max ramp up}}_{a,y}$         | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{ramp}}}_y$      | Maximum ramping up rate as a portion of the capacity of asset $a$ at year $y$                                            | [p.u./h]       |
| $p^{\text{max ramp down}}_{a,y}$       | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{ramp}}}_y$      | Maximum ramping down rate as a portion of the capacity of asset $a$ at year $y$                                          | [p.u./h]       |
| $p^{\text{minimum up time}}_{a,y}$     | $\mathbb{N}_{+}$ | $a \in \mathcal{A^{\text{uc 3var}}}_y$   | Minimum amount of time for which asset $a$ must continuously operate once it has been turned on, at year $y$             | [h]            |
| $p^{\text{minimum down time}}_{a,y}$   | $\mathbb{N}_{+}$ | $a \in \mathcal{A^{\text{uc 3var}}}_y$   | Minimum amount of time for which asset $a$ must continuously remain off once it has been shut down, at year $y$          | [h]            |
| $p^{\text{maximum up time}}_{a,y}$     | $\mathbb{N}_{+}$ | $a \in \mathcal{A^{\text{uc max up}}}_y$ | Maximum amount of time for which asset $a$ can continuously operate once it has been turned on, at year $y$              | [h]            |
| $p^{\text{start up cost}}_{a,y}$       | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{uc 3var}}}_y$   | Cost per unit started up for asset $a$ at year $y$                                                                       | [kEUR/unit]    |
| $p^{\text{shut down cost}}_{a,y}$      | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{uc 3var}}}_y$   | Cost per unit shut down for asset $a$ at year $y$                                                                        | [kEUR/unit]    |
| $p^{\text{init units on}}_{a,y}$       | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{uc}}}_y$        | [optional] Units on of asset $a$ just before each representative period at year $y$ (initial state)                      | [units]        |
| $p^{\text{init on duration}}_{a,y}$    | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{uc 3var}}}_y$   | [optional] Time that the initially-on units of asset $a$ have been on before each representative period at year $y$      | [h]            |
| $p^{\text{init off duration}}_{a,y}$   | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{uc 3var}}}_y$   | [optional] Time that the initially-off units of asset $a$ have been off before each representative period at year $y$    | [h]            |
| $p^{\text{init output flow}}_{a,y}$    | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{uc}}}_y$        | [optional] Output flow of asset $a$ just before each representative period at year $y$ (initial state)                   | [MW]           |

### Parameters for Flows

| Name                                                | Domain           | Domains of Indices                                                                                 | Description                                                                                                           | Units                     |
| --------------------------------------------------- | ---------------- | -------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------- | ------------------------- |
| $p^{\text{operational cost}}_{f,y}$                 | $\mathbb{R}_{+}$ | $f \in \mathcal{F}$, $y \in \mathcal{Y}$                                                           | Operational cost of flow $f$ at year $y$                                                                              | [kEUR/MWh]                |
| $p^{\text{reactance}}_{f,y}$                        | $\mathbb{R}_{+}$ | $f \in \mathcal{F}$, $y \in \mathcal{Y}$                                                           | Reactance of flow $f$ at year $y$                                                                                     | [p.u.]                    |
| $p^{\text{commodity price}}_{f,y}$                  | $\mathbb{R}_{+}$ | $f \in \mathcal{F}$, $y \in \mathcal{Y}$                                                           | Price of the commodity to produce a unit of energy for flow $f$ at year $y$. Only applies to producers.               | [kEUR/MWh] or other units |
| $p^{\text{capacity coefficient}}_{f,y}$             | $\mathbb{R}_{+}$ | $f \in \mathcal{F}$, $y \in \mathcal{Y}$                                                           | Coefficient that multiplies the flow $f$ at year $y$ in the capacity constraints                                      | [-]                       |
| $p^{\text{conversion coefficient}}_{f,y}$           | $\mathbb{R}_{+}$ | $f \in \mathcal{F}$, $y \in \mathcal{Y}$                                                           | Coefficient that multiplies the flow $f$ at year $y$ in the conversion constraints                                    | [-]                       |
| $p^{\text{storage coefficient}}_{f,y}$              | $\mathbb{R}_{+}$ | $f \in \mathcal{F}$, $y \in \mathcal{Y}$                                                           | Coefficient that multiplies the flow $f$ at year $y$ in the storage balance constraints                               | [-]                       |
| $p^{\text{inv cost}}_{f,y}$                         | $\mathbb{R}_{+}$ | $f \in \mathcal{F}^{\text{t}}$, $y \in \mathcal{Y}$                                                | Overnight cost of transport flow $f$ at year $y$                                                                      | [kEUR/MW]                 |
| $p^{\text{annualized inv cost}}_{f,y}$              | $\mathbb{R}_{+}$ | $f \in \mathcal{F}^{\text{t}}$, $y \in \mathcal{Y}$                                                | Annualized investment cost of transport flow $f$ at year $y$                                                          | [kEUR/MW/year]            |
| $p^{\text{salvage value}}_{f,y}$                    | $\mathbb{R}_{+}$ | $f \in \mathcal{F}^{\text{t}}$, $y \in \mathcal{Y}$                                                | Salvage value of transport flow $f$ at year $y$                                                                       | [kEUR/MW]                 |
| $p^{\text{discounting factor flow inv cost}}_{f,y}$ | $\mathbb{R}_{+}$ | $f \in \mathcal{F}^{\text{t}}$, $y \in \mathcal{Y}$                                                | Discounting factor for investment cost of transport flow $f$ at year $y$                                              | [-]                       |
| $p^{\text{fixed cost}}_{f,y}$                       | $\mathbb{R}_{+}$ | $f \in \mathcal{F}^{\text{t}}$, $y \in \mathcal{Y}$                                                | Fixed cost of transport flow $f$ at year $y$                                                                          | [kEUR/MW/year]            |
| $p^{\text{min inv limit}}_{f,y}$                    | $\mathbb{R}_{+}$ | $f \in \mathcal{F}^{\text{t}}$, $y \in \mathcal{Y}$                                                | Minimum investment of flow $f$ at year $y$                                                                            | [MW]                      |
| $p^{\text{max inv limit}}_{f,y}$                    | $\mathbb{R}_{+}$ | $f \in \mathcal{F}^{\text{t}}$, $y \in \mathcal{Y}$                                                | Maximum investment of flow $f$ at year $y$                                                                            | [MW]                      |
| $p^{\text{capacity}}_{f}$                           | $\mathbb{R}_{+}$ | $f \in \mathcal{F}^{\text{t}}$                                                                     | Capacity per unit of investment of transport flow $f$ (both exports and imports)                                      | [MW]                      |
| $p^{\text{technical lifetime}}_{f}$                 | $\mathbb{Z}_{+}$ | $f \in \mathcal{F}^{\text{t}}$                                                                     | Technical lifetime of investment of transport flow $f$ (both exports and imports)                                     | [year]                    |
| $p^{\text{economic lifetime}}_{f}$                  | $\mathbb{Z}_{+}$ | $f \in \mathcal{F}^{\text{t}}$                                                                     | Economic lifetime of investment of transport flow $f$ (both exports and imports)                                      | [year]                    |
| $p^{\text{technology-specific discount rate}}_{f}$  | $\mathbb{R}_{+}$ | $f \in \mathcal{F}^{\text{t}}$                                                                     | Technology-specific discount rate of investment of transport flow $f$ (both exports and imports)                      | [year]                    |
| $p^{\text{init export units}}_{f,y}$                | $\mathbb{R}_{+}$ | $f \in \mathcal{F}^{\text{t}}$, $y \in \mathcal{Y}$                                                | Initial export units of transport flow $f$ available at year $y$                                                      | [MW]                      |
| $p^{\text{init import units}}_{f,y}$                | $\mathbb{R}_{+}$ | $f \in \mathcal{F}^{\text{t}}$, $y \in \mathcal{Y}$                                                | Initial import units of transport flow $f$ available at year $y$                                                      | [MW]                      |
| $p^{\text{availability profile}}_{f,v,k_y,b_{k_y}}$ | $\mathbb{R}_{+}$ | $f \in \mathcal{F}$, $v \in \mathcal{V}$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$ | Availability profile of flow $f$ invested in year $v$ in the representative period $k_y$ and timestep block $b_{k_y}$ | [p.u.]                    |
| $p^{\text{producer efficiency}}_{f,y}$              | $\mathbb{R}_{+}$ | $f \in \mathcal{F}^{\text{out}}_{a,y}$, $y \in \mathcal{Y}$                                        | Efficiency of flow $f$ from producer asset $a$ at year $y$                                                            | [p.u.]                    |

### Parameters for Stochastic Scenarios

| Name                          | Domain    | Domains of Indices   | Description                              | Units |
| ----------------------------- | --------- | -------------------- | ---------------------------------------- | ----- |
| $p^{\text{probability}}_{s}$  | $[0, 1]$  | $s \in \mathcal{S}$  | Probability of stochastic scenario $s$   | [-]   |

### Parameters for Temporal Structures

| Name                            | Domain           | Domains of Indices                                                   | Description                                                                                     | Units |
| ------------------------------- | ---------------- | -------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------- | ----- |
| $p^{\text{duration}}_{b_{k_y}}$ | $\mathbb{R}_{+}$ | $b_{k_y} \in \mathcal{B_{k_y}}$                                      | Duration of the timestep blocks $b_{k_y}$                                                       | [h]   |
| $p^{\text{duration}}_{y}$       | $\mathbb{R}_{+}$ | $p_y \in \mathcal{P}_y$                                              | Duration of the period $p_y$                                                                    | [h]   |
| $p^{\text{rp weight}}_{s,k_y}$  | $\mathbb{R}_{+}$ | $s \in \mathcal{S}, k_y \in \mathcal{K}_y$                           | Weight of representative period $k_y$ in stochastic scenario $s$                                | [-]   |
| $p^{\text{map}}_{s,p_y,k_y}$    | $\mathbb{R}_{+}$ | $s \in \mathcal{S}, p_y \in \mathcal{P}_y$, $k_y \in \mathcal{K}_y$  | Map with the weight of representative period $k_y$ in period $p_y$, and stochastic scenario $s$ | [-]   |

### Parameters for Groups

| Name                                | Domain           | Domains of Indices                                   | Description                                                   | Units |
| ----------------------------------- | ---------------- | ---------------------------------------------------- | ------------------------------------------------------------- | ----- |
| $p^{\text{min invest limit}}_{g,y}$ | $\mathbb{R}_{+}$ | $g \in \mathcal{G}^{\text{ai}}$, $y \in \mathcal{Y}$ | Minimum investment limit (potential) of group $g$ at year $y$ | [MW]  |
| $p^{\text{max invest limit}}_{g,y}$ | $\mathbb{R}_{+}$ | $g \in \mathcal{G}^{\text{ai}}$, $y \in \mathcal{Y}$ | Maximum investment limit (potential) of group $g$ at year $y$ | [MW]  |

### Parameters for Flows Relationship

| Name                         | Domain           | Domains of Indices                        | Description                                                    | Units |
| ---------------------------- | ---------------- | ----------------------------------------- | -------------------------------------------------------------- | ----- |
| $p^{\text{constant}}_{x,y}$  | $\mathbb{R}$     | $x \in \mathcal{X}$, $y \in \mathcal{Y}$  | Constant value in the flow relationship $x$ at year $y$        | [MW]  |
| $p^{\text{ratio}}_{x,y}$     | $\mathbb{R}$     | $x \in \mathcal{X}$, $y \in \mathcal{Y}$  | Ratio value in the flow relationship $x$ at year $y$           | [-]   |

### Parameters for the Model

| Name                              | Domain           | Description                                      | Units  |
| --------------------------------- | ---------------- | ------------------------------------------------ | ------ |
| $p^{\text{social discount rate}}$ | $\mathbb{R}_{+}$ | Social discount rate                             | [-]    |
| $p^{\text{discount year}}$        | $\mathbb{Z}_{+}$ | Discount year                                    | [year] |
| $p^{\text{power system base}}$    | $\mathbb{R}_{+}$ | Power system base                                | [MVA]  |
| $p^{\lambda}$                     | $[0, 1]$         | Risk aversion weight for the mean-CVaR objective | [-]    |
| $p^{\alpha}$                      | $(0, 1)$         | Confidence level for the Value at Risk threshold | [-]    |

### Extra Parameters for Discounting

| Name                                               | Domain           | Domains of Indices  | Description                                       | Units |
| -------------------------------------------------- | ---------------- | ------------------- | ------------------------------------------------- | ----- |
| $p^{\text{discounting factor operation cost}}_{y}$ | $\mathbb{R}_{+}$ | $y \in \mathcal{Y}$ | Discounting factor for operation cost at year $y$ | [-]   |

## [Variables](@id math-variables)

| Name                                               | Domain           | Domains of Indices                                                                                                                                                                                                | Description                                                                                                                           | Units   |
| -------------------------------------------------- | ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- | ------- |
| $v^{\text{flow}}_{f,k_y,b_{k_y}}$                  | $\mathbb{R}$     | $f \in \mathcal{F}$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$                                                                                                                                     | Flow $f$ between two assets in representative period $k_y$ and timestep block $b_{k_y}$                                               | [MW]    |
| $v^{\text{vintage flow}}_{f,v,k_y,b_{k_y}}$        | $\mathbb{R}$     | $f \in \mathcal{F}^{\text{out}}_{a,y} \mid a \in \mathcal{A}^{\text{p}} \cup \mathcal{A}^{\text{cv}} \cup \mathcal{A}^{\text{s}} $, $v \in \mathcal{V}$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$ | Vintage flow $f$ between two assets in commission year $v$ in representative period $k_y$ and timestep block $b_{k_y}$                | [MW]    |
| $v^{\text{inv}}_{a,y}$                             | $\mathbb{Z}_{+}$ | $a \in \mathcal{A}^{\text{i}}_y$, $y \in \mathcal{Y}$                                                                                                                                                             | Number of invested units of asset $a$ at year $y$                                                                                     | [units] |
| $v^{\text{decom aggregated}}_{a,y}$                | $\mathbb{Z}_{+}$ | $a \in \mathcal{A}^{\text{aggregated}}$, $y \in \mathcal{Y}$                                                                                                                                                      | Number of decommissioned units of asset $a$ that uses aggregated method at year $y$                                                   | [units] |
| $v^{\text{decom compact profiles}}_{a,y,v}$        | $\mathbb{Z}_{+}$ | $ (a,y,v) \in \mathcal{D}^{\text{compact profiles}}$                                                                                                                                                              | Number of decommissioned units of asset $a$ commissioned in year $v$ that uses compact profiles method at year $y$                    | [units] |
| $v^{\text{inv energy}}_{a,y}$                      | $\mathbb{Z}_{+}$ | $a \in \mathcal{A}^{\text{i}}_y \cap \mathcal{A}^{\text{se}}_y$, $y \in \mathcal{Y}$                                                                                                                              | Number of invested units of the energy component of the storage asset $a$ that uses energy method at year $y$                         | [units] |
| $v^{\text{decom energy aggregated}}_{a,y}$         | $\mathbb{Z}_{+}$ | $a \in \mathcal{A}^{\text{i}}_y \cap \mathcal{A}^{\text{se}}_y$, $y \in \mathcal{Y}$                                                                                                                              | Number of decommissioned units of the energy component of the storage asset $a$ that uses energy method at year $y$                   | [units] |
| $v^{\text{inv}}_{f,y}$                             | $\mathbb{Z}_{+}$ | $f \in \mathcal{F}^{\text{ti}}_y$, $y \in \mathcal{Y}$                                                                                                                                                            | Number of invested units of capacity increment of transport flow $f$ at year $y$                                                      | [units] |
| $v^{\text{decom aggregated}}_{f,y}$                | $\mathbb{Z}_{+}$ | $f \in \mathcal{F}^{\text{ti}}_y$, $y \in \mathcal{Y}$                                                                                                                                                            | Number of decommissioned units of capacity increment of transport flow $f$ at year $y$                                                | [units] |
| $v^{\text{rep-period-storage}}_{a,k_y,b_{k_y}}$    | $\mathbb{R}_{+}$ | $a \in \mathcal{A}^{\text{s}}_y \setminus \mathcal{A}^{\text{ss}}_y$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$                                                                                    | Rep-period-storage level for storage asset $a$, representative period $k_y$, and timestep block $b_{k_y}$                             | [MWh]   |
| $v^{\text{inter-period-storage}}_{a,s,p_y}$        | $\mathbb{R}_{+}$ | $a \in \mathcal{A^{\text{ss}}}_y$, $s \in \mathcal{S}$, $p_y \in \mathcal{P}_y$                                                                                                                                   | inter-period-storage level for storage asset $a$, stochastic scenario $s$, and period $p_y$                                           | [MWh]   |
| $v^{\text{is charging}}_{a,k_y,b_{k_y}}$           | $\{0, 1\}$       | $a \in \mathcal{A}^{\text{sb}}_y$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$                                                                                                                       | If an storage asset $a$ is charging or not in representative period $k_y$ and timestep block $b_{k_y}$                                | [-]     |
| $v^{\text{angle}}_{a,k_y,b_{k_y}}$                 | $\mathbb{R}$     | $a \in \mathcal{A}^{\text{dc-opf}}_y$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$                                                                                                                   | Electricity angle of asset $a$ in representative period $k_y$ and timestep block $b_{k_y}$                                            | [rad]   |
| $v^{\text{units on}}_{a,k_y,b_{k_y}}$              | $\mathbb{Z}_{+}$ | $a \in \mathcal{A}^{\text{uc}}_y$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$                                                                                                                       | Number of units ON of asset $a$ in representative period $k_y$ and timestep block $b_{k_y}$                                           | [units] |
| $v^{\text{start up}}_{a,k_y,b_{k_y}}$              | $\mathbb{Z}_{+}$ | $a \in \mathcal{A}^{\text{uc 3var}}_y$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$                                                                                                                  | Number of units of asset $a$ STARTING UP in representative period $k_y$ and timestep block $b_{k_y}$                                  | [units] |
| $v^{\text{shut down}}_{a,k_y,b_{k_y}}$             | $\mathbb{Z}_{+}$ | $a \in \mathcal{A}^{\text{uc 3var}}_y$, $k_y \in \mathcal{K}_y$, $b_{k_y} \in \mathcal{B_{k_y}}$                                                                                                                  | Number of units of asset $a$ SHUTTING DOWN in representative period $k_y$ and timestep block $b_{k_y}$                                | [units] |

## [Objective Function](@id math-objective-function)

### Expresssions for the Objective Function

There are two types of vintage methods for multi-year investment modelling: the aggregated method and the compact method. The aggregated method (`vintage_method = "aggregated"`) aggregates all units available in a year, regardless of when they were invested. The compact method (`vintage_method = "compact_profiles"` or `"compact_efficiencies"`) tracks availability by investment and operational year, enabling vintage-specific constraints while reducing model size. For more information on this topic, refer to the [vintage modeling](@ref vintage-modeling) concept, the [How to use](@ref multi-year-setup) guide, or [Wang and Morales-España (2025)](@ref scientific-refs).

For available units across years, we define the following expressions:

```math
\begin{aligned}
    v^{\text{available units aggregated}}_{a,y} & = p^{\text{initial units}}_{a,y} + \sum_{i \in \{\mathcal{Y}^\text{i}_a: y - p^{\text{technical lifetime}}_{a} + 1  \le i \le y \}}  v^{\text{inv}}_{a,i} - \sum_{i \in \{\mathcal{Y}: y - p^{\text{technical lifetime}}_{a} + 1  \le i \le y \}} v^{\text{decom aggregated}}_{a,i} \\
    & \forall a \in \mathcal{A}^{\text{aggregated}} \cup \mathcal{A}^{\text{operation}}, \forall y \in \mathcal{Y} \\
    v^{\text{available units compact}}_{a,y,v} & = p^{\text{initial units}}_{a,y,v} + v^{\text{inv}}_{a,v} - \sum_{i \in \{\mathcal{Y}: v < i \le y\} | (a,i,v) \in \mathcal{D}^{\text{compact profiles}}} v^{\text{decom compact profiles}}_{a,i,v}
 \\
    & \forall (a,y,v) \in \mathcal{D}^{\text{compact profiles}} \\
    v^{\text{available energy units aggregated}}_{a,y} & = p^{\text{initial storage units}}_{a,y} + \sum_{i \in \{\mathcal{Y}^\text{i}_a: y - p^{\text{technical lifetime}}_{a} + 1  \le i \le y \}}  v^{\text{inv energy}}_{a,i} - \sum_{i \in \{\mathcal{Y}: y - p^{\text{technical lifetime}}_{a} + 1  \le i \le y \}} v^{\text{decom energy aggregated}}_{a,i} \\
    & \forall a \in \mathcal{A}^{\text{se}}_y, \forall y \in \mathcal{Y} \\
    v^{\text{available export units aggregated}}_{f,y} & = p^{\text{initial export units}}_{f,y} + \sum_{i \in \{\mathcal{Y}^\text{i}_f: y - p^{\text{technical lifetime}}_{f} + 1  \le i \le y \}}  v^{\text{inv}}_{f,i} - \sum_{i \in \{\mathcal{Y}: y - p^{\text{technical lifetime}}_{f} + 1  \le i \le y \}} v^{\text{decom aggregated}}_{f,i} \\
    & \forall f \in \mathcal{F}^{\text{t}}_y, \forall y \in \mathcal{Y} \\
    v^{\text{available import units aggregated}}_{f,y} & = p^{\text{initial import units}}_{f,y} + \sum_{i \in \{\mathcal{Y}^\text{i}_f: y - p^{\text{technical lifetime}}_{f} + 1  \le i \le y \}}  v^{\text{inv}}_{f,i} - \sum_{i \in \{\mathcal{Y}: y - p^{\text{technical lifetime}}_{f} + 1  \le i \le y \}} v^{\text{decom aggregated}}_{f,i} \\
    & \forall f \in \mathcal{F}^{\text{t}}_y, \forall y \in \mathcal{Y} \\
\end{aligned}
```

!!! warning "Planning horizon longer than the technical lifetime"
    The aggregated decommission variables $v^{\text{decom aggregated}}_{a,i}$ do not record the commission year of the units they remove. Units invested in year $v$ and decommissioned in a later year $i$ leave the investment sum after year $v + p^{\text{technical lifetime}}_{a} - 1$, but they keep being subtracted through the decommission sum after that year. When the planning horizon is longer than the technical lifetime, these units are therefore subtracted twice, and $v^{\text{available units aggregated}}_{a,y}$ may underestimate the available units. The same holds for the storage energy units and for the transport flow units. This simplification keeps the aggregated method small.

The compact expression does not have this issue. The variable $v^{\text{decom compact profiles}}_{a,i,v}$ carries the commission year $v$, and $v^{\text{available units compact}}_{a,y,v}$ only exists for $(a,y,v) \in \mathcal{D}^{\text{compact profiles}}$, i.e., while vintage $v$ is within its technical lifetime in year $y$. The decommissions of a vintage therefore leave the available units together with the vintage. This makes the compact methods exact for decommissionable assets whose technical lifetime is shorter than the planning horizon, at the cost of a larger model. See [vintage modeling](@ref vintage-modeling) for the asset types this applies to.

In addition, we define the following expressions to determine the available units. This expression takes a few forms depending on whether the asset uses the aggregated or compact profiles method.

- If the asset uses aggregated method

```math
\begin{aligned}
    v^{\text{available units}}_{a,y} & = v^{\text{available units aggregated}}_{a,y} \quad \forall a \in \mathcal{A}, \forall y \in \mathcal{Y}
\end{aligned}
```

- If the asset uses compact profiles method

```math
\begin{aligned}
    v^{\text{available units}}_{a,y} & = \sum_{v \in \mathcal{V} | (a,y,v) \in \mathcal{D}^{\text{compact profiles}}} v^{\text{available units compact}}_{a,y,v} \quad \forall a \in \mathcal{A}, \forall y \in \mathcal{Y}
\end{aligned}
```

- Storage assets with energy method always use aggregated method

```math
\begin{aligned}
    v^{\text{available energy units}}_{a,y} & = v^{\text{available energy units aggregated}}_{a,y} \quad \forall a \in \mathcal{A}^{\text{se}}_y, \forall y \in \mathcal{Y}
\end{aligned}
```

- Transport assets always use aggregated method

```math
\begin{aligned}
    v^{\text{available export units}}_{f,y} & = v^{\text{available export units aggregated}}_{f,y} \quad \forall f \in \mathcal{F}^{\text{t}}_y, \forall y \in \mathcal{Y} \\
    v^{\text{available import units}}_{f,y} & = v^{\text{available import units aggregated}}_{f,y} \quad \forall f \in \mathcal{F}^{\text{t}}_y, \forall y \in \mathcal{Y}
\end{aligned}
```

### Economic Representation for the Objective Function

The model accounts for discounting in multi-year investment modelling. For more information on this topic, refer to the [economic representation](@ref economic-representation) concept, the [How to use](@ref multi-year-setup) guide, or [Wang and Tejada-Arango (2025)](@ref scientific-refs).

#### Discounting Factor for Asset Investment Costs

```math
p_{a, y}^{\text{discounting factor asset inv cost}}=
\begin{cases}
0, & p_{a,y}^{\text{inv cost}} = 0, \\
\dfrac{1}{(1+p^{\text{social discount rate}})^{y-p^{\text{discount year}}}}
\left(1+p_{a,y}^{\text{technology-specific discount rate}}-\dfrac{p_{a,y}^{\text{salvage value}}}{p_{a,y}^{\text{inv cost}}}\right), & p_{a,y}^{\text{inv cost}} > 0,
\end{cases}
\quad \forall a \in \mathcal{A}_y^{\text{i}}, \forall y \in \mathcal{Y}
```

where salvage value is

```math
p^{\text{salvage value}}_{a, y} = p^{\text{annualized inv cost}}_{a, y} \sum_{i=y^{\text{last}}+1}^{y + p^{\text{economic lifetime}}_{a, y} - 1} \frac{1}{(1 + p^{\text{technology-specific discount rate}}_{a, y})^{i - y} } \quad \forall a \in \mathcal{A}_y^{\text{i}}, \forall y \in \mathcal{Y}
```

and where annualized cost is

```math
p^{\text{annualized inv cost}}_{a, y} =
\begin{cases}
\dfrac{p^{\text{inv cost}}_{a,y}}{p^{\text{economic lifetime}}_{a,y}}, & p^{\text{technology-specific discount rate}}_{a,y}=0, \\
\dfrac{p^{\text{technology-specific discount rate}}_{a,y}}{1-\dfrac{1}{(1+p^{\text{technology-specific discount rate}}_{a,y})^{p^{\text{economic lifetime}}_{a,y}}}}p^{\text{inv cost}}_{a,y}, & p^{\text{technology-specific discount rate}}_{a,y}>0,
\end{cases}
\quad \forall a \in \mathcal{A}_y^{\text{i}}, \forall y \in \mathcal{Y}
```

!!! info "The same formula covers single-year and multi-year models"
    The discounting factor above (and its transport-flow counterpart below) needs no special case for single-year versus multi-year models. In plain terms, the model charges the annualized cost once for every year of the asset's economic lifetime that falls inside the model horizon, starting from the commissioning year $y$, while the salvage value credits back the lifetime years that extend beyond the horizon, so an investment is never charged for time it is not used within the study. The commissioning year is the key differentiator: in a single-year model only the commissioning year lies inside the horizon, so the factor charges exactly one year of annualized cost (discounted to the discount year by the social rate only), whereas in a multi-year model the same factor additionally charges the remaining represented years, each first discounted back to the commissioning year with the technology-specific rate and then to the discount year with the social rate.

#### Discounting Factor for Storage-Energy Investment Costs

```math
p_{a, y}^{\text{discounting factor asset energy inv cost}}=
\begin{cases}
0, & p_{a,y}^{\text{inv cost energy}} = 0, \\
\dfrac{1}{(1+p^{\text{social discount rate}})^{y-p^{\text{discount year}}}}
\left(1+p_{a,y}^{\text{technology-specific discount rate}}-\dfrac{p_{a,y}^{\text{salvage value energy}}}{p_{a,y}^{\text{inv cost energy}}}\right), & p_{a,y}^{\text{inv cost energy}} > 0,
\end{cases}
\quad \forall a \in \mathcal{A}_y^{\text{i}} \cap \mathcal{A}_y^{\text{se}}, \forall y \in \mathcal{Y}
```

where salvage value is

```math
p^{\text{salvage value energy}}_{a, y} = p^{\text{annualized inv cost energy}}_{a, y} \sum_{i=y^{\text{last}}+1}^{y + p^{\text{economic lifetime}}_{a, y} - 1} \frac{1}{(1 + p^{\text{technology-specific discount rate}}_{a, y})^{i - y} } \quad \forall a \in \mathcal{A}_y^{\text{i}} \cap \mathcal{A}_y^{\text{se}}, \forall y \in \mathcal{Y}
```

and where annualized cost is

```math
p^{\text{annualized inv cost energy}}_{a, y} =
\begin{cases}
\dfrac{p^{\text{inv cost energy}}_{a,y}}{p^{\text{economic lifetime}}_{a,y}}, & p^{\text{technology-specific discount rate}}_{a,y}=0, \\
\dfrac{p^{\text{technology-specific discount rate}}_{a,y}}{1-\dfrac{1}{(1+p^{\text{technology-specific discount rate}}_{a,y})^{p^{\text{economic lifetime}}_{a,y}}}}p^{\text{inv cost energy}}_{a,y}, & p^{\text{technology-specific discount rate}}_{a,y}>0,
\end{cases}
\quad \forall a \in \mathcal{A}_y^{\text{i}} \cap \mathcal{A}_y^{\text{se}}, \forall y \in \mathcal{Y}
```

#### Discounting Factor for Flow Investment Costs

```math
p_{f, y}^{\text{discounting factor flow inv cost}}=
\begin{cases}
0, & p_{f,y}^{\text{inv cost}} = 0, \\
\dfrac{1}{(1+p^{\text{social discount rate}})^{y-p^{\text{discount year}}}}
\left(1+p_{f,y}^{\text{technology-specific discount rate}}-\dfrac{p_{f,y}^{\text{salvage value}}}{p_{f,y}^{\text{inv cost}}}\right), & p_{f,y}^{\text{inv cost}} > 0,
\end{cases}
\quad \forall f \in \mathcal{F}_y^{\text{ti}}, \forall y \in \mathcal{Y}
```

where salvage value is

```math
p^{\text{salvage value}}_{f, y} = p^{\text{annualized inv cost}}_{f, y} \sum_{i=y^{\text{last}}+1}^{y + p^{\text{economic lifetime}}_{f, y} - 1} \frac{1}{(1 + p^{\text{technology-specific discount rate}}_{f, y})^{i - y} } \quad \forall f \in \mathcal{F}_y^{\text{ti}}, \forall y \in \mathcal{Y}
```

and where annualized cost is

```math
p^{\text{annualized inv cost}}_{f, y} =
\begin{cases}
\dfrac{p^{\text{inv cost}}_{f,y}}{p^{\text{economic lifetime}}_{f,y}}, & p^{\text{technology-specific discount rate}}_{f,y}=0, \\
\dfrac{p^{\text{technology-specific discount rate}}_{f,y}}{1-\dfrac{1}{(1+p^{\text{technology-specific discount rate}}_{f,y})^{p^{\text{economic lifetime}}_{f,y}}}}p^{\text{inv cost}}_{f,y}, & p^{\text{technology-specific discount rate}}_{f,y}>0,
\end{cases}
\quad \forall f \in \mathcal{F}_y^{\text{ti}}, \forall y \in \mathcal{Y}
```

#### Discounting Factor for Operation Costs

```math
p_{y}^{\text{discounting factor operation cost}}= \sum^{\text{next}(y)-1}_{y`=y} \frac{1}{(1+p^{\text{social discount rate}})^{y`-p^{\text{discount year}}}} \quad \forall y \in \mathcal{Y}
```

This definition of the discount factor at year $y$ includes the discounts for the range of years from the milestone year $y$ to the next milestone year $y+1$, i.e., \{$y$, $y$+1, ..., next($y$)-1\}, so the discounts at the non-modeled years are also correctly considered. When $y$=last($y$), only the discount at year $y$ is included.

### Objective Function Definition

The objective function is formulated as a two-stage stochastic optimization problem, where the investment decisions are the first-stage variables and the expected value of the operation variables is in the second stage. When the risk aversion weight $p^{\lambda} > 0$ and there are multiple stochastic scenarios ($|\mathcal{S}| > 1$), the model uses a mean-CVaR (Conditional Value at Risk) formulation to incorporate risk into the objective to the operation costs (i.e., the risk measure only applies to uncertain quantities).

```math
\begin{aligned}
\text{{minimize}} & \quad assets\_investment\_cost +assets\_fixed\_cost \\
                  & + flows\_investment\_cost + flows\_fixed\_cost \\
                  & + (1 - p^{\lambda}) \cdot \bigg[\sum_{s \in \mathcal{S}} p^{\text{probability}}_{s} \cdot (flows\_operational\_cost_{s} + unit\_on\_cost_{s} + start\_up\_cost_{s} + shut\_down\_cost_{s}) \bigg] \\
                                    & + (1 - p^{\lambda}) \cdot C^{\text{DR shifting}} \\
                        & + p^{\lambda} \cdot \text{CVaR}_{p^{\alpha}}
\end{aligned}
```

where the CVaR term is:

```math
\text{CVaR}_{p^{\alpha}} = v^{\mu} + \frac{1}{1 - p^{\alpha}} \sum_{s \in \mathcal{S}} p^{\text{probability}}_{s} \cdot v^{\xi}_{s}
```

!!! note
    When $p^{\lambda} = 0$ (the default), the CVaR variables are not created and the objective reduces to the standard expected cost minimization.

Where:

```math
\begin{aligned}
assets\_investment\_cost &= \sum_{y \in \mathcal{Y}} \sum_{a \in \mathcal{A}^{\text{i}}_y } p_{a, y}^{\text{discounting factor asset inv cost}} \cdot p^{\text{inv cost}}_{a,y} \cdot p^{\text{capacity}}_{a} \cdot v^{\text{inv}}_{a,y} \\ &+  \sum_{y \in \mathcal{Y}} \sum_{a \in \mathcal{A}^{\text{se}}_y \cap \mathcal{A}^{\text{i}}_y } p_{a, y}^{\text{discounting factor asset energy inv cost}} \cdot p^{\text{inv cost energy}}_{a,y} \cdot p^{\text{capacity storage energy}}_{a} \cdot v^{\text{inv energy}}_{a,y}   \\
assets\_fixed\_cost &= \sum_{y \in \mathcal{Y}} \sum_{a \in \mathcal{A}^{\text{aggregated}} \cup \mathcal{A}^{\text{operation}} } p_{y}^{\text{discounting factor operation cost}} \cdot p^{\text{fixed cost}}_{a,y} \cdot p^{\text{capacity}}_{a} \cdot v^{\text{available units aggregated}}_{a,y} \\
& + \sum_{(a,y,v) \in \mathcal{D}^{\text{compact profiles}} }  p_{y}^{\text{discounting factor operation cost}} \cdot p^{\text{fixed cost}}_{a,v} \cdot p^{\text{capacity}}_{a} \cdot v^{\text{available units compact}}_{a,y,v} \\
& + \sum_{y \in \mathcal{Y}} \sum_{a \in \mathcal{A}^{\text{se}}_y \cap (\mathcal{A}^{\text{aggregated}} \cup \mathcal{A}^{\text{operation}}) } p_{y}^{\text{discounting factor operation cost}} \cdot p^{\text{fixed cost energy}}_{a,y} \cdot p^{\text{capacity storage energy}}_{a} \cdot v^{\text{available energy capacity aggregated}}_{a,y} \\
flows\_investment\_cost &= \sum_{y \in \mathcal{Y}} \sum_{f \in \mathcal{F}^{\text{ti}}_y} p_{f, y}^{\text{discounting factor flow inv cost}} \cdot p^{\text{inv cost}}_{f,y} \cdot p^{\text{capacity}}_{f} \cdot v^{\text{inv}}_{f,y} \\
flows\_fixed\_cost &= \frac{1}{2} \sum_{y \in \mathcal{Y}} \sum_{f \in \mathcal{F}^{\text{t}}_y} p_{y}^{\text{discounting factor operation cost}} \cdot p^{\text{fixed cost}}_{f,y} \cdot p^{\text{capacity}}_{f} \cdot \left( v^{\text{available export units}}_{f,y} + v^{\text{available import units}}_{f,y} \right) \\
flows\_operational\_cost_{s} &=
\sum_{y \in \mathcal{Y}} \sum_{k_y \in \mathcal{K}_y} \sum_{b_{k_y} \in \mathcal{B_{k_y}}} p_{y}^{\text{discounting factor operation cost}} \cdot p^{\text{rp weight}}_{s,k_y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot \bigg( \sum_{f \in F^{\text{out}}_{a,y} | a \in \mathcal{A}^{\text{compact profiles}} \cup \mathcal{A}^{\text{aggregated}} \cup \mathcal{A}^{\text{operation}} } (p^{\text{commodity price}}_{f, y} / p^{\text{producer efficiency}}_{f, v} + p^{\text{operational cost}}_{f, y}) \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \\
& + \sum_{f \in F^{\text{out}}_{a,y} | a \in \mathcal{A}^{\text{compact efficiencies}}}  \sum_{v \in \mathcal{V}} (p^{\text{commodity price}}_{f, y} / p^{\text{producer efficiency}}_{f, v} + p^{\text{operational cost}}_{f, y}) \cdot v^{\text{vintage flow}}_{f,v,k_y,b_{k_y}} \bigg) \\
unit\_on\_cost_{s} &= \sum_{y \in \mathcal{Y}} \sum_{a \in \mathcal{A}^{\text{uc}}_y} \sum_{k_y \in \mathcal{K}_y} \sum_{b_{k_y} \in \mathcal{B_{k_y}}} p_{y}^{\text{discounting factor operation cost}} \cdot p^{\text{rp weight}}_{s,k_y} \cdot p^{\text{units on cost}}_{a,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot v^{\text{units on}}_{a,k_y,b_{k_y}} \\
start\_up\_cost_{s} &= \sum_{y \in \mathcal{Y}} \sum_{a \in \mathcal{A}^{\text{uc 3var}}_y} \sum_{k_y \in \mathcal{K}_y} \sum_{b_{k_y} \in \mathcal{B}^{\text{uc}}_{a,y,k_y}} p_{y}^{\text{discounting factor operation cost}} \cdot p^{\text{rp weight}}_{s,k_y} \cdot p^{\text{start up cost}}_{a,y} \cdot v^{\text{start up}}_{a,k_y,b_{k_y}} \\
shut\_down\_cost_{s} &= \sum_{y \in \mathcal{Y}} \sum_{a \in \mathcal{A}^{\text{uc 3var}}_y} \sum_{k_y \in \mathcal{K}_y} \sum_{b_{k_y} \in \mathcal{B}^{\text{uc}}_{a,y,k_y}} p_{y}^{\text{discounting factor operation cost}} \cdot p^{\text{rp weight}}_{s,k_y} \cdot p^{\text{shut down cost}}_{a,y} \cdot v^{\text{shut down}}_{a,k_y,b_{k_y}}
\end{aligned}
```

#### Demand Response Shifting Cost

The demand-response shifting-cost component is aggregated using expected representative-period frequencies and is added separately from the scenario-indexed operating costs. It is therefore not included in the CVaR term in the current formulation.

Let $\Delta b_{k_y}=b^{\text{end}}_{k_y}-b^{\text{start}}_{k_y}+1$ be the number of base timesteps in DR block $b_{k_y}$, $\rho_{k_y}$ its base-timestep duration in hours, $c^{\text{DR shifting}}_{a,y}$ the shifting-cost rate in currency per MWh, and $D^{\text{op}}_{a,y}$ the operation discount weight.

For scenario probability $p_s$ and representative-period mapping weight $w_{s,y,p}$, the expected occurrence weight is:

```math
\Omega_{y,k_y} = \sum_{s \in \mathcal{S}} p_s \sum_{p \in \mathcal{P}_{s,y,k_y}} w_{s,y,p}
```

Here, $\mathcal{P}_{s,y,k_y}$ is the set of original periods mapped to representative period $k_y$ in scenario $s$ for milestone year $y$.

The shifting-cost component is:

```math
C^{\text{DR shifting}} = \sum_{y \in \mathcal{Y}} \sum_{a \in \mathcal{A}^{\text{DR}}_y} \sum_{k_y \in \mathcal{K}_y} \sum_{b_{k_y} \in \mathcal{B}_{k_y}} D^{\text{op}}_{a,y} \, \Omega_{y,k_y} \, \rho_{k_y} \, \Delta b_{k_y} \, c^{\text{DR shifting}}_{a,y} \, v^{\text{dr+}}_{a,k_y,b_{k_y}}
```

The cost rate is applied to upward shifted demand; multiplying by timestep duration and block length converts the power deviation to shifted energy. In the full objective, this component is weighted by $(1-p^{\lambda})$. It is not included in the scenario-indexed operating costs or the CVaR term in the current formulation.

## [Constraints](@id math-constraints)

### [Capacity Constraints](@id cap-constraints)

#### Maximum Output Flows Limit

Maximum output flow constraints depend on the chosen vintage method (aggregated, compact_profiles, or compact_efficiencies). For more information on this topic, refer to the [vintage modeling](@ref vintage-modeling) concept, the [How to use](@ref multi-year-setup) guide, or [Wang and Morales-España (2025)](@ref scientific-refs).

```math
\begin{aligned}
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{capacity coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \leq p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot v^{\text{available units aggregated}}_{a,y}  \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in (\mathcal{A}^{\text{aggregated}} \cup \mathcal{A}^{\text{operation}}) \cap \left(\mathcal{A}^{\text{cv}} \cup \left(\mathcal{A}^{\text{s}} \setminus \mathcal{A}^{\text{sb}}_y \right)  \cup \mathcal{A}^{\text{p}} \right), \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}} \\ \\
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{capacity coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \leq p^{\text{capacity}}_{a} \cdot \sum_{v \in \mathcal{V} | (a,y,v) \in \mathcal{D}^{\text{compact profiles}}} p^{\text{availability profile}}_{a,v,k_y,b_{k_y}} \cdot v^{\text{available units compact}}_{a,y,v}  \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{compact profiles}} \cap \left(\mathcal{A}^{\text{cv}} \cup \left(\mathcal{A}^{\text{s}} \setminus \mathcal{A}^{\text{sb}}_y \right) \cup \mathcal{A}^{\text{p}} \right), \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\\ \\
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y} } p^{\text{capacity coefficient}}_{f,v} \cdot v^{\text{vintage flow}}_{f,v,k_y,b_{k_y}} \leq p^{\text{capacity}}_{a} \cdot p^{\text{availability profile}}_{a,v,k_y,b_{k_y}} \cdot v^{\text{available units compact}}_{a,y,v},  \quad
\\ \forall y \in \mathcal{Y}, \forall v \in \mathcal{V}, \forall a \in \mathcal{A}^{\text{compact efficiencies}}, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

Storage assets using the method to avoid charging and discharging simultaneously, i.e., $a \in \mathcal{A}^{\text{sb}}_y$, use the following constraints instead of the previous one:

- Maximum output flows limit for storage assets such that $a \in \mathcal{A}^{\text{sb}}_y \cap \mathcal{A}^{\text{i}}_y$

```math
\begin{aligned}
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{capacity coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \leq p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot \left(p^{\text{capacity}}_{a} \cdot p^{\text{init units}}_{a,y} + p^{\text{max inv limit}}_{a,y} \right) \cdot \left(1 - v^{\text{is charging}}_{a,k_y,b_{k_y}} \right) \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{sb}}_y \cap \mathcal{A}^{\text{i}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

```math
\begin{aligned}
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{capacity coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \leq p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot \left(p^{\text{init units}}_{a,y} \cdot (1 - v^{\text{is charging}}_{a,k_y,b_{k_y}}) - v^{\text{available units}}_{a,y} \right)
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{sb}}_y \cap \mathcal{A}^{\text{i}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

!!! info
    The negative sign before the $v^{\text{available units}}_{a,y}$ is because the available units include the $p^{\text{init units}}_{a,y}$ in its calculation.

- Maximum output flows limit for storage assets such that $a \in \mathcal{A}^{\text{sb}}_y \setminus \mathcal{A}^{\text{i}}_y$

```math
\begin{aligned}
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{capacity coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \leq p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot p^{\text{init units}}_{a,y} \cdot \left(1 - v^{\text{is charging}}_{a,k_y,b_{k_y}} \right) \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{sb}}_y \setminus \mathcal{A}^{\text{i}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

#### Maximum Input Flows Limit

```math
\begin{aligned}
\sum_{f \in \mathcal{F}^{\text{in}}_{a,y}} p^{\text{capacity coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \leq p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot v^{\text{available units}}_{a,y}   \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{s}} \setminus \mathcal{A}^{\text{sb}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

Storage assets using the method to avoid charging and discharging simultaneously, i.e., $a \in \mathcal{A}^{\text{sb}}$, use the following constraints instead of the previous one:

- Maximum input flows limit for storage assets such that $a \in \mathcal{A}^{\text{sb}}_y \cap \mathcal{A}^{\text{i}}_y$

```math
\begin{aligned}
\sum_{f \in \mathcal{F}^{\text{in}}_{a,y}} p^{\text{capacity coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \leq p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot \left(p^{\text{capacity}}_{a} \cdot p^{\text{init units}}_{a,y} + p^{\text{max inv limit}}_{a,y} \right)  \cdot v^{\text{is charging}}_{a,k_y,b_{k_y}} \quad \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{sb}}_y \cap \mathcal{A}^{\text{i}}_y, \forall k_y \in \mathcal{K_y},\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

```math
\begin{aligned}
\sum_{f \in \mathcal{F}^{\text{in}}_{a,y}} p^{\text{capacity coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \leq p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot \left(p^{\text{init units}}_{a,y} \cdot v^{\text{is charging}}_{a,k_y,b_{k_y}} - v^{\text{available units}}_{a,y} \right)  \quad \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{sb}}_y \cap \mathcal{A}^{\text{i}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

!!! info
    The negative sign before the $v^{\text{available units}}_{a,y}$ is because the available units include the $p^{\text{init units}}_{a,y}$ in its calculation.

- Maximum input flows limit for storage assets such that $a \in \mathcal{A}^{\text{sb}}_y \setminus \mathcal{A}^{\text{i}}_y$

```math
\begin{aligned}
\sum_{f \in \mathcal{F}^{\text{in}}_{a,y}} p^{\text{capacity coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \leq p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot p^{\text{init units}}_{a,y}  \cdot v^{\text{is charging}}_{a,k_y,b_{k_y}} \quad \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{sb}}_y \setminus \mathcal{A}^{\text{i}}_y, \forall k_y \in \mathcal{K_y},\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

#### Lower Limit for Available Units Compact method

```math
\begin{aligned}
    v^{\text{available units compact}}_{a,y,v} \ge 0 \quad  \forall (a,y,v) \in \mathcal{D}^{\text{compact profiles}}
\end{aligned}
```

#### Lower Limit for Flows

```math
v^{\text{flow}}_{f,k_y,b_{k_y}} \geq 0 \quad \forall y \in \mathcal{Y}, \forall f \in (\mathcal{F} \setminus \mathcal{F}^t) \;\text{with}\; a^{\text{from}}_f \notin \mathcal{A}^{\text{compact efficiencies}}, \forall k_y \in \mathcal{K}_y, \forall b_{k_y} \in \mathcal{B_{k_y}}
```

```math
v^{\text{vintage flow}}_{f,v,k_y,b_{k_y}} \geq 0 \quad \forall y \in \mathcal{Y}, \forall v \in \mathcal{V}, \forall f \in ( \mathcal{F}^{\text{out}}_{a,y} \setminus \mathcal{F}^t ) \;\text{with}\; a^{\text{from}}_f \in \mathcal{A}^{\text{compact efficiencies}}, \forall k_y \in \mathcal{K}_y, \forall b_{k_y} \in \mathcal{B_{k_y}}
```

```math
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{capacity coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \geq 0 \quad \forall y \in \mathcal{Y}, \forall a \in (\mathcal{A}^{\text{p}} \cup \mathcal{A}^{\text{cv}} \cup \mathcal{A}^{\text{s}} ) \setminus \mathcal{A}^{\text{uc}} \setminus \mathcal{A}^{\text{compact efficiencies}} \;\text{with}\; \mathcal{F}^{\text{out}}_{a,y} \cap \mathcal{F}^t \neq \emptyset, \forall k_y \in \mathcal{K}_y, \forall b_{k_y} \in \mathcal{B_{k_y}}
```

```math
\sum_{f \in \mathcal{F}^{\text{in}}_{a,y}} p^{\text{capacity coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \geq 0 \quad \forall y \in \mathcal{Y}, \forall a \in (\mathcal{A}^{\text{cv}} \cup \mathcal{A}^{\text{s}}) \setminus \mathcal{A}^{\text{compact efficiencies}} \;\text{with}\; \mathcal{F}^{\text{in}}_{a,y} \cap \mathcal{F}^t \neq \emptyset, \forall k_y \in \mathcal{K}_y, \forall b_{k_y} \in \mathcal{B_{k_y}}
```

```math
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{capacity coefficient}}_{f,v} \cdot v^{\text{vintage flow}}_{f,v,k_y,b_{k_y}} \geq 0 \quad  \forall y \in \mathcal{Y}, \forall v \in \mathcal{V}, \forall a \in (\mathcal{A}^{\text{p}} \cup \mathcal{A}^{\text{cv}} \cup \mathcal{A}^{\text{s}} ) \cap \mathcal{A}^{\text{compact efficiencies}} \;\text{with}\; \mathcal{F}^{\text{out}}_{a,y} \cap \mathcal{F}^t \neq \emptyset, \forall k_y \in \mathcal{K}_y, \forall b_{k_y} \in \mathcal{B_{k_y}}
```

### [Vintage Flow Sum Constraints](@id vintage-sum-constraints)

When the compact efficiencies method is selected, the model introduces vintage flow variables which represent flows from different commissioning years alongside the standard flow variables. Vintage flow variables are included only where relevant, such as in the objective function, capacity constraints, and conversion balance. In all other cases, standard flow variables are used. A linkage is established between the two sets of variables to maintain consistency.

```math
\\  \sum_{v \in \mathcal{V} | (a,y,v) \in \mathcal{D}^{\text{compact efficiencies}}} v^{\text{vintage flow}}_{f,v,k_y,b_{k_y}} = v^{\text{flow}}_{f,k_y,b_{k_y}}, \forall y \in \mathcal{Y},  \forall f \in \mathcal{F}^{\text{out}}_{a,y}, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
```

### [Unit Commitment Constraints](@id uc-constraints)

Production and conversion assets within the set $\mathcal{A}^{\text{uc}}$ will contain the unit commitment constraints in the model. These constraints are based on the work of [Morales-España et al. (2013)](@ref scientific-refs) and [Morales-España et al. (2014)](@ref scientific-refs).

The model supports a basic unit commitment version using only $v^{\text{units on}}$ and a 3var version using $v^{\text{units on}}$, $v^{\text{start up}}$, and $v^{\text{shut down}}$. The output and ramping limits apply to both versions; the logical, minimum up/down time, and maximum up time constraints apply to the 3var version.

For the unit commitment constraints, we define the following expression for the flow that is above the minimum operating point of the asset:

```math
e^{\text{flow above min}}_{a,k_y,b_{k_y}} = \sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} v^{\text{flow}}_{f,k_y,b_{k_y}} - p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot p^{\text{min operating point}}_{a,y} \cdot v^{\text{on}}_{a,k_y,b_{k_y}}  \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{uc}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
```

#### Limit to the units on variable

```math
v^{\text{on}}_{a,k_y,b_{k_y}} \leq v^{\text{available units}}_{a,y}  \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{uc}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B}_{k_y}
```

#### Maximum output flow above the minimum operating point

```math
e^{\text{flow above min}}_{a,y,k_y,b_{k_y}} \leq p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot \left(1 - p^{\text{min operating point}}_{a,y} \right) \cdot v^{\text{on}}_{a,k_y,b_{k_y}}  \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{uc}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B}_{k_y}
```

#### Minimum output flow above the minimum operating point

```math
e^{\text{flow above min}}_{a,k_y,b_{k_y}} \geq 0  \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{uc}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B}_{k_y}
```

#### [Initial and boundary conditions](@id uc-initial-conditions)

The commitment state before the first block of each representative period is given by the optional initial state of the asset. Let $\mathcal{A}^{\text{uc init}}_y \subseteq \mathcal{A}^{\text{uc}}_y$ be the assets with a defined $p^{\text{init units on}}_{a,y}$, and let $b^{\text{first}}_{k_y}$ and $b^{\text{last}}_{k_y}$ be the first and last blocks of $\mathcal{B}^{\text{uc}}_{a,y,k_y}$.

- For $a \in \mathcal{A}^{\text{uc init}}_y$, the block before $b^{\text{first}}_{k_y}$ has $p^{\text{init units on}}_{a,y}$ units on. The same initial state applies to every representative period.
- For $a \notin \mathcal{A}^{\text{uc init}}_y$, the model uses a cyclic boundary condition: the block before $b^{\text{first}}_{k_y}$ is $b^{\text{last}}_{k_y}$, and the minimum/maximum up and down time windows wrap around to the end of the representative period.
- In a rolling-horizon run, the initial state of each window is the solution of the previous window, including the start-up and shut-down history inside the minimum/maximum up and down time windows. See the [rolling horizon tutorial](@ref rolling-horizon-tutorial).

The initial on and off durations are given in hours, so the model converts them to whole timesteps. It divides each duration by the timestep length and rounds up, so the recorded history is never shorter than the input duration. The model also requires at least one timestep:

```math
n^{\text{on}}_{a,y} = \max\left(\left\lceil \frac{p^{\text{init on duration}}_{a,y}}{\text{timestep length}} \right\rceil, 1\right),
\qquad
n^{\text{off}}_{a,y} = \max\left(\left\lceil \frac{p^{\text{init off duration}}_{a,y}}{\text{timestep length}} \right\rceil, 1\right).
```

For example, with one-hour timesteps and an initial on duration of 0 hours, the calculation gives $n^{\text{on}}_{a,y} = \max(\lceil 0 / 1 \rceil, 1) = 1$. The model treats the initial start-up as happening at timestep $1 - 1 = 0$, just before the first modeled timestep (timestep 1). This keeps the initial state before the modeled period instead of treating it as a start-up during timestep 1. The same rule applies to the initial off duration and shut-downs. The initially-on units are treated as units that started up at timestep $1 - n^{\text{on}}_{a,y}$, and the initially-off units ($v^{\text{available units}}_{a,y} - p^{\text{init units on}}_{a,y}$) as units that shut down at timestep $1 - n^{\text{off}}_{a,y}$. A missing duration means that the corresponding minimum time is already satisfied.

When $a \in \mathcal{A}^{\text{uc init}}_y$, the following terminal condition prevents the model from benefiting from leaving fewer units on at the end of the representative period than at its start. It is not added in a rolling-horizon run, where the next window continues from the solution.

```math
v^{\text{on}}_{a, k_y, b^{\text{last}}_{k_y}} \geq p^{\text{init units on}}_{a,y} \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{uc init}}_y, \forall k_y \in \mathcal{K}_y
```

#### Tight logical constraints for start-up and shut-down variables

```math
v^{\text{on}}_{a, k_y, b_{k_y}} - v^{\text{on}}_{a, k_y, (b_{k_y} - 1)} = v^{\text{start up}}_{a, k_y, b_{k_y}} - v^{\text{shut down}}_{a, k_y, b_{k_y}} \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{uc 3var}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B}_{k_y} \setminus \{b^{\text{first}}_{k_y}\}
\\ v^{\text{on}}_{a, k_y, b^{\text{first}}_{k_y}} - p^{\text{init units on}}_{a,y} = v^{\text{start up}}_{a, k_y, b^{\text{first}}_{k_y}} - v^{\text{shut down}}_{a, k_y, b^{\text{first}}_{k_y}} \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{uc 3var}}_y \cap \mathcal{A}^{\text{uc init}}_y, \forall k_y \in \mathcal{K}_y
\\ v^{\text{on}}_{a, k_y, b^{\text{first}}_{k_y}} - v^{\text{on}}_{a, k_y, b^{\text{last}}_{k_y}} = v^{\text{start up}}_{a, k_y, b^{\text{first}}_{k_y}} - v^{\text{shut down}}_{a, k_y, b^{\text{first}}_{k_y}} \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{uc 3var}}_y \setminus \mathcal{A}^{\text{uc init}}_y, \forall k_y \in \mathcal{K}_y
```

#### Minimum Up and Down Time Constraints

```math
\sum_{\substack{i \in \mathcal{B}^{\text{su}}_{a, y, {k_y}}\text{: start}(b_{k_y}) - p_{a,y}^{\text{minimum up time}} + 1 \\ \leq \text{start}(i) \leq \text{start}(b_{k_{y}})}} v_{a, k_y, i}^{\text{start up}} + e^{\text{start up before}}_{a,k_y,b_{k_y}} \leq v_{a, k_y, b'}^{\text{units on}} \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{uc 3var}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B}_{k_y}, b' = {B}^{\text{uc}}_{a, y, k_y}(b_{k_y})
\\ \sum_{\substack{i \in \mathcal{B}^{\text{su}}_{a, y, {k_y}}\text{: start}(b_{k_y}) - p_{a,y}^{\text{minimum down time}} + 1 \\ \leq \text{start}(i) \leq \text{start}(b_{k_{y}})}}^{b_{k_y}} v_{a, k_y, i}^{\text{shut down}} + e^{\text{shut down before}}_{a,k_y,b_{k_y}} \leq v^{\text{available units}}_{a,y} - v_{a, k_y, b'}^{\text{units on}} \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{uc 3var}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B}_{k_y}, b' = {B}^{\text{uc}}_{a, y, k_y}(b_{k_y})
```

The terms $e^{\text{start up before}}_{a,k_y,b_{k_y}}$ and $e^{\text{shut down before}}_{a,k_y,b_{k_y}}$ count the start-ups and shut-downs before the first block that are still inside the window of $b_{k_y}$, according to the [initial and boundary conditions](@ref uc-initial-conditions). With $T_{k_y}$ timesteps in the representative period:

```math
e^{\text{start up before}}_{a,k_y,b_{k_y}} =
\begin{cases}
\sum_{\substack{i \in \mathcal{B}^{\text{su}}_{a, y, {k_y}}\text{: start}(i) > \text{start}(b_{k_y}), \\ \text{start}(i) \geq \text{start}(b_{k_y}) - p_{a,y}^{\text{minimum up time}} + 1 + T_{k_y}}} v_{a, k_y, i}^{\text{start up}} & \text{if } a \notin \mathcal{A}^{\text{uc init}}_y, \\
p^{\text{init units on}}_{a,y} & \text{if } a \in \mathcal{A}^{\text{uc init}}_y \text{ and } \text{start}(b_{k_y}) \leq p_{a,y}^{\text{minimum up time}} - n^{\text{on}}_{a,y}, \\
0 & \text{otherwise.}
\end{cases}
```

The term $e^{\text{shut down before}}_{a,k_y,b_{k_y}}$ is defined in the same way with $v^{\text{shut down}}$ and $p_{a,y}^{\text{minimum down time}}$, except that the initial term is $v^{\text{available units}}_{a,y} - p^{\text{init units on}}_{a,y}$ if $\text{start}(b_{k_y}) \leq p_{a,y}^{\text{minimum down time}} - n^{\text{off}}_{a,y}$. In that case, the constraint is equivalent to bounding the shut-downs in the window by $p^{\text{init units on}}_{a,y} - v_{a, k_y, b'}^{\text{units on}}$, so the initially-off units stay off. The initial terms are zero when the corresponding duration is missing.

#### [Maximum Up Time Constraint](@id maximum-up-time-constraint)

The maximum up time constraint limits how long a unit can stay on once it has been started: a unit can only be on if it started within the last $p^{\text{maximum up time}}_{a,y}$ hours. It is the constant-bound case of the formulation in [Queyranne and Wolsey (2017)](@ref scientific-refs), and it is only added for the assets in $\mathcal{A}^{\text{uc max up}}_y$, i.e., the assets with a `maximum_up_time` value. The following expression uses hourly timesteps; for other resolutions, see the window conversion in [Three-Variable Unit Commitment with Flexible Time Resolution](@ref).

```math
v_{a, k_y, b'}^{\text{units on}} \leq \sum_{\substack{i \in \mathcal{B}^{\text{su}}_{a, y, {k_y}}\text{: start}(b_{k_y}) - p_{a,y}^{\text{maximum up time}} + 1 \\ \leq \text{start}(i) \leq \text{start}(b_{k_{y}})}} v_{a, k_y, i}^{\text{start up}} + e^{\text{start up before, max}}_{a,k_y,b_{k_y}} \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{uc max up}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B}_{k_y}, b' = {B}^{\text{uc}}_{a, y, k_y}(b_{k_y})
```

The term $e^{\text{start up before, max}}_{a,k_y,b_{k_y}}$ adds start-up history at the representative-period boundary that falls inside this window. With a cyclic boundary condition, it counts start-ups that wrap around from the end of the representative period. With an initial state, it counts the initially-on units when their start-up falls inside the window.

The following notes apply to this constraint:

- The data validation requires $p^{\text{maximum up time}}_{a,y} \geq p^{\text{minimum up time}}_{a,y}$.
- As in the minimum up time constraint, the window is rounded up to whole time blocks. When the blocks are longer than one hour, the effective maximum up time can be longer than $p^{\text{maximum up time}}_{a,y}$.
- Before the first block, the window follows the [initial and boundary conditions](@ref uc-initial-conditions). If $p^{\text{init units on}}_{a,y}$ is defined but $p^{\text{init on duration}}_{a,y}$ is missing, the boundary term treats those units as having started in the first block. If the duration is defined, their start-up time is determined by $n^{\text{on}}_{a,y}$.
- For a single unit with equally spaced periods, constant integer time bounds, and consistent fixed history, the logical, minimum up/down time, and maximum up time constraints describe the convex hull of feasible commitment trajectories. This result covers the isolated temporal commitment constraints, not the full model with output limits, ramping, or investment decisions. The fixed history is given by the initial state; without it, Tulipa uses the cyclic boundary condition, which is not a fixed history. For assets with several units, the constraint applies to aggregate start-ups and units on rather than tracking individual units; no full-model tightness guarantee is implied.

### [Minimum Output Constraints Without Unit Commitment](@id min-output-constraints-without-unit-commitment)

For producer and conversion assets without unit commitment, a minimum output flow can still be enforced using `min_operating_point > 0`. This is useful for modeling assets that have a minimum output requirement but do not need to be turned on or off, such as run-of-river hydro plants or certain types of chemical processes or must-run units.

The formulation applies only to assets with `unit_commitment = 'none'`. It uses the sum of outgoing flows weighted by $p^{\text{capacity coefficient}}_{f,y}$, so output flows that do not contribute to productive capacity (for example, byproduct emissions with coefficient 0) do not tighten the minimum-output requirement.

```math
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{capacity coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \geq p^{\text{min operating point}}_{a,y} \cdot p^{\text{capacity}}_{a} \cdot v^{\text{available units aggregated}}_{a,y} \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{aggregated}} \cap (\mathcal{A}^{\text{p}} \cup \mathcal{A}^{\text{cv}}) \setminus \mathcal{A}^{\text{uc}}_y \;\text{with}\; p^{\text{min operating point}}_{a,y} > 0, \forall k_y \in \mathcal{K}_y, \forall b_{k_y} \in \mathcal{B}_{k_y}
```

```math
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{capacity coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \geq p^{\text{min operating point}}_{a,y} \cdot p^{\text{capacity}}_{a} \cdot \sum_{v \in \mathcal{V} \mid (a,y,v) \in \mathcal{D}^{\text{compact profiles}}} v^{\text{available units compact}}_{a,y,v} \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{compact profiles}} \cap (\mathcal{A}^{\text{p}} \cup \mathcal{A}^{\text{cv}}) \setminus \mathcal{A}^{\text{uc}}_y \;\text{with}\; p^{\text{min operating point}}_{a,y} > 0, \forall k_y \in \mathcal{K}_y, \forall b_{k_y} \in \mathcal{B}_{k_y}
```

### [Ramping Constraints](@id ramp-constraints)

Ramping constraints restrict the rate at which the output flow of a production or conversion asset can change. If the asset is part of the unit commitment set (e.g., $\mathcal{A}^{\text{uc}}_y$), the ramping limits apply to the flow above the minimum output, but if it is not, the ramping limits apply to the total output flow.

Ramping constraints that take into account unit commitment variables are based on the work done by [Damcı-Kurt et. al (2016)](@ref scientific-refs). They apply to all assets in the set $\mathcal{A}^{\text{uc}}_y$.

!!! info "Duration parameter"
    The following constraints are multiplied by $p^{\text{duration}}_{b_{k_y}}$ on the right-hand side to adjust for the duration of the timesteps since the ramp parameters are defined as rates. This assumption is based on the idea that all timesteps are the same in this section, which simplifies the formulation. However, in a flexible temporal resolution context, this may not hold true, and the duration needs to be the minimum duration of all the outgoing flows at the timestep block $b_{k_y}$. For more information, please visit the concept section on flexible time resolution.

#### Maximum Ramp-Up Rate Limit WITH Unit Commitment Method

```math
e^{\text{flow above min}}_{a,k_y,b_{k_y}} - e^{\text{flow above min}}_{a,k_y,b_{k_y}-1} \leq p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot p^{\text{max ramp up}}_{a,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot v^{\text{on}}_{a,k_y,b_{k_y}}  \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \left(\mathcal{A}^{\text{ramp}}_y \cap \mathcal{A}^{\text{uc}}_y \right), \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
```

#### Maximum Ramp-Down Rate Limit WITH Unit Commmitment Method

```math
e^{\text{flow above min}}_{a,k_y,b_{k_y}} - e^{\text{flow above min}}_{a,k_y,b_{k_y}-1} \geq - p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot p^{\text{max ramp down}}_{a,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot v^{\text{on}}_{a,k_y,b_{k_y}-1}  \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \left(\mathcal{A}^{\text{ramp}}_y \cap \mathcal{A}^{\text{uc}}_y \right), \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
```

#### Output Limits During Start-Up and Shut-Down

For clustered unit commitment, the ramp-difference constraints alone do not limit the output of each unit that starts up or shuts down. The following constraints provide that tightening. Define the above-minimum headroom and the effective ramp fractions as

```math
\begin{aligned}
h_{a,y} &= 1 - p^{\text{min operating point}}_{a,y}, \\
r^{\text{up}}_{a,y,b_{k_y}} &= \min\left(p^{\text{max ramp up}}_{a,y} \cdot p^{\text{duration}}_{b_{k_y}}, h_{a,y}\right), \\
r^{\text{down}}_{a,y,b_{k_y}} &= \min\left(p^{\text{max ramp down}}_{a,y} \cdot p^{\text{duration}}_{b_{k_y}}, h_{a,y}\right).
\end{aligned}
```

The minimum prevents the remaining-headroom coefficients from becoming negative when a duration-scaled ramp fraction exceeds the unit's operating range.

```math
\begin{aligned}
e^{\text{flow above min}}_{a,k_y,b_{k_y}}
&\leq p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot
\left(
r^{\text{up}}_{a,y,b_{k_y}} \cdot v^{\text{on}}_{a,k_y,b_{k_y}}
+ \left(h_{a,y} - r^{\text{up}}_{a,y,b_{k_y}}\right) \cdot v^{\text{on}}_{a,k_y,b_{k_y}-1}
\right), \\
e^{\text{flow above min}}_{a,k_y,b_{k_y}-1}
&\leq p^{\text{availability profile}}_{a,y,k_y,b_{k_y}-1} \cdot p^{\text{capacity}}_{a} \cdot
\left(
r^{\text{down}}_{a,y,b_{k_y}} \cdot v^{\text{on}}_{a,k_y,b_{k_y}-1}
+ \left(h_{a,y} - r^{\text{down}}_{a,y,b_{k_y}}\right) \cdot v^{\text{on}}_{a,k_y,b_{k_y}}
\right).
\end{aligned}
```

These constraints apply to every block for assets in $\mathcal{A}^{\text{ramp}}_y \cap \mathcal{A}^{\text{uc}}_y$, for both the `basic` and `3var` methods. Under flexible temporal resolution, $p^{\text{duration}}_{b_{k_y}}$ is the minimum duration of the outgoing flows in the block, as in the ramp-difference constraints above.

#### First block of the ramping constraints WITH Unit Commitment Method

In the first block of each representative period, the previous block $b_{k_y}-1$ of the ramping constraints with unit commitment follows the [initial and boundary conditions](@ref uc-initial-conditions):

- If $a \notin \mathcal{A}^{\text{uc init}}_y$, the previous block is the last block of the representative period (cyclic condition).
- If $a \in \mathcal{A}^{\text{uc init}}_y$, $v^{\text{on}}_{a,k_y,b_{k_y}-1}$ is replaced by $p^{\text{init units on}}_{a,y}$ and $e^{\text{flow above min}}_{a,k_y,b_{k_y}-1}$ by the initial flow above the minimum operating point
  $p^{\text{init output flow}}_{a,y} - p^{\text{capacity}}_{a} \cdot p^{\text{min operating point}}_{a,y} \cdot p^{\text{init units on}}_{a,y}$. For a non-rolling run and the first rolling-horizon window, the availability before the first block is unknown, so the shut-down limit uses $p^{\text{availability profile}}_{a,y,k_y,b_{k_y}-1} = 1$.
- If $a \in \mathcal{A}^{\text{uc init}}_y$ but $p^{\text{init output flow}}_{a,y}$ is missing, only the start-up limit is added in the first block.

For later rolling-horizon windows, the previous block is known. The model carries over its units on, flow above the minimum operating point, and available capacity per unit. This capacity is the mean availability over the previous block multiplied by the unit's capacity. The first-block shut-down limit uses this value instead of assuming full availability. The previous block is the last block kept in the solution before moving the window, not the last block of the longer optimization window.

#### Maximum Ramp-Up Rate Limit WITHOUT Unit Commitment Method

```math
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} v^{\text{flow}}_{f,k_y,b_{k_y}} - \sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} v^{\text{flow}}_{f,k_y,b_{k_y}-1} \leq p^{\text{max ramp up}}_{a,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot v^{\text{available units aggregated}}_{a,y}  \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in  (\mathcal{A}^{\text{aggregated}} \cup \mathcal{A}^{\text{operation}}) \cap\left(\mathcal{A}^{\text{ramp}}_y \setminus \mathcal{A}^{\text{uc basic}}_y \right), \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}} \\
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} v^{\text{flow}}_{f,k_y,b_{k_y}} - \sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} v^{\text{flow}}_{f,k_y,b_{k_y}-1} \leq p^{\text{max ramp up}}_{a,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot  \sum_{v \in \mathcal{V} | (a,y,v) \in \mathcal{D}^{\text{compact profiles}}} p^{\text{availability profile}}_{a,v,k_y,b_{k_y}} \cdot v^{\text{available units compact}}_{a,y,v}  \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in  \mathcal{A}^{\text{compact profiles}} \cap\left(\mathcal{A}^{\text{ramp}}_y \setminus \mathcal{A}^{\text{uc basic}}_y \right), \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
```

#### Maximum Ramp-Down Rate Limit WITHOUT Unit Commitment Method

```math
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} v^{\text{flow}}_{f,k_y,b_{k_y}} - \sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} v^{\text{flow}}_{f,k_y,b_{k_y}-1} \geq - p^{\text{max ramp down}}_{a,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot p^{\text{availability profile}}_{a,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot v^{\text{available units aggregated}}_{a,y}  \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in  (\mathcal{A}^{\text{aggregated}} \cup \mathcal{A}^{\text{operation}}) \cap\left(\mathcal{A}^{\text{ramp}}_y \setminus \mathcal{A}^{\text{uc basic}}_y \right), \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}} \\
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} v^{\text{flow}}_{f,k_y,b_{k_y}} - \sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} v^{\text{flow}}_{f,k_y,b_{k_y}-1} \geq - p^{\text{max ramp down}}_{a,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot p^{\text{capacity}}_{a} \cdot  \sum_{v \in \mathcal{V} | (a,y,v) \in \mathcal{D}^{\text{compact profiles}}} p^{\text{availability profile}}_{a,v,k_y,b_{k_y}} \cdot v^{\text{available units compact}}_{a,y,v}  \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in  \mathcal{A}^{\text{compact profiles}} \cap\left(\mathcal{A}^{\text{ramp}}_y \setminus \mathcal{A}^{\text{uc basic}}_y \right), \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
```

### [DC Power Flow Constraints](@id dc-opf-constraints)

For a flow $f$ connecting assets $a^{\text{from}}$ and $a^{\text{to}}$, which belongs to the set $\mathcal{F}^{\text{dc-opf}}_y$, the power flow constraints utilize the following equations:

```math
\begin{aligned}
v^{\text{flow}}_{f,k_y,b_{k_y}} = \frac{p^{\text{power system base}}}{p^{\text{reactance}}_{f,y}} \cdot (v^{\text{angle}}_{a^{\text{from}},k_y,b_{k_y}} - v^{\text{angle}}_{a^{\text{to}},k_y,b_{k_y}}) \quad \forall y \in \mathcal{Y}, \forall f(a^{\text{from}},a^{\text{to}}) \in \mathcal{F}^{\text{dc-opf}}_y, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

### Constraints for Energy Consumer Assets

#### Balance Constraint for Consumers

The balance constraint sense depends on the method selected in the asset file's parameter [`consumer_balance_sense`](@ref table-schemas). The default value is $=$, but the user can choose $\geq$ as an option.

```math
\begin{aligned}
\sum_{f \in \mathcal{F}^{\text{in}}_{a,y}} v^{\text{flow}}_{f,k_y,b_{k_y}} - \sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} v^{\text{flow}}_{f,k_y,b_{k_y}} \left\{\begin{array}{l} = \\ \geq \end{array}\right\} p^{\text{demand profile}}_{a,k_y,b_{k_y}} \cdot p^{\text{peak demand}}_{a,y} \quad \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{c}}, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

#### [Demand Response (Shifting with Recovery)](@id demand-response-formulation)

Consumer assets can optionally participate in demand response by setting the asset parameter [`demand_response_method`](@ref table-schemas) to `simple` (the default is `none`). This lets the consumer shift its demand across time while recovering the shifted energy within fixed recovery windows, so that total energy consumption over each window is preserved.

Let $\mathcal{A}^{\text{dr}} \subseteq \mathcal{A}^{\text{c}}$ be the set of demand-response-enabled consumer assets. For each such asset we introduce two non-negative deviation variables per time block: the upward deviation $v^{\text{dr+}}_{a,k_y,b_{k_y}} \geq 0$ (extra demand) and the downward deviation $v^{\text{dr-}}_{a,k_y,b_{k_y}} \geq 0$ (reduced demand). The baseline demand is $p^{\text{demand}}_{a,k_y,b_{k_y}} = p^{\text{demand profile}}_{a,k_y,b_{k_y}} \cdot p^{\text{peak demand}}_{a,y}$.

The consumer balance is modified to include the net deviation:

```math
\begin{aligned}
\sum_{f \in \mathcal{F}^{\text{in}}_{a,y}} v^{\text{flow}}_{f,k_y,b_{k_y}} - \sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} v^{\text{flow}}_{f,k_y,b_{k_y}} \left\{\begin{array}{l} = \\ \geq \end{array}\right\} p^{\text{demand}}_{a,k_y,b_{k_y}} + v^{\text{dr+}}_{a,k_y,b_{k_y}} - v^{\text{dr-}}_{a,k_y,b_{k_y}} \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{dr}}, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

Each instantaneous deviation is capped to a fraction $p^{\text{dr max shift}}_{a,y} \in [0,1]$ (parameter [`dr_max_shift_fraction`](@ref table-schemas)) of the baseline demand:

```math
\begin{aligned}
v^{\text{dr+}}_{a,k_y,b_{k_y}} \leq p^{\text{dr max shift}}_{a,y} \cdot p^{\text{demand}}_{a,k_y,b_{k_y}}, \qquad
v^{\text{dr-}}_{a,k_y,b_{k_y}} \leq p^{\text{dr max shift}}_{a,y} \cdot p^{\text{demand}}_{a,k_y,b_{k_y}} \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{dr}}, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

The recovery windows partition the ordered time blocks of each representative period into consecutive, non-overlapping groups of $p^{\text{dr window blocks}}_{a,y}$ blocks (parameter [`dr_window_blocks`](@ref table-schemas)); when the number of blocks is not an exact multiple, the final window contains only the remaining blocks. It is not merged into the preceding window, because that would allow a window longer than the user-specified block count. Recovery is enforced separately within each representative period, with no carry-over between representative periods. Let $\mathcal{W}_{a,y,k_y}$ denote the set of windows and $w$ a window (a set of time blocks). Within each window, the net shifted energy must be zero:

```math
\begin{aligned}
\sum_{b_{k_y} \in w} \left( v^{\text{dr+}}_{a,k_y,b_{k_y}} - v^{\text{dr-}}_{a,k_y,b_{k_y}} \right) \cdot p^{\text{duration}}_{b_{k_y}} = 0 \quad \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{dr}}, \forall k_y \in \mathcal{K}_y, \forall w \in \mathcal{W}_{a,y,k_y}
\end{aligned}
```

An optional shifting cost $p^{\text{dr shifting cost}}_{a,y}$ (parameter [`dr_shifting_cost`](@ref table-schemas)) is charged per unit of upward shifted demand in the [objective function](@ref math-objective-function). Since the recovery equality balances the total upward and downward shifted volumes, this cost represents the economics of providing the shift-and-recovery service, even though its mathematical term is applied to upward deviations.

For `demand_response_method = 'saturation'`, a normalized state tracks cumulative net shifting inside each recovery window. Let $V^0_{a,k_y,w}$ be the baseline demand volume in window $w$:

```math
V^0_{a,k_y,w} = \sum_{b_{k_y} \in w} p^{\text{demand}}_{a,k_y,b_{k_y}} \, p^{\text{duration}}_{b_{k_y}}
```

The state starts at zero at the beginning of each window and evolves as follows, where $b^{-}$ is the preceding block in the same window:

```math
s^{\text{dr}}_{a,k_y,b_{k_y}} = s^{\text{dr}}_{a,k_y,b^{-}} + \frac{\left(v^{\text{dr+}}_{a,k_y,b_{k_y}} - v^{\text{dr-}}_{a,k_y,b_{k_y}}\right) p^{\text{duration}}_{b_{k_y}}}{V^0_{a,k_y,w}},
\qquad
-p^{\text{dr saturation down}}_{a,y} \leq s^{\text{dr}}_{a,k_y,b_{k_y}} \leq p^{\text{dr saturation up}}_{a,y}
```

The parameters [`dr_saturation_up_fraction`](@ref table-schemas) and [`dr_saturation_down_fraction`](@ref table-schemas) independently bound the positive and negative normalized cumulative net-shift state. Both are required in saturation mode, and each must lie in $[0,\frac{1}{2}p^{\text{dr max shift}}_{a,y}]$. An upward cap of zero disallows a positive state; a downward cap of zero disallows a negative state. Setting both to zero pins the state at zero at every block boundary.

The half-fraction ceiling follows from the per-block shift limit and the window recovery equality. At any boundary, let $V^-_{a,k_y,w,b}$ be the baseline energy in the blocks before the boundary, and $V^+_{a,k_y,w,b}$ the baseline energy in the remaining blocks. Their sum is the window baseline volume $V^0_{a,k_y,w}$. Since each block's net deviation is bounded by $p^{\text{dr max shift}}_{a,y}$ times its baseline energy, and all shifted energy must be recovered by the end of the window, the magnitude of the cumulative state satisfies:

```math
\left|s^{\text{dr}}_{a,k_y,b}\right| \leq p^{\text{dr max shift}}_{a,y} \frac{\min\left(V^-_{a,k_y,w,b},V^+_{a,k_y,w,b}\right)}{V^0_{a,k_y,w}} \leq \frac{1}{2}p^{\text{dr max shift}}_{a,y}
```

This applies separately to either direction and does not assume equal block lengths: $V^-$ and $V^+$ sum each block's baseline power times its duration. For example, with a flat baseline and a 14-hour window made of 5-hour and 9-hour blocks, the largest state magnitude at the boundary is $p^{\text{dr max shift}}_{a,y}\cdot 5/14$, which is less than the general half-fraction ceiling. Thus, a cap at or below half the per-block limit is not guaranteed to bind for every profile or partition; a smaller cap may still be redundant for a particular window.

The existing window recovery equality returns the state to zero at the window end; no saturation state carries across windows or representative-period boundaries. If $V^0_{a,k_y,w}=0$, the per-block deviation bounds already force both DR deviations to zero, and the saturation state is fixed at zero.

#### Time Representation and Recovery Windows

Demand response operates inside representative periods. To interpret its time settings, distinguish the underlying model timesteps, the DR time blocks used by the consumer balance, and the recovery windows formed from those blocks.

- `rep_periods_data.num_timesteps` is the number of ordered timestep positions in a representative period. `rep_periods_data.resolution` gives the physical duration of each timestep, such as 1 hour or 3 hours.
- Asset and flow partitions determine how many consecutive timesteps each model variable represents. A block such as `1:3` is one variable representing timesteps 1 through 3; it is not three separate hourly variables.
- DR increase and decrease variables use the resolution of the consumer balance. That balance is constructed at the highest resolution among its relevant incoming and outgoing flows, so DR follows the resulting consumer-balance blocks rather than using a separate timestep grid. Different flow partitions need not have identical boundaries.
- `dr_window_blocks` groups a count of consecutive DR blocks into each recovery window. It does not specify hours or a number of raw timesteps. The physical duration of a window therefore depends on the timestep resolution and the sizes of its DR blocks.

Within a DR block, the increase or decrease is a block-level power deviation. Its limit is the configured fraction of the block's baseline demand power, calculated from the demand profile averaged over that block. For recovery and saturation, the deviation is converted to shifted energy by multiplying by the block duration. The model uses the number of underlying timesteps for this weighting; the physical timestep duration is constant within a representative period and cancels in the recovery equality and in the normalized saturation state.

The following examples use a 100 MW baseline and `dr_max_shift_fraction = 0.2`, so a DR block can increase or decrease demand by at most 20 MW. They illustrate how the same `dr_window_blocks` value can describe different elapsed times.

| Time setup                                                   | DR blocks                            | `dr_window_blocks` | Windows                                   |
| ------------------------------------------------------------ | ------------------------------------ | -----------------: | ----------------------------------------- |
| 6 hourly timesteps, one per block                            | `1:1`, `2:2`, ..., `6:6`             |                  3 | `1:3` and `4:6` (3 hours each)            |
| 4 timesteps of 3 hours each, one per block                   | `1:1`, `2:2`, `3:3`, `4:4`           |                  2 | `1:2` and `3:4` (6 hours each)            |
| Hourly; flow partitions `1:2;3:6` and `1:3;4:6`              | `1:2`, `3:3`, `4:6`                  |                  2 | `1:2` + `3:3` (3 hours); `4:6` alone      |

In the third example, if baseline demand is 100 MW throughout the first window, a 10 MW increase in block `1:2` shifts 20 MWh, while a 20 MW decrease in block `3:3` recovers 20 MWh. The unequal block durations matter: the recovery equation weights each block by its number of underlying timesteps. With saturation enabled, the first block moves the state by $20/300 \approx 0.067$, because the full 3-hour window contains 300 MWh of baseline demand. An upward saturation cap of 0.05 would therefore restrict that 10 MW increase, even though it satisfies the per-block 20% limit.

Windows are built separately for each asset, milestone year, and representative period. For example, with five DR blocks per representative period and `dr_window_blocks = 2`, each representative period has windows covering blocks 1-2, 3-4, and 5. The final one-block window is not merged into the preceding window; because it must recover within itself, it cannot have a nonzero net shift. This is an important consequence when choosing a window size. A shift at the end of one representative period cannot be recovered in the next representative period, even if the periods are adjacent in a scenario's chronology.

The same rule applies when there are multiple representative periods, stochastic scenarios, or milestone years:

- Recovery never crosses representative-period boundaries. The model has no DR state that carries between representative periods or across years.
- DR variables are indexed by asset, milestone year, representative period, and DR block, not by scenario. Representative periods shared by multiple scenarios therefore share the same DR decisions. Scenario-specific representative-period mappings can have separate decisions by representative period, but there is no separate scenario-indexed DR decision for a shared period.
- DR parameters are specified per asset and milestone year. Each year's DR variables and recovery windows are formed separately.
- Inter-period/timeframe partitions do not define DR windows. DR windows are formed only from the ordered within-representative-period blocks.
- Demand response is not supported in rolling-horizon runs; the rolling-horizon entry point rejects input with any enabled DR method.

The implementation includes safeguards for these rules: the DR variables are created from the consumer-balance time grid; recovery and saturation constraints check that the corresponding increase/decrease indices exist; duration weights are used for energy balance; windows are grouped independently by asset, year, and representative period; and input validation checks the DR parameter ranges and saturation requirements. Tests cover multi-timestep blocks, unequal block lengths, final partial windows, multiple representative periods, zero baseline demand, and rolling-horizon rejection. These checks cover the supported cases described here, but `dr_window_blocks` remains a block-count setting: it cannot request a fixed number of hours when block durations differ.

### Constraints for Energy Storage Assets

There are two types of constraints for energy storage assets: rep-period and inter-period. Rep-period constraints impose limits inside a representative period, while inter-period constraints combine information from several representative periods (e.g., to model seasonal storage). For more information on this topic, refer to the [concepts section](@ref storage-modeling) or [Tejada-Arango et al. (2018)](@ref scientific-refs) and [Tejada-Arango et al. (2019)](@ref scientific-refs).

In addition, we define the following expression to determine the energy investment limit of the storage assets. This expression takes two different forms depending on whether the storage asset belongs to the set $\mathcal{A}^{\text{se}}$ or not.

- Investment energy method:

```math
e^{\text{available energy inv limit}}_{a,y} = p^{\text{capacity storage energy}}_a \cdot v^{\text{available energy units}}_{a,y} \quad \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{i}} \cap \mathcal{A}^{\text{se}}_y
```

- Fixed energy-to-power ratio method:

```math
e^{\text{available energy inv limit}}_{a,y} = p^{\text{capacity storage energy}}_a \cdot p^{\text{initial storage units}}_{a,y} \quad \forall y \in \mathcal{Y}, \forall a \in (\mathcal{A}^{\text{s}} \setminus \mathcal{A}^{\text{se}}_y)
```

```math
\begin{aligned}
e^{\text{available energy inv limit}}_{a,y}
& = p^{\text{capacity storage energy}}_a \cdot p^{\text{initial storage units}}_{a,y} \\
& + p^{\text{energy to power ratio}}_{a,y} \cdot p^{\text{capacity}}_a \cdot v^{\text{available units}}_{a,y} \quad \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{i}} \cap (\mathcal{A}^{\text{s}} \setminus \mathcal{A}^{\text{se}}_y)
\end{aligned}
```

#### [Rep-period Constraint for Storage Balance](@id rep-period-storage-balance)

```math
\begin{aligned}
v^{\text{rep-period-storage}}_{a,k_y,b_{k_y}} = & \; \left(1 - p^{\text{storage loss from stored energy}}_{a, y}\right)^{p^{\text{duration}}_{b_{k_y}}} \cdot  v^{\text{rep-period-storage}}_{a,k_y,b_{k_y}-1}  \\
& + p^{\text{inflows}}_{a,k_y,b_{k_y}} + p^{\text{charging eff}}_{a,y} \cdot \sum_{f \in \mathcal{F}^{\text{in}}_{a,y}} p^{\text{storage coefficient}}_{f,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \\
& - \frac{1}{p^{\text{discharging eff}}_{a,y}} \cdot \sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{storage coefficient}}_{f,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{s}} \setminus \mathcal{A}^{\text{ss}}, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

#### Rep-period Constraint for Maximum Storage Level Limit

```math
v^{\text{rep-period-storage}}_{a,k_y,b_{k_y}} \leq p^{\text{max rep-period-storage level}}_{a,k_y,b_{k_y}} \cdot e^{\text{available energy inv limit}}_{a,y} \quad \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{s}} \setminus \mathcal{A}^{\text{ss}}, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
```

#### Rep-period Constraint for Minimum Storage Level Limit

```math
v^{\text{rep-period-storage}}_{a,k_y,b_{k_y}} \geq p^{\text{min rep-period-storage level}}_{a,k_y,b_{k_y}} \cdot e^{\text{available energy inv limit}}_{a,y} \quad \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{s}} \setminus \mathcal{A}^{\text{ss}}, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
```

#### Rep-period Cycling Constraint

The cycling constraint for the rep-period constraints links the first timestep block ($b^{\text{first}}_{k_y}$) and the last one ($b^{\text{last}}_{k_y}$) in each representative period. The parameter $p^{\text{init storage level}}_{a,y}$ determines the considered equations in the model for this constraint:

- If parameter $p^{\text{init storage level}}_{a,y}$ is not defined, the rep-period-storage level of the last timestep block ($b^{\text{last}}_{k_y}$) is used as the initial value for the first timestep block in the [rep-period constraint for the storage balance](@ref rep-period-storage-balance).

```math
\begin{aligned}
v^{\text{rep-period-storage}}_{a,k_y,b^{\text{first}}_{k_y}} = & \; v^{\text{rep-period-storage}}_{a,k_y,b^{\text{last}}_{k_y}} \\
& + p^{\text{inflows}}_{a,k_y,b^{\text{first}}_{k_y}} + p^{\text{charging eff}}_{a,y} \cdot \sum_{f \in \mathcal{F}^{\text{in}}_{a,y}} p^{\text{storage coefficient}}_{f,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot v^{\text{flow}}_{f,k_y,b^{\text{first}}_{k_y}} \\
& - \frac{1}{p^{\text{discharging eff}}_{a,y}} \cdot \sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{storage coefficient}}_{f,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot v^{\text{flow}}_{f,k_y,b^{\text{first}}_{k_y}} \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{s}} \setminus \mathcal{A}^{\text{ss}}, \forall k_y \in \mathcal{K}_y
\end{aligned}
```

- If parameter $p^{\text{init storage level}}_{a,y}$ is defined, its product with the available storage-energy capacity is used as the initial value for the first timestep block in the [rep-period constraint for the storage balance](@ref rep-period-storage-balance). In addition, the rep-period-storage level of the last timestep block ($b^{\text{last}}_{k_y}$) in each representative period must be greater than this initial energy.

```math
\begin{aligned}
v^{\text{rep-period-storage}}_{a,k_y,b^{\text{first}}_{k_y}} = & \; p^{\text{init storage level}}_{a,y} \cdot e^{\text{available energy inv limit}}_{a,y} \\
& + p^{\text{inflows}}_{a,k_y,b^{\text{first}}_{k_y}} + p^{\text{charging eff}}_{a,y} \cdot \sum_{f \in \mathcal{F}^{\text{in}}_{a,y}} p^{\text{storage coefficient}}_{f,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot v^{\text{flow}}_{f,k_y,b^{\text{first}}_{k_y}} \\
& - \frac{1}{p^{\text{discharging eff}}_{a,y}} \cdot \sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{storage coefficient}}_{f,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot v^{\text{flow}}_{f,k_y,b^{\text{first}}_{k_y}} \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{s}} \setminus \mathcal{A}^{\text{ss}}, \forall k_y \in \mathcal{K}_y
\end{aligned}
```

```math
v^{\text{rep-period-storage}}_{a,k_y,b^{\text{last}}_{k_y}} \geq p^{\text{init storage level}}_{a,y} \cdot e^{\text{available energy inv limit}}_{a,y} \quad
\\ \\ \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{s}} \setminus \mathcal{A}^{\text{ss}}, \forall k_y \in \mathcal{K}_y
```

#### [Accumulated Intra-period Constraint for Storage Balance](@id accumulated-intra-period-storage-balance)

This constraint defines the accumulated intra-period storage level for seasonal storage assets ($a \in \mathcal{A}^{\text{ss}}_y$). It tracks the cumulative effect of charging, discharging, and inflows within a representative period up to each timestep block. The last timestep block's value ($b^{\text{last}}_{k_y}$) is then used in the [inter-period constraint for the storage balance](@ref inter-period-storage-balance) to account for the net energy exchanged during each representative period.

- If the timestep block is the first one ($b^{\text{first}}_{k_y}$):

```math
\begin{aligned}
v^{\text{accumulated intra-period-storage}}_{a,y,k_y,b^{\text{first}}_{k_y}} = & \; p^{\text{inflows}}_{a,k_y,b^{\text{first}}_{k_y}} \\
& + p^{\text{charging eff}}_{a,y} \cdot \sum_{f \in \mathcal{F}^{\text{in}}_{a,y}} p^{\text{storage coefficient}}_{f,y} \cdot p^{\text{duration}}_{b^{\text{first}}_{k_y}} \cdot v^{\text{flow}}_{f,k_y,b^{\text{first}}_{k_y}} \\
& - \frac{1}{p^{\text{discharging eff}}_{a,y}} \cdot \sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{storage coefficient}}_{f,y} \cdot p^{\text{duration}}_{b^{\text{first}}_{k_y}} \cdot v^{\text{flow}}_{f,k_y,b^{\text{first}}_{k_y}}
\\ \\ & \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{ss}}_y, \forall k_y \in \mathcal{K}_y
\end{aligned}
```

- For all other timestep blocks:

```math
\begin{aligned}
v^{\text{accumulated intra-period-storage}}_{a,y,k_y,b_{k_y}} = & \left(1 - p^{\text{storage loss from stored energy}}_{a,y}\right)^{p^{\text{duration}}_{b_{k_y}}} \cdot v^{\text{accumulated intra-period-storage}}_{a,y,k_y,b_{k_y}-1} \\
& + p^{\text{inflows}}_{a,k_y,b_{k_y}} \\
& + p^{\text{charging eff}}_{a,y} \cdot \sum_{f \in \mathcal{F}^{\text{in}}_{a,y}} p^{\text{storage coefficient}}_{f,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \\
& - \frac{1}{p^{\text{discharging eff}}_{a,y}} \cdot \sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{storage coefficient}}_{f,y} \cdot p^{\text{duration}}_{b_{k_y}} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}}
\\ \\ & \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{ss}}_y, \forall k_y \in \mathcal{K}_y, \forall b_{k_y} \in \mathcal{B}_{k_y} \setminus \{b^{\text{first}}_{k_y}\}
\end{aligned}
```

#### [Inter-period Constraint for Storage Balance](@id inter-period-storage-balance)

This constraint allows us to consider the storage seasonality throughout the model's timeframe (e.g., a year) and stochastic scenario. The parameter $p^{\text{map}}_{s,p_y,k_y}$ determines how much of the representative period $k_y$ is in the period $p_y$, and stochastic scenario $s$. Researchers and practitioners often use clustering techniques to determine this parameter. For _TulipaEnergyModel.jl_, we recommend using [_TulipaClustering.jl_](https://github.com/TulipaEnergy/TulipaClustering.jl) to compute the clusters for the representative periods and their map.

For the sake of simplicity, we show the constraint assuming the inter-period-storage level between two consecutive periods $p_y$ with duration $p^{\text{duration}}_{p_y}$; however, _TulipaEnergyModel.jl_ can handle more flexible period block definition through the timeframe definition in the model using the information in the timeframe partitions file, see [schemas](@ref table-schemas).

The inter-period storage balance uses $v^{\text{accumulated intra-period-storage}}_{a,y,k_y,b^{\text{last}}_{k_y}}$, i.e., the accumulated intra-period storage level at the last timestep block of representative period $k_y$ (see the [accumulated intra-period constraint](@ref accumulated-intra-period-storage-balance)), weighted by the mapping parameter $p^{\text{map}}_{s,p_y,k_y}$:

```math
\begin{aligned}
v^{\text{inter-period-storage}}_{a,s,p_y} = & \left(1 - p^{\text{storage loss from stored energy}}_{a, y}\right)^{p^{\text{duration}}_{y}}
 \cdot v^{\text{inter-period-storage}}_{a,s,p_y-1} \\
& + \sum_{k_y \in \mathcal{K}_y} p^{\text{map}}_{s,p_y,k_y} \cdot v^{\text{accumulated intra-period-storage}}_{a,y,k_y,b^{\text{last}}_{k_y}}
\\ \\ & \forall s \in \mathcal{S}, y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{ss}}_y, \forall p_y \in \mathcal{P}_y
\end{aligned}
```

#### Inter-period Constraint for Maximum Storage Level Limit

```math
v^{\text{inter-period-storage}}_{a,s,p_y} \leq p^{\text{max inter-period-storage level}}_{a,s,p_y} \cdot e^{\text{available energy inv limit}}_{a,y} \quad \forall s \in \mathcal{S}, y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{ss}}, \forall p_y \in \mathcal{P}_y
```

#### Inter-period Constraint for Minimum Storage Level Limit

```math
v^{\text{inter-period-storage}}_{a,s,p_y} \geq p^{\text{min inter-period-storage level}}_{a,s,p_y} \cdot e^{\text{available energy inv limit}}_{a,y} \quad \forall s \in \mathcal{S}, y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{ss}}, \forall p_y \in \mathcal{P}_y
```

The two constraints above are selected with
`inter_period_storage_level_bounds = inter_period_only`. For a timeframe block,
Tulipa uses the mean minimum and maximum profiles. A zero or missing minimum
profile does not create a constraint because
$v^{\text{inter-period-storage}}$ is already nonnegative. Selecting `none`
omits both constraints.

#### [Inter- and Intra-representative-period Storage Bounds](@id conservative-storage-level-bounds)

The `inter_and_intra_rep_period` option implements equations to prevent the accumulated storage trajectory within a
representative period from violating a limit even when the inter-period level at
the end of the period is feasible.

Let $v^{\text{max increase}}_{a,y,k_y}$ and
$v^{\text{max decrease}}_{a,y,k_y}$ be nonnegative envelope variables. The following equation bounds every accumulated-change checkpoint:

```math
-v^{\text{max decrease}}_{a,y,k_y}
\leq v^{\text{accumulated intra-period-storage}}_{a,y,k_y,b_{k_y}}
\leq v^{\text{max increase}}_{a,y,k_y}
```

For a timeframe block $B$, define
$\Omega_{s,B,k_y} = \sum_{p_y \in B} p^{\text{map}}_{s,p_y,k_y}$,
$D_B = \sum_{p_y \in B} p^{\text{duration}}_{p_y}$, and let
$p^{\max}_{a,s,B}$ be the minimum maximum-level profile over the block. For a
non-first block, the conservative upper bound is:

```math
\left(1-p^{\text{storage loss from stored energy}}_{a,y}\right)
v^{\text{inter-period-storage}}_{a,s,B-1}
+ \sum_{k_y \in \mathcal{K}_y} \Omega_{s,B,k_y}
v^{\text{max increase}}_{a,y,k_y}
\leq p^{\max}_{a,s,B} e^{\text{available energy inv limit}}_{a,y}
```

For the first block, $v^{\text{start}}_{a,s,y}$ is the last inter-period level
for cyclic storage, or
$p^{\text{init storage level}}_{a,y}e^{\text{available energy inv limit}}_{a,y}$
when an explicit initial level is defined:

```math
\left(1-p^{\text{storage loss from stored energy}}_{a,y}\right)
v^{\text{start}}_{a,s,y}
+ \sum_{k_y \in \mathcal{K}_y} \Omega_{s,B^{\text{first}},k_y}
v^{\text{max increase}}_{a,y,k_y}
\leq p^{\max}_{a,s,B^{\text{first}}} e^{\text{available energy inv limit}}_{a,y}
```

Let $p^{\min}_{a,s,B}$ be the maximum minimum-level profile over the block. The
corresponding lower bounds use the full block duration:

```math
\left(1-p^{\text{storage loss from stored energy}}_{a,y}\right)^{D_B}
v^{\text{inter-period-storage}}_{a,s,B-1}
- \sum_{k_y \in \mathcal{K}_y} \Omega_{s,B,k_y}
v^{\text{max decrease}}_{a,y,k_y}
\geq p^{\min}_{a,s,B} e^{\text{available energy inv limit}}_{a,y}
```

```math
\left(1-p^{\text{storage loss from stored energy}}_{a,y}\right)^{D_{B^{\text{first}}}}
v^{\text{start}}_{a,s,y}
- \sum_{k_y \in \mathcal{K}_y} \Omega_{s,B^{\text{first}},k_y}
v^{\text{max decrease}}_{a,y,k_y}
\geq p^{\min}_{a,s,B^{\text{first}}} e^{\text{available energy inv limit}}_{a,y}
```

Unlike the simple lower bound, equations in this section remain necessary when the
minimum profile is zero because the decrease envelope can make their left-hand
side negative. The conservative option therefore retains these rows.

#### Inter-period Cycling Constraint

The cycling constraint for the inter-period constraints links the first-period block ($p^{\text{first}}_y$) and the last one ($p^{\text{last}}_y$) in the timeframe. The parameter $p^{\text{init storage level}}_{a,y}$ determines the considered equations in the model for this constraint:

- If parameter $p^{\text{init storage level}}_{a,y}$ is not defined, the inter-period-storage level of the last period block ($p^{\text{last}}_y$) is used as the initial value for the first-period block in the [inter-period constraint for the storage balance](@ref inter-period-storage-balance).

```math
\begin{aligned}
v^{\text{inter-period-storage}}_{a,s,p^{\text{first}}_y} = & \left(1 - p^{\text{storage loss from stored energy}}_{a, y}\right)^{p^{\text{duration}}_{y}} \cdot v^{\text{inter-period-storage}}_{a,s,p^{\text{last}}_y} \\
& + \sum_{k_y \in \mathcal{K}_y} p^{\text{map}}_{s,p^{\text{first}}_y,k_y} \cdot v^{\text{accumulated intra-period-storage}}_{a,y,k_y,b^{\text{last}}_{k_y}}
\\ \\ & s \in \mathcal{S}, \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{ss}}_y
\end{aligned}
```

- If parameter $p^{\text{init storage level}}_{a,y}$ is defined, its product with the available storage-energy capacity is used as the initial value for the first-period block in the [inter-period constraint for the storage balance](@ref inter-period-storage-balance). In addition, the inter-period-storage level of the last period block ($p^{\text{last}}_y$) in the timeframe must be greater than this initial energy.

```math
\begin{aligned}
v^{\text{inter-period-storage}}_{a,s,p^{\text{first}}_y} = & \left(1 - p^{\text{storage loss from stored energy}}_{a, y}\right)^{p^{\text{duration}}_{y}} \cdot p^{\text{init storage level}}_{a,y} \cdot e^{\text{available energy inv limit}}_{a,y} \\
& + \sum_{k_y \in \mathcal{K}_y} p^{\text{map}}_{s,p^{\text{first}}_y,k_y} \cdot v^{\text{accumulated intra-period-storage}}_{a,y,k_y,b^{\text{last}}_{k_y}}
\\ \\ & s \in \mathcal{S}, \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{ss}}_y
\end{aligned}
```

```math
v^{\text{inter-period-storage}}_{a,s,p^{\text{last}}_y} \geq p^{\text{init storage level}}_{a,y} \cdot e^{\text{available energy inv limit}}_{a,y} \quad
\\ \\ s \in \mathcal{S}, \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{ss}}_y
```

### Constraints for Energy Conversion Assets

#### [Balance Constraint for Conversion Assets](@id conversion-balance-constraints)

```math
\begin{aligned}
p^{\text{conversion efficiency}}_{a,y} \cdot & \sum_{f \in \mathcal{F}^{\text{in}}_{a,y}} p^{\text{conversion coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} =  \\
& \sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} p^{\text{conversion coefficient}}_{f,y} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \\
& \quad \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{cv}}, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

### [Constraints for Flows Relationships](@id flows-relationships-constraints)

For each relationship $x$, two flows are related to each other using the following constraint. The first flow is defined in the set $\mathcal{F}^{\text{1}}_{x,y}$ and the second flow in the relationship is defined in set $\mathcal{F}^{\text{2}}_{x,y}$. Notice, the same pair of flows can be defined in several relationships in the set $\mathcal{X}$. In other words, two flows can have more than one flow relationship constraint. These constraints can be used to model Combined Heat and Power (CHP) operation constraints, CO2 emissions, or any other linear constraint that involves two flows in the model.

```math
\begin{aligned}
\sum_{f \in \mathcal{F}^{\text{1}}_{x,y}} v^{\text{flow}}_{f,k_y,b_{k_y}} \left\{\begin{array}{l} = \\ \geq \\ \leq \end{array}\right\}  p^{\text{constant}}_{x,y}  + p^{\text{ratio}}_{x,y} \cdot \sum_{f \in \mathcal{F}^{\text{2}}_{x,y}} v^{\text{flow}}_{f,k_y,b_{k_y}}
\quad \forall y \in \mathcal{Y}, \forall x \in \mathcal{X}, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

### Constraints for Transport Assets

#### Maximum Transport Flow Limit

```math
\begin{aligned}
v^{\text{flow}}_{f,k_y,b_{k_y}} \leq p^{\text{availability profile}}_{f,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{f} \cdot v^{\text{available export units}}_{f,y}  \quad \forall y \in \mathcal{Y}, \forall f \in \mathcal{F}^{\text{t}}, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

#### Minimum Transport Flow Limit

```math
\begin{aligned}
v^{\text{flow}}_{f,k_y,b_{k_y}} \geq - p^{\text{availability profile}}_{f,y,k_y,b_{k_y}} \cdot p^{\text{capacity}}_{f} \cdot v^{\text{available import units}}_{f,y}  \quad \forall y \in \mathcal{Y}, \forall f \in \mathcal{F}^{\text{t}}, \forall k_y \in \mathcal{K}_y,\forall b_{k_y} \in \mathcal{B_{k_y}}
\end{aligned}
```

### Constraints for Investments

#### Investment Limits for Assets

```math
\frac{p^{\text{min inv limit}}_{a,y}}{p^{\text{capacity}}_{a}} \leq v^{\text{inv}}_{a,y} \leq \frac{p^{\text{max inv limit}}_{a,y}}{p^{\text{capacity}}_{a}} \quad \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{i}}_y
```

`investment_min_limit` defaults to zero. The upper inequality is included only when `investment_max_limit` is defined.

#### Storage-Energy Investment Limits for Assets

```math
\frac{p^{\text{min inv limit energy}}_{a,y}}{p^{\text{capacity storage energy}}_{a}} \leq v^{\text{inv energy}}_{a,y} \leq \frac{p^{\text{max inv limit energy}}_{a,y}}{p^{\text{capacity storage energy}}_{a}} \quad \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{i}}_y \cap \mathcal{A}^{\text{se}}_y
```

`investment_min_limit_storage_energy` defaults to zero. The upper inequality is included only when `investment_max_limit_storage_energy` is defined.

#### Investment Limits for Flows

```math
\frac{p^{\text{min inv limit}}_{f,y}}{p^{\text{capacity}}_{f}} \leq v^{\text{inv}}_{f,y} \leq \frac{p^{\text{max inv limit}}_{f,y}}{p^{\text{capacity}}_{f}} \quad \forall y \in \mathcal{Y}, \forall f \in \mathcal{F}^{\text{ti}}_y
```

`investment_min_limit` defaults to zero. The upper inequality is included only when `investment_max_limit` is defined.

For integer investment variables, the lower bound uses the ceiling of the minimum divided by capacity and the upper bound uses the floor of the maximum divided by capacity. Input validation rejects a range that contains no integer number of units.

#### Asset Available-Unit Limits

```math
p^{\text{min available units}}_{a,y} \leq v^{\text{available units}}_{a,y} \leq p^{\text{max available units}}_{a,y} \quad \forall a \in \mathcal{A}, \forall y \in \mathcal{Y}
```

Each inequality is included only when its corresponding `asset_milestone` field is defined. The available-unit expression uses initial units, active investments, and decommissions; for compact assets it sums all active vintages. These limits apply to assets only.

### [Inter-period Energy Constraints](@id inter-period-energy-constraints)

These constraints allow us to consider a maximum or minimum energy limit for an asset throughout the model's timeframe (e.g., a year). It uses the same principle explained in the [inter-period constraint for storage balance](@ref inter-period-storage-balance) and in the [Storage Modeling](@ref storage-modeling) section.

#### Maximum Outgoing Energy During the Timeframe

```math
\begin{aligned}
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} \sum_{k_y \in \mathcal{K}_y} p^{\text{map}}_{s,p_y,k_y} \sum_{b_{k_y} \in \mathcal{B_{k_y}}} p^{\text{duration}}_{b_k} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \leq  p^{\text{max inter-period-storage profile}}_{a,p_y} \cdot p^{\text{max energy}}_{a,y}
\\ \\ & s \in \mathcal{S}, \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{max e}}, \forall p_y \in \mathcal{P}_y
\end{aligned}
```

#### Minimum Outgoing Energy During the Timeframe

```math
\begin{aligned}
\sum_{f \in \mathcal{F}^{\text{out}}_{a,y}} \sum_{k_y \in \mathcal{K}_y} p^{\text{map}}_{s,p_y,k_y} \sum_{b_{k_y} \in \mathcal{B_{k_y}}} p^{\text{duration}}_{b_k} \cdot v^{\text{flow}}_{f,k_y,b_{k_y}} \geq  p^{\text{min inter-period-storage profile}}_{a,p_y} \cdot p^{\text{min energy}}_{a,y}
\\ \\ & s \in \mathcal{S}, \forall y \in \mathcal{Y}, \forall a \in \mathcal{A}^{\text{min e}}, \forall p_y \in \mathcal{P}_y
\end{aligned}
```

### [Constraints for Groups](@id group-constraints)

The following constraints aggregate variables of different assets depending on the method that applies to the group.

#### [Asset Group Constraints](@id investment-group-constraints)

These constraints apply to assets in a group using the method $\mathcal{G}^{\text{ai}}_y$. The group membership coefficient $c_{g,a,y}$ and right-hand side $r_{g,y}$ are defined in the group input tables. The method selects the expression on the left-hand side.

##### Investment Units

When `invest_method = "use_only_investment_units"`, the constraint uses the investment units in the group's milestone year:

```math
\begin{aligned}
\sum_{a \in G_g} c_{g,a,y} \cdot v^{\text{inv}}_{a,y}
\left\{\begin{array}{c} \leq \\ \geq \\ = \end{array}\right\}
r_{g,y} \quad \forall y \in \mathcal{Y}, \forall g \in \mathcal{G}^{\text{ai}}_y
\end{aligned}
```

##### Available Units

When `invest_method = "use_available_units"`, the constraint uses the available units at the group's milestone year. This includes initial units, investments that remain within their technical lifetime, and decommissions:

```math
\begin{aligned}
\sum_{a \in G_g} c_{g,a,y} \cdot v^{\text{available units}}_{a,y}
\left\{\begin{array}{c} \leq \\ \geq \\ = \end{array}\right\}
r_{g,y} \quad \forall y \in \mathcal{Y}, \forall g \in \mathcal{G}^{\text{ai}}_y
\end{aligned}
```

Groups with `invest_method = "none"` create no constraint.

### [Conditional Value at Risk Constraints](@id cvar-constraints)

These constraints are only active when $p^{\lambda} > 0$ and $|\mathcal{S}| > 1$. They relate the tail excess slack variable $v^{\xi}_{s}$ to the total operational cost per scenario and the Value at Risk threshold $v^{\mu}$.

#### Scenario Tail Excess Constraint

For each stochastic scenario $s$, the non-negative tail excess slack variable $v^{\xi}_{s}$ captures the amount by which the total operational cost in scenario $s$ exceeds the Value at Risk threshold $v^{\mu}$:

```math
\begin{aligned}
v^{\xi}_{s} \geq total\_operational\_cost_{s} - v^{\mu} \quad \forall s \in \mathcal{S}
\end{aligned}
```

where the total operational cost per scenario $s$ is:

```math
\begin{aligned}
total\_operational\_cost_{s} = & \; flows\_operational\_cost_{s} + unit\_on\_cost_{s} + start\_up\_cost_{s} + shut\_down\_cost_{s}
\end{aligned}
```

and the individual cost terms follow the same expressions defined in the [Objective Function](@ref math-objective-function).
