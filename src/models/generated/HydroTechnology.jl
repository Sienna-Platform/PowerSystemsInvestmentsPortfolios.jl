#=
This file is auto-generated. Do not edit.
=#

#! format: off

"""
    mutable struct HydroTechnology{T <: PSY.HydroGen} <: GenerationTechnology
        name::String
        power_systems_type::String
        region::Vector{PSY.Topology}
        available::Bool
        prime_mover_type::PrimeMovers.Value
        capital_costs::Union{CapitalCost, StorageCapitalCost}
        operation_costs::PSY.HydroGenerationCost
        reservoir_costs::PSY.HydroReservoirCost
        unit_size::Float64
        unit_size_reservoir::Float64
        unit_size_pump::Float64
        capacity_limits::Union{MinMax, Dict{PSY.Topology, MinMax}}
        outage_factor::OutageFactors
        min_outflow_fraction::Float64
        ramp_limits::UpDown
        reservoir_duration_limits::MinMax
        reservoir_level_limits::MinMax
        initial_reservoir_level::Float64
        pump_capacity_ratio::Float64
        pump_efficiency::Float64
        lifetime::Int
        requirements::Vector{Requirement}
        financial_data::TechnologyFinancialData
        ext::Dict
        internal::InfrastructureSystemsInternal
    end

Candidate hydro generation technology for a region: a turbine (run-of-river or energy budget), a turbine with a reservoir, or a pumped hydro plant, selected by `power_systems_type`. Reservoir and pump quantities are relative to the turbine capacity built.

# Arguments
- `name::String`: The technology name
- `power_systems_type::String`: Corresponding type in PowerSystems.jl to be used in PCM modeling
- `region::Vector{PSY.Topology}`: (default: `Vector()`) Location where technology operates. Can be a zone or node.
- `available::Bool`: (default: `true`) Indicator of whether the component is connected and online (`true`) or disconnected, offline, or down (`false`)
- `prime_mover_type::PrimeMovers.Value`: (default: `PrimeMovers.HY`) Prime mover technology according to EIA 923.
- `capital_costs::Union{CapitalCost, StorageCapitalCost}`: (default: `CapitalCost(nothing)`) Capital and interconnection cost for investing in a technology: a CapitalCost for the turbine alone (USD/MW), or a StorageCapitalCost when the model also sizes a reservoir (discharge is the turbine in USD/MW, charge the pump in USD/MW, energy the reservoir in USD/MWh)
- `operation_costs::PSY.HydroGenerationCost`: (default: `HydroGenerationCost(nothing)`) Fixed and variable O&M costs of the turbine
- `reservoir_costs::PSY.HydroReservoirCost`: (default: `HydroReservoirCost(nothing)`) Spillage cost and reservoir level shortage and surplus costs
- `unit_size::Float64`: (default: `0.0`) Used for discrete investment decisions. Size of each unit of turbine capacity being built (MW)
- `unit_size_reservoir::Float64`: (default: `0.0`) Used for discrete investment decisions. Size of each unit of reservoir energy capacity being built (MWh)
- `unit_size_pump::Float64`: (default: `0.0`) Used for discrete investment decisions. Size of each unit of pump capacity being built, used by pumped hydro when the pump is sized separately from the turbine (MW)
- `capacity_limits::Union{MinMax, Dict{PSY.Topology, MinMax}}`: (default: `(min = 0.0, max = 1e8)`) Minimum and maximum allowable installed turbine capacity for a technology (MW)
- `outage_factor::OutageFactors`: (default: `(planned = 0.0, forced = 0.0)`) Planned and forced outage factors for a technology, each a fraction of total availability.
- `min_outflow_fraction::Float64`: (default: `0.0`) Minimum generation plus spillage as a fraction of installed turbine capacity
- `ramp_limits::UpDown`: (default: `(up=1.0, down=1.0)`) Maximum increase and decrease in output per minute, as fractions of installed turbine capacity. Units: 1/min.
- `reservoir_duration_limits::MinMax`: (default: `(min=0.0, max=0.0)`) Minimum and maximum reservoir energy per MW of turbine capacity; equal bounds fix the reservoir size and a range lets the model size it (minutes). Units: min.
- `reservoir_level_limits::MinMax`: (default: `(min=0.0, max=1.0)`) Minimum and maximum reservoir level as fractions of the reservoir size
- `initial_reservoir_level::Float64`: (default: `0.0`) Initial reservoir level as a fraction of the reservoir size
- `pump_capacity_ratio::Float64`: (default: `0.0`) Pump capacity per MW of turbine capacity, used by pumped hydro
- `pump_efficiency::Float64`: (default: `1.0`) Pumping efficiency, fraction of energy consumed that is stored, used by pumped hydro
- `lifetime::Int`: (default: `100`) Maximum number of years a technology can be active once installed (years)
- `requirements::Vector{Requirement}`: (default: `Vector()`) List of requirements (i.e. reserve margin, capacity requirements, energy share requirements) that are associated with a technology
- `financial_data::TechnologyFinancialData`: Struct containing relevant financial information for a technology
- `ext::Dict`: (default: `Dict()`) Optional dictionary to provide additional data
- `internal::InfrastructureSystemsInternal`: (default: `InfrastructureSystemsInternal()`) (**Do not modify.**) PowerSystemsInvestmentsPortfolios.jl internal reference
"""
mutable struct HydroTechnology{T <: PSY.HydroGen} <: GenerationTechnology
    "The technology name"
    name::String
    "Corresponding type in PowerSystems.jl to be used in PCM modeling"
    power_systems_type::String
    "Location where technology operates. Can be a zone or node."
    region::Vector{PSY.Topology}
    "Indicator of whether the component is connected and online (`true`) or disconnected, offline, or down (`false`)"
    available::Bool
    "Prime mover technology according to EIA 923."
    prime_mover_type::PrimeMovers.Value
    "Capital and interconnection cost for investing in a technology: a CapitalCost for the turbine alone (USD/MW), or a StorageCapitalCost when the model also sizes a reservoir (discharge is the turbine in USD/MW, charge the pump in USD/MW, energy the reservoir in USD/MWh)"
    capital_costs::Union{CapitalCost, StorageCapitalCost}
    "Fixed and variable O&M costs of the turbine"
    operation_costs::PSY.HydroGenerationCost
    "Spillage cost and reservoir level shortage and surplus costs"
    reservoir_costs::PSY.HydroReservoirCost
    "Used for discrete investment decisions. Size of each unit of turbine capacity being built (MW)"
    unit_size::Float64
    "Used for discrete investment decisions. Size of each unit of reservoir energy capacity being built (MWh)"
    unit_size_reservoir::Float64
    "Used for discrete investment decisions. Size of each unit of pump capacity being built, used by pumped hydro when the pump is sized separately from the turbine (MW)"
    unit_size_pump::Float64
    "Minimum and maximum allowable installed turbine capacity for a technology (MW)"
    capacity_limits::Union{MinMax, Dict{PSY.Topology, MinMax}}
    "Planned and forced outage factors for a technology, each a fraction of total availability."
    outage_factor::OutageFactors
    "Minimum generation plus spillage as a fraction of installed turbine capacity"
    min_outflow_fraction::Float64
    "Maximum increase and decrease in output per minute, as fractions of installed turbine capacity. Units: 1/min."
    ramp_limits::UpDown
    "Minimum and maximum reservoir energy per MW of turbine capacity; equal bounds fix the reservoir size and a range lets the model size it (minutes). Units: min."
    reservoir_duration_limits::MinMax
    "Minimum and maximum reservoir level as fractions of the reservoir size"
    reservoir_level_limits::MinMax
    "Initial reservoir level as a fraction of the reservoir size"
    initial_reservoir_level::Float64
    "Pump capacity per MW of turbine capacity, used by pumped hydro"
    pump_capacity_ratio::Float64
    "Pumping efficiency, fraction of energy consumed that is stored, used by pumped hydro"
    pump_efficiency::Float64
    "Maximum number of years a technology can be active once installed (years)"
    lifetime::Int
    "List of requirements (i.e. reserve margin, capacity requirements, energy share requirements) that are associated with a technology"
    requirements::Vector{Requirement}
    "Struct containing relevant financial information for a technology"
    financial_data::TechnologyFinancialData
    "Optional dictionary to provide additional data"
    ext::Dict
    "(**Do not modify.**) PowerSystemsInvestmentsPortfolios.jl internal reference"
    internal::InfrastructureSystemsInternal
end


function HydroTechnology{T}(; name, power_systems_type, region=Vector(), available=true, prime_mover_type=PrimeMovers.HY, capital_costs=CapitalCost(nothing), operation_costs=HydroGenerationCost(nothing), reservoir_costs=HydroReservoirCost(nothing), unit_size=0.0, unit_size_reservoir=0.0, unit_size_pump=0.0, capacity_limits=(min = 0.0, max = 1e8), outage_factor=(planned = 0.0, forced = 0.0), min_outflow_fraction=0.0, ramp_limits=(up=1.0, down=1.0), reservoir_duration_limits=(min=0.0, max=0.0), reservoir_level_limits=(min=0.0, max=1.0), initial_reservoir_level=0.0, pump_capacity_ratio=0.0, pump_efficiency=1.0, lifetime=100, requirements=Vector(), financial_data, ext=Dict(), internal=InfrastructureSystemsInternal(), ) where T <: PSY.HydroGen
    HydroTechnology{T}(name, power_systems_type, region, available, prime_mover_type, capital_costs, operation_costs, reservoir_costs, unit_size, unit_size_reservoir, unit_size_pump, capacity_limits, outage_factor, min_outflow_fraction, ramp_limits, reservoir_duration_limits, reservoir_level_limits, initial_reservoir_level, pump_capacity_ratio, pump_efficiency, lifetime, requirements, financial_data, ext, internal, )
end

"""Get [`HydroTechnology`](@ref) `name`."""
get_name(value::HydroTechnology) = value.name
"""Get [`HydroTechnology`](@ref) `power_systems_type`."""
get_power_systems_type(value::HydroTechnology) = value.power_systems_type
"""Get [`HydroTechnology`](@ref) `region`."""
get_region(value::HydroTechnology) = value.region
"""Get [`HydroTechnology`](@ref) `available`."""
get_available(value::HydroTechnology) = value.available
"""Get [`HydroTechnology`](@ref) `prime_mover_type`."""
get_prime_mover_type(value::HydroTechnology) = value.prime_mover_type
"""Get [`HydroTechnology`](@ref) `capital_costs`."""
get_capital_costs(value::HydroTechnology) = value.capital_costs
"""Get [`HydroTechnology`](@ref) `operation_costs` as a bare number in the requested `units` (e.g. domain-provided units such as `MW`). Returns a bare number only when such a method is registered; otherwise returns the quantity wrapper. For the unit-bearing value see [`get_operation_costs_unitful`](@ref)."""
get_operation_costs(value::HydroTechnology, units) = InfrastructureSystems._strip_units(get_value(value, Val(:operation_costs), Val(:usd_per_mwh), units))
"""Get [`HydroTechnology`](@ref) `operation_costs` as a unit-bearing quantity in the requested `units` (e.g. `MW`). For a bare number see [`get_operation_costs`](@ref)."""
get_operation_costs_unitful(value::HydroTechnology, units) = get_value(value, Val(:operation_costs), Val(:usd_per_mwh), units)
get_operation_costs(value::HydroTechnology) = _units_arg_required(get_operation_costs, Val(:usd_per_mwh))
InfrastructureSystems.display_units_arg(::typeof(get_operation_costs), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
InfrastructureSystems.display_units_arg(::typeof(get_operation_costs_unitful), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
"""Get [`HydroTechnology`](@ref) `reservoir_costs` as a bare number in the requested `units` (e.g. domain-provided units such as `MW`). Returns a bare number only when such a method is registered; otherwise returns the quantity wrapper. For the unit-bearing value see [`get_reservoir_costs_unitful`](@ref)."""
get_reservoir_costs(value::HydroTechnology, units) = InfrastructureSystems._strip_units(get_value(value, Val(:reservoir_costs), Val(:usd_per_mwh), units))
"""Get [`HydroTechnology`](@ref) `reservoir_costs` as a unit-bearing quantity in the requested `units` (e.g. `MW`). For a bare number see [`get_reservoir_costs`](@ref)."""
get_reservoir_costs_unitful(value::HydroTechnology, units) = get_value(value, Val(:reservoir_costs), Val(:usd_per_mwh), units)
get_reservoir_costs(value::HydroTechnology) = _units_arg_required(get_reservoir_costs, Val(:usd_per_mwh))
InfrastructureSystems.display_units_arg(::typeof(get_reservoir_costs), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
InfrastructureSystems.display_units_arg(::typeof(get_reservoir_costs_unitful), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
"""Get [`HydroTechnology`](@ref) `unit_size` as a bare number in the requested `units` (e.g. domain-provided units such as `MW`). Returns a bare number only when such a method is registered; otherwise returns the quantity wrapper. For the unit-bearing value see [`get_unit_size_unitful`](@ref)."""
get_unit_size(value::HydroTechnology, units) = InfrastructureSystems._strip_units(get_value(value, Val(:unit_size), Val(:mw), units))
"""Get [`HydroTechnology`](@ref) `unit_size` as a unit-bearing quantity in the requested `units` (e.g. `MW`). For a bare number see [`get_unit_size`](@ref)."""
get_unit_size_unitful(value::HydroTechnology, units) = get_value(value, Val(:unit_size), Val(:mw), units)
get_unit_size(value::HydroTechnology) = _units_arg_required(get_unit_size, Val(:mw))
InfrastructureSystems.display_units_arg(::typeof(get_unit_size), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
InfrastructureSystems.display_units_arg(::typeof(get_unit_size_unitful), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
"""Get [`HydroTechnology`](@ref) `unit_size_reservoir` as a bare number in the requested `units` (e.g. domain-provided units such as `MW`). Returns a bare number only when such a method is registered; otherwise returns the quantity wrapper. For the unit-bearing value see [`get_unit_size_reservoir_unitful`](@ref)."""
get_unit_size_reservoir(value::HydroTechnology, units) = InfrastructureSystems._strip_units(get_value(value, Val(:unit_size_reservoir), Val(:mwh), units))
"""Get [`HydroTechnology`](@ref) `unit_size_reservoir` as a unit-bearing quantity in the requested `units` (e.g. `MW`). For a bare number see [`get_unit_size_reservoir`](@ref)."""
get_unit_size_reservoir_unitful(value::HydroTechnology, units) = get_value(value, Val(:unit_size_reservoir), Val(:mwh), units)
get_unit_size_reservoir(value::HydroTechnology) = _units_arg_required(get_unit_size_reservoir, Val(:mwh))
InfrastructureSystems.display_units_arg(::typeof(get_unit_size_reservoir), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
InfrastructureSystems.display_units_arg(::typeof(get_unit_size_reservoir_unitful), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
"""Get [`HydroTechnology`](@ref) `unit_size_pump` as a bare number in the requested `units` (e.g. domain-provided units such as `MW`). Returns a bare number only when such a method is registered; otherwise returns the quantity wrapper. For the unit-bearing value see [`get_unit_size_pump_unitful`](@ref)."""
get_unit_size_pump(value::HydroTechnology, units) = InfrastructureSystems._strip_units(get_value(value, Val(:unit_size_pump), Val(:mw), units))
"""Get [`HydroTechnology`](@ref) `unit_size_pump` as a unit-bearing quantity in the requested `units` (e.g. `MW`). For a bare number see [`get_unit_size_pump`](@ref)."""
get_unit_size_pump_unitful(value::HydroTechnology, units) = get_value(value, Val(:unit_size_pump), Val(:mw), units)
get_unit_size_pump(value::HydroTechnology) = _units_arg_required(get_unit_size_pump, Val(:mw))
InfrastructureSystems.display_units_arg(::typeof(get_unit_size_pump), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
InfrastructureSystems.display_units_arg(::typeof(get_unit_size_pump_unitful), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
"""Get [`HydroTechnology`](@ref) `capacity_limits` as a bare number in the requested `units` (e.g. domain-provided units such as `MW`). Returns a bare number only when such a method is registered; otherwise returns the quantity wrapper. For the unit-bearing value see [`get_capacity_limits_unitful`](@ref)."""
get_capacity_limits(value::HydroTechnology, units) = InfrastructureSystems._strip_units(get_value(value, Val(:capacity_limits), Val(:mw), units))
"""Get [`HydroTechnology`](@ref) `capacity_limits` as a unit-bearing quantity in the requested `units` (e.g. `MW`). For a bare number see [`get_capacity_limits`](@ref)."""
get_capacity_limits_unitful(value::HydroTechnology, units) = get_value(value, Val(:capacity_limits), Val(:mw), units)
get_capacity_limits(value::HydroTechnology) = _units_arg_required(get_capacity_limits, Val(:mw))
InfrastructureSystems.display_units_arg(::typeof(get_capacity_limits), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
InfrastructureSystems.display_units_arg(::typeof(get_capacity_limits_unitful), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
"""Get [`HydroTechnology`](@ref) `outage_factor`."""
get_outage_factor(value::HydroTechnology) = value.outage_factor
"""Get [`HydroTechnology`](@ref) `min_outflow_fraction`."""
get_min_outflow_fraction(value::HydroTechnology) = value.min_outflow_fraction
"""Get [`HydroTechnology`](@ref) `ramp_limits` as a bare number in the requested `units` (e.g. domain-provided units such as `MW`). Returns a bare number only when such a method is registered; otherwise returns the quantity wrapper. For the unit-bearing value see [`get_ramp_limits_unitful`](@ref)."""
get_ramp_limits(value::HydroTechnology, units) = InfrastructureSystems._strip_units(get_value(value, Val(:ramp_limits), Val(:per_min), units))
"""Get [`HydroTechnology`](@ref) `ramp_limits` as a unit-bearing quantity in the requested `units` (e.g. `MW`). For a bare number see [`get_ramp_limits`](@ref)."""
get_ramp_limits_unitful(value::HydroTechnology, units) = get_value(value, Val(:ramp_limits), Val(:per_min), units)
get_ramp_limits(value::HydroTechnology) = _units_arg_required(get_ramp_limits, Val(:per_min))
InfrastructureSystems.display_units_arg(::typeof(get_ramp_limits), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
InfrastructureSystems.display_units_arg(::typeof(get_ramp_limits_unitful), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
"""Get [`HydroTechnology`](@ref) `reservoir_duration_limits` as a bare number in the requested `units` (e.g. domain-provided units such as `MW`). Returns a bare number only when such a method is registered; otherwise returns the quantity wrapper. For the unit-bearing value see [`get_reservoir_duration_limits_unitful`](@ref)."""
get_reservoir_duration_limits(value::HydroTechnology, units) = InfrastructureSystems._strip_units(get_value(value, Val(:reservoir_duration_limits), Val(:min), units))
"""Get [`HydroTechnology`](@ref) `reservoir_duration_limits` as a unit-bearing quantity in the requested `units` (e.g. `MW`). For a bare number see [`get_reservoir_duration_limits`](@ref)."""
get_reservoir_duration_limits_unitful(value::HydroTechnology, units) = get_value(value, Val(:reservoir_duration_limits), Val(:min), units)
get_reservoir_duration_limits(value::HydroTechnology) = _units_arg_required(get_reservoir_duration_limits, Val(:min))
InfrastructureSystems.display_units_arg(::typeof(get_reservoir_duration_limits), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
InfrastructureSystems.display_units_arg(::typeof(get_reservoir_duration_limits_unitful), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
"""Get [`HydroTechnology`](@ref) `reservoir_level_limits`."""
get_reservoir_level_limits(value::HydroTechnology) = value.reservoir_level_limits
"""Get [`HydroTechnology`](@ref) `initial_reservoir_level`."""
get_initial_reservoir_level(value::HydroTechnology) = value.initial_reservoir_level
"""Get [`HydroTechnology`](@ref) `pump_capacity_ratio`."""
get_pump_capacity_ratio(value::HydroTechnology) = value.pump_capacity_ratio
"""Get [`HydroTechnology`](@ref) `pump_efficiency`."""
get_pump_efficiency(value::HydroTechnology) = value.pump_efficiency
"""Get [`HydroTechnology`](@ref) `lifetime` as a bare number in the requested `units` (e.g. domain-provided units such as `MW`). Returns a bare number only when such a method is registered; otherwise returns the quantity wrapper. For the unit-bearing value see [`get_lifetime_unitful`](@ref)."""
get_lifetime(value::HydroTechnology, units) = InfrastructureSystems._strip_units(get_value(value, Val(:lifetime), Val(:yr), units))
"""Get [`HydroTechnology`](@ref) `lifetime` as a unit-bearing quantity in the requested `units` (e.g. `MW`). For a bare number see [`get_lifetime`](@ref)."""
get_lifetime_unitful(value::HydroTechnology, units) = get_value(value, Val(:lifetime), Val(:yr), units)
get_lifetime(value::HydroTechnology) = _units_arg_required(get_lifetime, Val(:yr))
InfrastructureSystems.display_units_arg(::typeof(get_lifetime), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
InfrastructureSystems.display_units_arg(::typeof(get_lifetime_unitful), ::Type{HydroTechnology{T}}) where {T <: PSY.HydroGen} = u"NU"
"""Get [`HydroTechnology`](@ref) `requirements`."""
get_requirements(value::HydroTechnology) = value.requirements
"""Get [`HydroTechnology`](@ref) `financial_data`."""
get_financial_data(value::HydroTechnology) = value.financial_data
"""Get [`HydroTechnology`](@ref) `ext`."""
get_ext(value::HydroTechnology) = value.ext
"""Get [`HydroTechnology`](@ref) `internal`."""
get_internal(value::HydroTechnology) = value.internal

"""Set [`HydroTechnology`](@ref) `name`."""
set_name!(value::HydroTechnology, val) = value.name = val
"""Set [`HydroTechnology`](@ref) `power_systems_type`."""
set_power_systems_type!(value::HydroTechnology, val) = value.power_systems_type = val
"""Set [`HydroTechnology`](@ref) `region`."""
set_region!(value::HydroTechnology, val) = value.region = val
"""Set [`HydroTechnology`](@ref) `available`."""
set_available!(value::HydroTechnology, val) = value.available = val
"""Set [`HydroTechnology`](@ref) `prime_mover_type`."""
set_prime_mover_type!(value::HydroTechnology, val) = value.prime_mover_type = val
"""Set [`HydroTechnology`](@ref) `capital_costs`."""
set_capital_costs!(value::HydroTechnology, val) = value.capital_costs = val
"""Set [`HydroTechnology`](@ref) `operation_costs` from a units-tagged value (e.g. `100.0u"MW"`); a curve is given in natural units."""
set_operation_costs!(value::HydroTechnology, val) = value.operation_costs = set_value(value, Val(:operation_costs), val, Val(:usd_per_mwh))
"""Set [`HydroTechnology`](@ref) `reservoir_costs` from a units-tagged value (e.g. `100.0u"MW"`); a curve is given in natural units."""
set_reservoir_costs!(value::HydroTechnology, val) = value.reservoir_costs = set_value(value, Val(:reservoir_costs), val, Val(:usd_per_mwh))
"""Set [`HydroTechnology`](@ref) `unit_size` from a units-tagged value (e.g. `100.0u"MW"`); a curve is given in natural units."""
set_unit_size!(value::HydroTechnology, val) = value.unit_size = set_value(value, Val(:unit_size), val, Val(:mw))
"""Set [`HydroTechnology`](@ref) `unit_size_reservoir` from a units-tagged value (e.g. `100.0u"MW"`); a curve is given in natural units."""
set_unit_size_reservoir!(value::HydroTechnology, val) = value.unit_size_reservoir = set_value(value, Val(:unit_size_reservoir), val, Val(:mwh))
"""Set [`HydroTechnology`](@ref) `unit_size_pump` from a units-tagged value (e.g. `100.0u"MW"`); a curve is given in natural units."""
set_unit_size_pump!(value::HydroTechnology, val) = value.unit_size_pump = set_value(value, Val(:unit_size_pump), val, Val(:mw))
"""Set [`HydroTechnology`](@ref) `capacity_limits` from a units-tagged value (e.g. `100.0u"MW"`); a curve is given in natural units."""
set_capacity_limits!(value::HydroTechnology, val) = value.capacity_limits = set_value(value, Val(:capacity_limits), val, Val(:mw))
"""Set [`HydroTechnology`](@ref) `outage_factor`."""
set_outage_factor!(value::HydroTechnology, val) = value.outage_factor = val
"""Set [`HydroTechnology`](@ref) `min_outflow_fraction`."""
set_min_outflow_fraction!(value::HydroTechnology, val) = value.min_outflow_fraction = val
"""Set [`HydroTechnology`](@ref) `ramp_limits` from a units-tagged value (e.g. `100.0u"MW"`); a curve is given in natural units."""
set_ramp_limits!(value::HydroTechnology, val) = value.ramp_limits = set_value(value, Val(:ramp_limits), val, Val(:per_min))
"""Set [`HydroTechnology`](@ref) `reservoir_duration_limits` from a units-tagged value (e.g. `100.0u"MW"`); a curve is given in natural units."""
set_reservoir_duration_limits!(value::HydroTechnology, val) = value.reservoir_duration_limits = set_value(value, Val(:reservoir_duration_limits), val, Val(:min))
"""Set [`HydroTechnology`](@ref) `reservoir_level_limits`."""
set_reservoir_level_limits!(value::HydroTechnology, val) = value.reservoir_level_limits = val
"""Set [`HydroTechnology`](@ref) `initial_reservoir_level`."""
set_initial_reservoir_level!(value::HydroTechnology, val) = value.initial_reservoir_level = val
"""Set [`HydroTechnology`](@ref) `pump_capacity_ratio`."""
set_pump_capacity_ratio!(value::HydroTechnology, val) = value.pump_capacity_ratio = val
"""Set [`HydroTechnology`](@ref) `pump_efficiency`."""
set_pump_efficiency!(value::HydroTechnology, val) = value.pump_efficiency = val
"""Set [`HydroTechnology`](@ref) `lifetime` from a units-tagged value (e.g. `100.0u"MW"`); a curve is given in natural units."""
set_lifetime!(value::HydroTechnology, val) = value.lifetime = set_value(value, Val(:lifetime), val, Val(:yr))
"""Set [`HydroTechnology`](@ref) `requirements`."""
set_requirements!(value::HydroTechnology, val) = value.requirements = val
"""Set [`HydroTechnology`](@ref) `financial_data`."""
set_financial_data!(value::HydroTechnology, val) = value.financial_data = val
"""Set [`HydroTechnology`](@ref) `ext`."""
set_ext!(value::HydroTechnology, val) = value.ext = val
"""Set [`HydroTechnology`](@ref) `internal`."""
set_internal!(value::HydroTechnology, val) = value.internal = val


function from_openapi(po::PI.HydroTechnology, refs::OpenAPIRefs)
    parameter = getproperty(PowerSystems, Symbol(po.power_systems_type))
    return HydroTechnology{parameter}(;
        name = po.name,
        power_systems_type = po.power_systems_type,
        region = _or_default(resolve_refs(refs, po.region, PSY.Topology), Vector()),
        available = _or_default(po.available, true),
        prime_mover_type = _or_default(_enum_from_po(po.prime_mover_type, PrimeMovers.Value), PrimeMovers.HY),
        capital_costs = _or_default(_nested_optional(po.capital_costs), CapitalCost(nothing)),
        operation_costs = _or_default(_cost_optional(po.operation_costs), HydroGenerationCost(nothing))::PSY.HydroGenerationCost,
        reservoir_costs = _or_default(_cost_optional(po.reservoir_costs), HydroReservoirCost(nothing))::PSY.HydroReservoirCost,
        unit_size = _or_default(po.unit_size, 0.0),
        unit_size_reservoir = _or_default(po.unit_size_reservoir, 0.0),
        unit_size_pump = _or_default(po.unit_size_pump, 0.0),
        capacity_limits = _or_default(_capacity_bound_from_po(po.capacity_limits, refs), (min = 0.0, max = 1e8)),
        outage_factor = _or_default(_outagefactors_from_po(po.outage_factor), (planned = 0.0, forced = 0.0)),
        min_outflow_fraction = _or_default(po.min_outflow_fraction, 0.0),
        ramp_limits = _or_default(_updown_from_po(po.ramp_limits), (up=1.0, down=1.0)),
        reservoir_duration_limits = _or_default(_minmax_from_po(po.reservoir_duration_limits), (min=0.0, max=0.0)),
        reservoir_level_limits = _or_default(_minmax_from_po(po.reservoir_level_limits), (min=0.0, max=1.0)),
        initial_reservoir_level = _or_default(po.initial_reservoir_level, 0.0),
        pump_capacity_ratio = _or_default(po.pump_capacity_ratio, 0.0),
        pump_efficiency = _or_default(po.pump_efficiency, 1.0),
        lifetime = _or_default(po.lifetime, 100),
        financial_data = convert_nested_data(po.financial_data),
    )
end

function to_openapi(value::HydroTechnology{T}, refs::OpenAPIRefs) where {T <: PSY.HydroGen}
    return PI.HydroTechnology(;
        id = get_id(value),
        name = get_name(value),
        power_systems_type = string(nameof(T)),
        region = component_ids(refs, get_region(value)),
        available = get_available(value),
        prime_mover_type = PC.PrimeMovers(string(get_prime_mover_type(value))),
        capital_costs = PI.HydroTechnologyCapitalCosts(convert_nested_data_to_openapi(get_capital_costs(value))),
        operation_costs = convert_cost_to_openapi(get_operation_costs(value, u"NU")),
        reservoir_costs = convert_cost_to_openapi(get_reservoir_costs(value, u"NU")),
        unit_size = get_unit_size(value, u"NU"),
        unit_size_reservoir = get_unit_size_reservoir(value, u"NU"),
        unit_size_pump = get_unit_size_pump(value, u"NU"),
        capacity_limits = PI.HydroTechnologyCapacityLimits(_capacity_bound_po_value(get_capacity_limits(value, u"NU"), refs)),
        outage_factor = _outagefactors_po(get_outage_factor(value)),
        min_outflow_fraction = get_min_outflow_fraction(value),
        ramp_limits = _updown_po(get_ramp_limits(value, u"NU")),
        reservoir_duration_limits = _minmax_po(get_reservoir_duration_limits(value, u"NU")),
        reservoir_level_limits = _minmax_po(get_reservoir_level_limits(value)),
        initial_reservoir_level = get_initial_reservoir_level(value),
        pump_capacity_ratio = get_pump_capacity_ratio(value),
        pump_efficiency = get_pump_efficiency(value),
        lifetime = get_lifetime(value, u"NU"),
        financial_data = convert_nested_data_to_openapi(get_financial_data(value)),
    )
end
