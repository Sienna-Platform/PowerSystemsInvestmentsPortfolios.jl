# Hand-written (not generated) OpenAPI value converters, mirroring PowerSystems.jl's
# src/openapi/cost_conversion.jl and export_cost_conversion.jl. Called by the generated
# `from_openapi`/`to_openapi` methods for the field types codegen cannot express inline:
# value curves, operational costs, financial data, and the compound MinMax/UpDown/InOut
# PO constructors.
#
# PSIP carries no per-unit basis of its own, so unlike PSY's converters these take no
# `Val{:COMPONENT_BASE}`/`Val{:NATURAL_UNITS}` argument. A `CostCurve`/`FuelCurve` still
# records its own `power_units`, which must be `NATURAL_UNITS`: a portfolio has no base power
# to interpret a per-unit curve with. A `FuelCurve` also records its `fuel_units`.
#
# PO fields are accessed with dot notation throughout (`po.value_curve`, `po.function_data`),
# matching the OpenAPI model convention — PO structs are `OpenAPI.jl`-generated kwarg structs,
# not PSIP component types, so the "getters, not dot access" rule does not apply to them.
#
# Two recursive families exist on the import side, `convert_value_curve` and `convert_cost`,
# rather than PSY's single `convert_cost` name spanning both — PSIP's generator classifies
# fields into `PSY.ValueCurve` and `PSY.OperationalCost` categories separately
# (`SiennaInvestSchema.json`), so the generated code needs one entry point per category.
# `convert_cost` still delegates to `convert_value_curve` for the `ValueCurve` fields nested
# inside a cost (`CostCurve.value_curve`, `vom_cost`, ...), so there is exactly one
# implementation of the curve/function-data recursion. The export side is the single
# `convert_cost_to_openapi` family in `export_cost_conversion.jl`.

# ── absent wire values ──────────────────────────────────────────────────────────
#
# Every optional field of a platform model is `Union{Absent, Nothing, T}` and defaults to
# `ABSENT`: a field that was never on the wire reads back as `IC.Absent`, a JSON `null` as
# `nothing`. Both mean "no value", so every optional-field helper dispatches on the pair.

"""
`Absent` (the field was never on the wire) and an explicit JSON `null`.
"""
const _NoWireValue = Union{Nothing, IC.Absent}

"""
`nothing` for a missing wire value, the value itself otherwise.
"""
_optional_from_wire(::_NoWireValue) = nothing
_optional_from_wire(v) = v

"""
`default` for a missing wire value, the value itself otherwise. The generated
`from_openapi` wraps every field whose descriptor declares a `default` in this, so a field
the producer omitted imports as the same value the keyword constructor would have given it.
"""
_or_default(::_NoWireValue, default) = default
_or_default(v, ::Any) = v

"""
Enum fields cross the wire as a platform enum model (`PC.PrimeMovers`, whose `string` is
its value) or a plain `String`; both rebuild through the PSY enum's own string constructor.
"""
_enum_from_po(::_NoWireValue, ::Type) = nothing
_enum_from_po(v, ::Type{T}) where {T} = T(string(v))

_enum_vector_from_po(::_NoWireValue, ::Type) = nothing
_enum_vector_from_po(v, ::Type{T}) where {T} = T[T(string(x)) for x in v]

_enum_dict_from_po(::_NoWireValue, ::Type, ::Any) = nothing
_enum_dict_from_po(v, ::Type{T}, f) where {T} =
    Dict(T(string(k)) => f(x) for (k, x) in _additional_properties(v))

_additional_properties(v::AbstractDict) = v
_additional_properties(v) = v.additional_properties

"""
A string-keyed map (`:keyed_map`) from its field-specific wrapper, copied out so the
component does not share storage with the transport struct.
"""
_keyed_map_from_po(::_NoWireValue) = nothing
_keyed_map_from_po(v) = copy(_additional_properties(v))

_nested_optional(::_NoWireValue) = nothing
_nested_optional(po) = convert_nested_data(po)

_cost_optional(::_NoWireValue) = nothing
_cost_optional(po) = convert_cost(po)

# ── compound extraction, called by generated from_openapi ────────────────────
#
# The generated OpenAPI models declare every `$ref`ed field as bare `Any`, so reading
# `po.capacity_limits.min` inline is a dynamic `getproperty` chain that no annotation on
# `po` can recover — the type is absent from the model's struct definition, not merely
# unstated. Dispatching on the concrete `PC` struct once, here at the boundary, makes every
# member access after it a concrete field load.
#
# One name per alias rather than the `_optional` pair the export side needs: absence is
# dispatch on `_NoWireValue`, which also absorbs the `if isnothing(...)` guard the generator
# used to wrap around every nullable compound.

_minmax_from_po(x::PC.MinMax) = (min=x.min, max=x.max)
_minmax_from_po(::_NoWireValue) = nothing

_updown_from_po(x::PC.UpDown) = (up=x.up, down=x.down)
_updown_from_po(::_NoWireValue) = nothing

_inout_from_po(x::PC.InOut) = (in=x.in, out=x.out)
_inout_from_po(::_NoWireValue) = nothing

_outagefactors_from_po(x::PC.OutageFactors) = (planned=x.planned, forced=x.forced)
_outagefactors_from_po(::_NoWireValue) = nothing

const _IMPORT_STORE = Base.ScopedValues.ScopedValue{IS.Store}()

"""
No sidecar was adopted, so there is nothing to bind; a document that then names a
time-series-backed cost fails in `_current_import_store`.
"""
_with_import_store(f, ::Nothing) = f()

"""
Bind `store` for the duration of `f()`. `ScopedValue`-based, so a nested import and a
task spawned inside one both see the innermost binding.
"""
_with_import_store(f, store::IS.Store) = Base.ScopedValues.with(f, _IMPORT_STORE => store)

function _current_import_store()
    store = Base.ScopedValues.get(_IMPORT_STORE)
    isnothing(store) && error(
        "convert_cost: the document names a time-series-backed cost, but no time series " *
        "store is bound — either this ran outside an active from_openapi(System, doc) " *
        "import, or no time_series_storage_path sidecar was adopted for it",
    )
    return something(store)
end

# ── value curves: FunctionData leaves + InputOutputCurve/IncrementalCurve/AverageRateCurve ──
#
# `convert_value_curve` accepts either the wrapped `PC.ValueCurve`/`PC.*FunctionData` oneOf or
# a bare concrete PC curve/function-data struct — both resolve to the same IS type, so one
# family suffices. The `_to_openapi` direction is asymmetric: some PSY fields need the wrapped
# `PC.ValueCurve` oneOf (`PSY.ValueCurve`-typed fields, `CostCurve.value_curve`) and others need
# the bare concrete curve (`vom_cost`, `startup_fuel_offtake`), so the bare recursion lives in
# the private `_value_curve_body_to_openapi` family and `convert_value_curve_to_openapi` wraps it.

convert_value_curve(fd::PC.LinearFunctionData) =
    LinearFunctionData(fd.proportional_term, fd.constant_term)
convert_value_curve(fd::PC.QuadraticFunctionData) =
    QuadraticFunctionData(fd.quadratic_term, fd.proportional_term, fd.constant_term)
# `PiecewiseLinearData.points` is generated as a bare `Vector` (the element type is dropped
# from `Vector{TwoDimensionalFunctionPoint}`); converting once restores inference for the per-point loop.
function convert_value_curve(fd::PC.PiecewiseLinearData)
    points = convert(Vector{PC.TwoDimensionalFunctionPoint}, fd.points)
    return PiecewiseLinearData([(x=p.x, y=p.y) for p in points])
end
convert_value_curve(fd::PC.PiecewiseStepData) = PiecewiseStepData(fd.x_coords, fd.y_coords)

# oneOf FunctionData wrappers: unwrap to the concrete variant above.
convert_value_curve(w::PC.InputOutputCurveFunctionData) = convert_value_curve(w.value)
convert_value_curve(w::PC.IncrementalCurveFunctionData) = convert_value_curve(w.value)

convert_value_curve(vc::PC.InputOutputCurve) = InputOutputCurve(
    convert_value_curve(vc.function_data),
    _optional_from_wire(vc.input_at_zero),
)
convert_value_curve(vc::PC.IncrementalCurve) = IncrementalCurve(
    convert_value_curve(vc.function_data),
    _optional_from_wire(vc.initial_input),
    _optional_from_wire(vc.input_at_zero),
)
convert_value_curve(vc::PC.AverageRateCurve) = AverageRateCurve(
    convert_value_curve(vc.function_data),
    _optional_from_wire(vc.initial_input),
    _optional_from_wire(vc.input_at_zero),
)

# ── time-series FunctionData/ValueCurve: an `association_id` resolves to its
# `TimeSeriesKey` in the store bound for the import ───────────────────────────────

_time_series_key(id, what::AbstractString) =
    IS.get_time_series_key(_current_import_store(), _require(id, "$what.association_id"))

_optional_time_series_key(::_NoWireValue) = nothing
_optional_time_series_key(id::Integer) = IS.get_time_series_key(_current_import_store(), id)

convert_value_curve(fd::IC.TimeSeriesLinearFunctionData) =
    TimeSeriesFunctionData{LinearFunctionData}(
        _time_series_key(fd.association_id, "TimeSeriesLinearFunctionData"),
    )
convert_value_curve(fd::IC.TimeSeriesQuadraticFunctionData) =
    TimeSeriesFunctionData{QuadraticFunctionData}(
        _time_series_key(fd.association_id, "TimeSeriesQuadraticFunctionData"),
    )
convert_value_curve(fd::IC.TimeSeriesPiecewiseLinearData) =
    TimeSeriesFunctionData{PiecewiseLinearData}(
        _time_series_key(fd.association_id, "TimeSeriesPiecewiseLinearData"),
    )
convert_value_curve(fd::IC.TimeSeriesPiecewiseStepData) =
    TimeSeriesFunctionData{PiecewiseStepData}(
        _time_series_key(fd.association_id, "TimeSeriesPiecewiseStepData"),
    )

convert_value_curve(vc::PC.TimeSeriesInputOutputCurve) = TimeSeriesInputOutputCurve(
    convert_value_curve(vc.function_data),
    _optional_from_wire(vc.input_at_zero),
)
convert_value_curve(vc::PC.TimeSeriesIncrementalCurve) = TimeSeriesIncrementalCurve(
    convert_value_curve(vc.function_data),
    _optional_time_series_key(vc.initial_input_association_id),
    _optional_time_series_key(vc.input_at_zero_association_id),
)
convert_value_curve(vc::PC.TimeSeriesAverageRateCurve) = TimeSeriesAverageRateCurve(
    convert_value_curve(vc.function_data),
    _optional_time_series_key(vc.initial_input_association_id),
    _optional_time_series_key(vc.input_at_zero_association_id),
)

# oneOf wrappers — `PC.ValueCurve` and every field-specific wrapper the platform models
# generate for a curve-typed field (`PI.RetirementPotentialRetirementCost`, ...): unwrap to
# the concrete variant above.
convert_value_curve(w::IC.OneOfAPIModel) = convert_value_curve(w.value)

function convert_value_curve(x)
    return error(
        "convert_value_curve: no OpenAPI value-curve converter for $(nameof(typeof(x))) — " *
        "every value curve in the document must be converted, not skipped",
    )
end
_value_curve_optional(::_NoWireValue) = nothing
_value_curve_optional(po) = convert_value_curve(po)
# ── operational costs ────────────────────────────────────────────────────────
#
# `ThermalGenerationCost`, `StorageCost`, `RenewableGenerationCost`, `HydroGenerationCost`,
# and the `CostCurve`/`FuelCurve` (`ProductionVariableCostCurve`) pair nested inside them are
# covered. `SupplyTechnology.operation_costs` is typed as the abstract `PSY.OperationalCost`
# (not narrowed to these four), but on import it arrives wrapped in `PC.GenericOperationCost`,
# whose oneOf discriminator (`cost_type`) only resolves `HYDRO_GEN`/`RENEWABLE`/`THERMAL` —
# `LoadCost` is a real PSY cost type with a real PC wire struct, but
# its discriminator (`LOAD`) isn't in that oneOf, so `OpenAPI.from_json` can
# never produce it for this field; a converter for it would be unreachable dead code until
# `GenericOperationCost` is regenerated upstream in PowerOpenAPIModels/SiennaSchemas to add
# those branches. `MarketBidCost`/`ImportExportCost` have no PSY OpenAPI converters yet either.
# The reserve ORDC `variable` special-casing is PSY-only and does not apply here.
# `convert_cost`'s terminal fallback errors loudly on anything else rather than guessing.

"""
Required-field guard: dispatches on `Nothing` vs. anything else, per style (no
`isnothing(x) && ...` guards) — a required PO field read as `nothing` is malformed input.
"""
_require(::_NoWireValue, context::AbstractString) =
    error("convert_cost: $context is required and missing")
_require(x, ::AbstractString) = x

_power_units_marker(::_NoWireValue) =
    error("convert_cost: power_units is required and missing")
_power_units_marker(u::PC.UnitSystem) = _power_units_marker(u.value)
function _power_units_marker(s::AbstractString)
    s == "NATURAL_UNITS" && return NaturalUnit()
    return error(
        "convert_cost: power_units \"$s\" is not supported — a portfolio has no base " *
        "power, so its cost curves must be in NATURAL_UNITS",
    )
end

# ── vom_cost / startup_fuel_offtake: always a LINEAR InputOutputCurve ──────────

_as_linear_curve(curve::LinearCurve, ::AbstractString) = curve
_as_linear_curve(curve, context::AbstractString) = error(
    "convert_cost: $context must be a LINEAR InputOutputCurve, got " *
    "InputOutputCurve{$(typeof(get_function_data(curve)))}",
)

_vom_cost(::_NoWireValue) = LinearCurve(0.0)
_vom_cost(io::PC.InputOutputCurve) = _linear_curve_no_input_at_zero(io, "vom_cost")

_startup_fuel_offtake(::_NoWireValue) = LinearCurve(0.0)
_startup_fuel_offtake(io::PC.InputOutputCurve) =
    _linear_curve_no_input_at_zero(io, "startup_fuel_offtake")

"""
`vom_cost` / `startup_fuel_offtake` are canonically linear curves with no `input_at_zero`
(that is how PSY constructs them, and the export side cannot preserve it). The generated
`CostCurve`/`FuelCurve` OpenAPI models fill an omitted `vom_cost` with a default whose
`input_at_zero` is `0.0` — a spec-default artifact — so rebuild the canonical linear curve
(`input_at_zero = nothing`) rather than round-trip that zero.
"""
function _linear_curve_no_input_at_zero(io::PC.InputOutputCurve, context::AbstractString)
    curve = _as_linear_curve(convert_value_curve(io), context)
    return InputOutputCurve(get_function_data(curve))
end

# ── fuel_cost: a bare number, or (unimplemented) a time-series reference ──────

convert_cost(v::Real) = Float64(v)
convert_cost(v::AbstractString) = error(
    "convert_cost: a String variant (\"$v\") — a time-series reference — is not implemented",
)

# ── ProductionVariableCostCurve: CostCurve / FuelCurve ─────────────────────────

function convert_cost(c::PC.CostCurve)
    return CostCurve(;
        value_curve=convert_value_curve(_require(c.value_curve, "CostCurve.value_curve")),
        power_units=_power_units_marker(c.power_units),
        vom_cost=_vom_cost(c.vom_cost),
    )
end

# The fuel units a document can state (the schema's `FuelUnit` enum)
const WIRE_FUEL_UNITS = Dict("MMBTU" => MMBtu, "GJ" => u"GJ")

function _fuel_units(f::PC.FuelCurve)
    units = f.fuel_units.value
    haskey(WIRE_FUEL_UNITS, units) && return WIRE_FUEL_UNITS[units]
    throw(
        ArgumentError(
            "convert_cost: FuelCurve.fuel_units is $units; expected one of " *
            "$(join(sort!(collect(keys(WIRE_FUEL_UNITS))), ", "))",
        ),
    )
end

"""
`fuel_cost` and `fuel_cost_time_series` are exclusive: a fixed price, or the association id of
a price series, resolved against the store bound for the import.
"""
_fuel_cost_fields(fuel_cost, ::_NoWireValue) = (; fuel_cost=convert_cost(fuel_cost))
_fuel_cost_fields(::_NoWireValue, id::Integer) =
    (; fuel_cost_time_series=IS.get_time_series_key(_current_import_store(), id))
_fuel_cost_fields(_, _) = error(
    "convert_cost: a FuelCurve needs exactly one of fuel_cost and fuel_cost_time_series",
)

function convert_cost(f::PC.FuelCurve)
    return FuelCurve(;
        value_curve=convert_value_curve(_require(f.value_curve, "FuelCurve.value_curve")),
        power_units=_power_units_marker(f.power_units),
        fuel_units=_fuel_units(f),
        _fuel_cost_fields(f.fuel_cost, f.fuel_cost_time_series)...,
        startup_fuel_offtake=_startup_fuel_offtake(f.startup_fuel_offtake),
        vom_cost=_vom_cost(f.vom_cost),
    )
end

# oneOf ProductionVariableCostCurve wrapper: unwrap to the concrete variant above.
convert_cost(w::PC.ProductionVariableCostCurve) = convert_cost(w.value)

_optional_cost_curve(::_NoWireValue) = zero(CostCurve)
_optional_cost_curve(c::PC.CostCurve) = convert_cost(c)

# ── start_up: a bare number, or a multi-stage / charge-discharge breakdown ────

convert_cost(s::PC.StartUpStages) = (hot=s.hot, warm=s.warm, cold=s.cold)
convert_cost(w::PC.ThermalGenerationCostStartUp) = convert_cost(w.value)

convert_cost(s::PC.ChargeDischarge) = (charge=s.charge, discharge=s.discharge)
convert_cost(w::PC.StorageCostStartUp) = convert_cost(w.value)

# ── Operation-cost containers ──────────────────────────────────────────────

function convert_cost(po::PC.ThermalGenerationCost)
    return ThermalGenerationCost(;
        variable_operation_cost=convert_cost(
            _require(
                po.variable_operation_cost,
                "ThermalGenerationCost.variable_operation_cost",
            ),
        ),
        fixed=_or_default(po.fixed, 0.0),
        start_up=convert_cost(_require(po.start_up, "ThermalGenerationCost.start_up")),
        shut_down=_or_default(po.shut_down, 0.0),
    )
end

function convert_cost(po::PC.RenewableGenerationCost)
    return RenewableGenerationCost(;
        variable_operation_cost=convert_cost(
            _require(
                po.variable_operation_cost,
                "RenewableGenerationCost.variable_operation_cost",
            ),
        ),
        curtailment_cost=_optional_cost_curve(po.curtailment_cost),
        fixed=_or_default(po.fixed, 0.0),
    )
end

function convert_cost(po::PC.HydroGenerationCost)
    return HydroGenerationCost(;
        variable_operation_cost=convert_cost(
            _require(
                po.variable_operation_cost,
                "HydroGenerationCost.variable_operation_cost",
            ),
        ),
        fixed=_or_default(po.fixed, 0.0),
    )
end

function convert_cost(po::PC.HydroReservoirCost)
    return HydroReservoirCost(;
        level_shortage_cost=_or_default(po.level_shortage_cost, 0.0),
        level_surplus_cost=_or_default(po.level_surplus_cost, 0.0),
        spillage_cost=_or_default(po.spillage_cost, 0.0),
    )
end

function convert_cost(po::PC.StorageCost)
    return StorageCost(;
        charge_variable_cost=_optional_cost_curve(po.charge_variable_cost),
        discharge_variable_cost=_optional_cost_curve(po.discharge_variable_cost),
        fixed=_or_default(po.fixed, 0.0),
        start_up=convert_cost(_require(po.start_up, "StorageCost.start_up")),
        shut_down=_or_default(po.shut_down, 0.0),
        energy_shortage_cost=_or_default(po.energy_shortage_cost, 0.0),
        energy_surplus_cost=_or_default(po.energy_surplus_cost, 0.0),
    )
end

function convert_cost(po::PC.LoadCost)
    return LoadCost(;
        variable_operation_cost=convert_cost(
            _require(po.variable_operation_cost, "LoadCost.variable_operation_cost"),
        ),
        fixed=_or_default(po.fixed, 0.0),
    )
end

# oneOf GenericOperationCost wrapper: what `OpenAPI.from_json` produces for any
# `operation_costs` field, discriminated on `cost_type`. Unwrap to the concrete variant.
convert_cost(w::PC.GenericOperationCost) = convert_cost(w.value)

# Any other oneOf wrapper — the field-specific ones the platform models generate for a
# cost-typed field (`PI.SupplyTechnologyOperationCosts`, ...) — unwraps the same way.
convert_cost(w::IC.OneOfAPIModel) = convert_cost(w.value)

function convert_cost(po)
    return error(
        "convert_cost: no OpenAPI operational-cost converter for $(nameof(typeof(po))) — " *
        "every cost in the document must be converted, not skipped",
    )
end

# ── financial data ───────────────────────────────────────────────────────────

function convert_nested_data(po::PI.TechnologyFinancialData)
    return TechnologyFinancialData(;
        capital_recovery_period=po.capital_recovery_period,
        technology_base_year=po.technology_base_year,
        debt_fraction=po.debt_fraction,
        debt_rate=po.debt_rate,
        return_on_equity=po.return_on_equity,
        tax_rate=po.tax_rate,
        discount_rate=po.discount_rate,
        inflation_rate=po.inflation_rate,
        interest_rate=po.interest_rate,
    )
end

function convert_nested_data(po)
    return error(
        "convert_nested_data: no OpenAPI financial-data converter for " *
        "$(nameof(typeof(po))) — every financial data record must be converted, not skipped",
    )
end
# ── investment costs: CapitalCost / StorageCapitalCost / HydroCapitalCost ─────
#
# Nested cost structs that embed `ValueCurve`s, so unlike `TechnologyFinancialData`
# (scalar fields only) they recurse through `convert_value_curve`. `interconnection_cost`
# is schema-optional (defaults to 0.0), so an omitted PO value imports as 0.0.

convert_nested_data(w::IC.OneOfAPIModel) = convert_nested_data(w.value)

function convert_nested_data(po::PC.CapitalCost)
    return CapitalCost(;
        capital_cost=convert_value_curve(
            _require(po.capital_cost, "CapitalCost.capital_cost"),
        ),
        interconnection_cost=_or_default(po.interconnection_cost, 0.0),
    )
end
function convert_nested_data(po::PC.StorageCapitalCost)
    return StorageCapitalCost(;
        charge_capital_cost=convert_value_curve(
            _require(po.charge_capital_cost, "StorageCapitalCost.charge_capital_cost"),
        ),
        discharge_capital_cost=convert_value_curve(
            _require(
                po.discharge_capital_cost,
                "StorageCapitalCost.discharge_capital_cost",
            ),
        ),
        energy_capital_cost=convert_value_curve(
            _require(po.energy_capital_cost, "StorageCapitalCost.energy_capital_cost"),
        ),
        interconnection_cost=_or_default(po.interconnection_cost, 0.0),
    )
end
function convert_nested_data(po::PC.HydroCapitalCost)
    return HydroCapitalCost(;
        turbine_capital_cost=convert_value_curve(
            _require(po.turbine_capital_cost, "HydroCapitalCost.turbine_capital_cost"),
        ),
        reservoir_capital_cost=_or_default(
            _value_curve_optional(po.reservoir_capital_cost),
            LinearCurve(0.0),
        ),
        pump_capital_cost=_or_default(
            _value_curve_optional(po.pump_capital_cost),
            LinearCurve(0.0),
        ),
        interconnection_cost=_or_default(po.interconnection_cost, 0.0),
    )
end
# ── capacity bounds: a MinMax, or a per-topology map of MinMax ────────────────
#
# The platform model wraps the value in a field-specific AnyOf struct whose `.value` is
# either a `PC.MinMax` or a `Dict{String, PC.MinMax}`. In the map case the string keys are
# base-system topology ids, so they resolve to the `PSY.Topology` component through `refs`
# (seeded from the base system). A nullable bound omitted on the wire imports as the default.

_capacity_bound_from_po(::_NoWireValue, ::OpenAPIRefs) = (min=0.0, max=1e8)
_capacity_bound_from_po(po, refs::OpenAPIRefs) = _capacity_bound_value(po.value, refs)

# One `(min, max)` pair, from either the typed wire struct or the `Dict{String,Any}` that
# `OpenAPI.from_json` leaves an AnyOf value as.
_minmax_nt(v::PC.MinMax) = (min=Float64(v.min), max=Float64(v.max))
_minmax_nt(v::AbstractDict) = (min=Float64(v["min"]), max=Float64(v["max"]))

# Upstream ambiguity (PowerOpenAPIModels / SiennaSchemas): `MinMax`'s schema leaves `min` and
# `max` optional and allows additional properties, so a per-topology map is valid against both
# `oneOf` members and the generated decoder — which takes the first match — reads it back as a
# `MinMax` with no `min`/`max` and the map in `additional_properties`. Recognise that shape
# rather than reading `Absent` bounds; a `MinMax` missing only one bound still errors.
_capacity_bound_value(x::PC.MinMax, refs::OpenAPIRefs) =
    _capacity_bound_value(x, x.min, x.max, refs)
_capacity_bound_value(x::PC.MinMax, ::IC.Absent, ::IC.Absent, refs::OpenAPIRefs) =
    _capacity_bound_value(x.additional_properties, refs)
_capacity_bound_value(x::PC.MinMax, ::Any, ::Any, ::OpenAPIRefs) = _minmax_nt(x)
# The per-topology member of the bound's `oneOf`: its map lives in `additional_properties`.
_capacity_bound_value(x::PC.MinMaxByKey, refs::OpenAPIRefs) =
    _capacity_bound_value(x.additional_properties, refs)
# A plain MinMax deserializes to a dict keyed `"min"`/`"max"`; a per-topology map is keyed by
# base-system topology ids (integer strings). Distinguish the two by their keys.
function _capacity_bound_value(d::AbstractDict, refs::OpenAPIRefs)
    (haskey(d, "min") && haskey(d, "max")) && return _minmax_nt(d)
    return Dict{PSY.Topology, MinMax}(
        resolve_ref(refs, parse(Int, string(k)), PSY.Topology) => _minmax_nt(v) for
        (k, v) in d
    )
end
