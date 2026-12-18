```@meta
CurrentModule = PowerSystemsInvestmentsPortfolios
```

# Hydro Technology

A [`HydroTechnology{T}`](@ref) represents a candidate hydro plant: a turbine, a turbine with a
reservoir, or a pumped hydro plant. Reservoir and pump quantities are relative to the turbine
capacity built.

## Type parameter

`T` must be a subtype of `PSY.HydroGen`.

| `T`                    | Typical technology                    |
|:---------------------- |:------------------------------------- |
| `PSY.HydroDispatch`    | Run-of-river or energy budget turbine |
| `PSY.HydroTurbine`     | Turbine with a reservoir              |
| `PSY.HydroPumpTurbine` | Pumped hydro                          |

## Key field groups

**Capacity:** `capacity_limits` (MW, a `MinMax` or a `Dict{PSY.Topology, MinMax}`),
`unit_size` (MW of turbine), `outage_factor`, `min_outflow_fraction` (fraction of turbine capacity),
`ramp_limits` (fractions of installed turbine capacity per minute)

**Reservoir:** `reservoir_duration_limits` (`MinMax` in minutes of turbine capacity; equal
bounds fix the reservoir size, a range lets the model size it), `reservoir_level_limits`
(`MinMax` in fractions of the reservoir size), `initial_reservoir_level`
(fraction of the reservoir size), `unit_size_reservoir` (MWh)

**Pumping:** `pump_capacity_ratio` (pump capacity per MW of turbine capacity) and
`pump_efficiency` (fraction), used by pumped hydro; `unit_size_pump` (MW) when the pump is
sized separately

**Economics:** `capital_costs` (a [`CapitalCost`](@ref) in USD/MW for a turbine alone, or a
[`StorageCapitalCost`](@ref) when the model sizes a reservoir: discharge is the turbine in
USD/MW, charge the pump in USD/MW, energy the reservoir in USD/MWh), `operation_costs`
(`PSY.HydroGenerationCost`), `reservoir_costs` (`PSY.HydroReservoirCost`), `financial_data`
([`TechnologyFinancialData`](@ref))

**Other:** `prime_mover_type`, `lifetime` (years), `requirements`

```@docs
HydroTechnology
```
