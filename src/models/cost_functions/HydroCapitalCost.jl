"""
    HydroCapitalCost(turbine_capital_cost, reservoir_capital_cost, pump_capital_cost, interconnection_cost)
    HydroCapitalCost(; turbine_capital_cost, reservoir_capital_cost, pump_capital_cost, interconnection_cost)

An investment cost for candidate hydro technologies which includes overnight capital costs
(for turbine, reservoir, and pump capacity) and last-mile interconnection costs. Only
`turbine_capital_cost` is required; the others default to zero.
"""
mutable struct HydroCapitalCost <: InvestmentCost
    turbine_capital_cost::ValueCurve
    reservoir_capital_cost::ValueCurve
    pump_capital_cost::ValueCurve
    interconnection_cost::Float64
end

function HydroCapitalCost(;
    turbine_capital_cost,
    reservoir_capital_cost=LinearCurve(0.0),
    pump_capital_cost=LinearCurve(0.0),
    interconnection_cost=0.0,
)
    return HydroCapitalCost(
        turbine_capital_cost,
        reservoir_capital_cost,
        pump_capital_cost,
        interconnection_cost,
    )
end

# Sentinel constructor used as the descriptor default (`HydroCapitalCost(nothing)`).
HydroCapitalCost(::Nothing) =
    HydroCapitalCost(LinearCurve(0.0), LinearCurve(0.0), LinearCurve(0.0), 0.0)

"""
Get [`HydroCapitalCost`](@ref) `turbine_capital_cost` (USD/MW), its x-axis in `units`: `u"NU"` for natural units, or e.g. `u"kW"` for USD/kW.
"""
get_turbine_capital_cost(value::HydroCapitalCost, units) =
    IS._strip_units(get_value(value, Val(:turbine_capital_cost), Val(:usd_per_mw), units))
get_turbine_capital_cost(value::HydroCapitalCost) =
    _units_arg_required(get_turbine_capital_cost, Val(:usd_per_mw))
IS.display_units_arg(::typeof(get_turbine_capital_cost), ::Type{HydroCapitalCost}) = u"NU"
"""
Set [`HydroCapitalCost`](@ref) `turbine_capital_cost` (USD/MW), a curve in natural units.
"""
set_turbine_capital_cost!(value::HydroCapitalCost, val) =
    value.turbine_capital_cost =
        set_value(value, Val(:turbine_capital_cost), val, Val(:usd_per_mw))
"""
Get [`HydroCapitalCost`](@ref) `reservoir_capital_cost` (USD/MWh), its x-axis in `units`: `u"NU"` for natural units, or e.g. `u"kW"` for USD/kW.
"""
get_reservoir_capital_cost(value::HydroCapitalCost, units) = IS._strip_units(
    get_value(value, Val(:reservoir_capital_cost), Val(:usd_per_mwh), units),
)
get_reservoir_capital_cost(value::HydroCapitalCost) =
    _units_arg_required(get_reservoir_capital_cost, Val(:usd_per_mwh))
IS.display_units_arg(::typeof(get_reservoir_capital_cost), ::Type{HydroCapitalCost}) = u"NU"
"""
Set [`HydroCapitalCost`](@ref) `reservoir_capital_cost` (USD/MWh), a curve in natural units.
"""
set_reservoir_capital_cost!(value::HydroCapitalCost, val) =
    value.reservoir_capital_cost =
        set_value(value, Val(:reservoir_capital_cost), val, Val(:usd_per_mwh))
"""
Get [`HydroCapitalCost`](@ref) `pump_capital_cost` (USD/MW), its x-axis in `units`: `u"NU"` for natural units, or e.g. `u"kW"` for USD/kW.
"""
get_pump_capital_cost(value::HydroCapitalCost, units) =
    IS._strip_units(get_value(value, Val(:pump_capital_cost), Val(:usd_per_mw), units))
get_pump_capital_cost(value::HydroCapitalCost) =
    _units_arg_required(get_pump_capital_cost, Val(:usd_per_mw))
IS.display_units_arg(::typeof(get_pump_capital_cost), ::Type{HydroCapitalCost}) = u"NU"
"""
Set [`HydroCapitalCost`](@ref) `pump_capital_cost` (USD/MW), a curve in natural units.
"""
set_pump_capital_cost!(value::HydroCapitalCost, val) =
    value.pump_capital_cost =
        set_value(value, Val(:pump_capital_cost), val, Val(:usd_per_mw))
"""
Get [`HydroCapitalCost`](@ref) `interconnection_cost` (USD/MW) in `units`: `u"NU"` for natural units, or e.g. `USD / u"kW"`.
"""
get_interconnection_cost(value::HydroCapitalCost, units) =
    IS._strip_units(get_value(value, Val(:interconnection_cost), Val(:usd_per_mw), units))
get_interconnection_cost(value::HydroCapitalCost) =
    _units_arg_required(get_interconnection_cost, Val(:usd_per_mw))
IS.display_units_arg(::typeof(get_interconnection_cost), ::Type{HydroCapitalCost}) = u"NU"
"""
Set [`HydroCapitalCost`](@ref) `interconnection_cost` (USD/MW) from a units-tagged value (e.g. `50.0USD / u"kW"`).
"""
set_interconnection_cost!(value::HydroCapitalCost, val) =
    value.interconnection_cost =
        set_value(value, Val(:interconnection_cost), val, Val(:usd_per_mw))
