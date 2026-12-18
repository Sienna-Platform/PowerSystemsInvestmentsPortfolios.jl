```@meta
CurrentModule = PowerSystemsInvestmentsPortfolios
```

# Capital Costs and Financial Data

## Capital costs

[`CapitalCost`](@ref) is the investment cost of supply and transmission technologies and of
a co-located inverter. [`StorageCapitalCost`](@ref) is the investment cost of storage, with
separate curves for charge, discharge, and energy capacity. [`HydroCapitalCost`](@ref) is the
investment cost of hydro, with separate curves for turbine, reservoir, and pump capacity.

```@docs
CapitalCost
StorageCapitalCost
HydroCapitalCost
```

## Financial data

[`TechnologyFinancialData`](@ref) describes how a technology is financed and the rates that
convert its costs to a net present value. See [Financial Data](@ref).

```@docs
TechnologyFinancialData
```
