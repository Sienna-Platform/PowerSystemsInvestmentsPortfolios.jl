# A portfolio with every serialized facet is written to each on-disk form (directory, `.json`
# document, `.snp` archive) and read back.

function _build_roundtrip_portfolio()
    port = Portfolio(; name="roundtrip_portfolio", description="round-trip case")

    # Base system with a bus, so the base_system/ sidecar round-trips.
    base_sys = PSIP.get_base_system(port)
    ref_bus = ACBus(nothing)
    PSY.set_name!(ref_bus, "ref_bus")
    PSY.set_bustype!(ref_bus, ACBusTypes.REF)
    PSY.add_component!(base_sys, ref_bus)

    zone = PSY.Area(; input_basis=u"CU", name="zone1", base_power=100.0)
    PSIP.add_topology!(port, zone)

    gen = SupplyTechnology{ThermalStandard}(;
        name="gen1",
        region=[zone],
        available=true,
        power_systems_type=string(nameof(ThermalStandard)),
        financial_data=TechnologyFinancialData(;
            capital_recovery_period=30,
            technology_base_year=2025,
            debt_fraction=0.5,
            debt_rate=0.07,
            return_on_equity=0.1,
            tax_rate=0.257,
            discount_rate=0.07,
            inflation_rate=0.03,
            interest_rate=0.05,
        ),
        operation_costs=ThermalGenerationCost(;
            variable_operation_cost=zero(CostCurve),
            fixed=0.0,
            start_up=0.0,
            shut_down=0.0,
        ),
    )
    PSIP.add_technology!(port, gen)

    # The membership round-trips through the requirements_associations table.
    req = MaximumCapacityRequirements(; name="max_cap", available=true, target_year=2030)
    PSIP.add_requirement!(port, req)
    PSIP.set_requirements!(gen, [req])

    PSIP.add_supplemental_attribute!(
        port,
        gen,
        ExistingDevices(; existing_devices=["gen1"]),
    )

    timestamps =
        collect(DateTime("2024-01-01T00:00:00"):Hour(1):DateTime("2024-01-01T23:00:00"))
    ts =
        SingleTimeSeries(; data=TimeArray(timestamps, collect(1.0:24.0)), name="cap_factor")
    PSIP.add_time_series!(port, gen, ts; features=Dict("year" => "2024", "rep_day" => 1))

    schedule = InvestmentScheduleResults(
        Dict(
            (Date("2030-01-01"), Date("2034-12-01")) =>
                Dict((SupplyTechnology{ThermalStandard}, "gen1") => 123.45),
        ),
    )
    PSIP.set_investment_schedule!(port, schedule)

    return port
end

function _check_roundtrip_portfolio(port2)
    @test PSIP.get_name(port2) == "roundtrip_portfolio"
    @test PSIP.get_description(port2) == "round-trip case"

    # The region is resolved against the re-read base system.
    gen2 = PSIP.get_technology(SupplyTechnology{ThermalStandard}, port2, "gen1")
    @test gen2 !== nothing
    @test only(PSIP.get_region(gen2)) ===
          PSY.get_component(PSY.Area, PSIP.get_base_system(port2), "zone1")

    fd2 = PSIP.get_financial_data(gen2)
    @test PSIP.get_discount_rate(fd2) == 0.07
    @test PSIP.get_inflation_rate(fd2) == 0.03
    @test PSIP.get_interest_rate(fd2) == 0.05

    req2 = PSIP.get_requirement(MaximumCapacityRequirements, port2, "max_cap")
    @test req2 !== nothing
    @test PSIP.has_requirement(gen2, req2)

    attrs = collect(IS.get_supplemental_attributes(ExistingDevices, gen2))
    @test length(attrs) == 1
    @test attrs[1].existing_devices == ["gen1"]

    ts_list = collect(IS.get_time_series_multiple(port2))
    @test length(ts_list) == 1
    @test TimeSeries.values(IS.get_data(ts_list[1])) == collect(1.0:24.0)

    sched2 = PSIP.get_investment_schedule(port2)
    @test sched2 !== nothing
    key = (Date("2030-01-01"), Date("2034-12-01"))
    @test haskey(sched2.results, key)
    @test sched2.results[key][(SupplyTechnology{ThermalStandard}, "gen1")] == 123.45

    bsys2 = PSIP.get_base_system(port2)
    @test bsys2 isa PSY.System
    @test any(b -> PSY.get_name(b) == "ref_bus", PSY.get_components(ACBus, bsys2))
    return
end

@testset "OpenAPI document round-trip (to_file/from_file)" begin
    port = _build_roundtrip_portfolio()

    mktempdir() do dir
        # Directory form: the base system in PSY's directory form beside the document.
        bundle = joinpath(dir, "case")
        PSIP.to_file(port, bundle; force=true)
        @test isfile(joinpath(bundle, "portfolio.json"))
        @test isfile(joinpath(bundle, "time_series.h5"))
        @test !isfile(joinpath(bundle, "time_series.h5.sqlite"))
        @test isdir(joinpath(bundle, "base_system"))
        _check_roundtrip_portfolio(PSIP.from_file(bundle))

        # Document form: every member on the document's stem, no catalog.
        document = joinpath(dir, "case.json")
        PSIP.to_file(port, document; force=true)
        @test isfile(joinpath(dir, "case.h5"))
        @test !isfile(joinpath(dir, "case.h5.sqlite"))
        @test isfile(joinpath(dir, "case_base_system.json"))
        _check_roundtrip_portfolio(PSIP.from_file(document))

        # Archive form: one file, readable whether or not the store is read-only.
        archive = joinpath(dir, "case.snp")
        PSIP.to_file(port, archive; force=true)
        @test isfile(archive)
        _check_roundtrip_portfolio(PSIP.from_file(archive))
        _check_roundtrip_portfolio(PSIP.from_file(archive; time_series_read_only=true))

        @test_throws IS.DataFormatError PSIP.to_file(port, document)
        @test_throws ErrorException PSIP.to_file(port, joinpath(dir, "case.txt"))
        @test_throws IS.DataFormatError PSIP.from_file(joinpath(dir, "case.txt"))
    end
end

@testset "a retrofit attribute shared by two technologies round trips" begin
    mktempdir() do dir
        path = joinpath(dir, "retrofit.snp")
        PSIP.to_file(build_portfolio(), path; force=true)
        portfolio = PSIP.from_file(path)
        source =
            get_technology(SupplyTechnology{ThermalStandard}, portfolio, "cheap_thermal")
        retrofit = only(PSIP.get_supplemental_attributes(RetrofitPotential, source))
        @test get_retrofit_efficiency(retrofit) == 0.9
        @test Set(PSIP.get_name.(get_associated_technologies(portfolio, retrofit))) ==
              Set(["cheap_thermal", "expensive_thermal"])
    end
end

@testset "documents are stamped with, and checked against, the schema version" begin
    port = _build_roundtrip_portfolio()
    mktempdir() do dir
        path = joinpath(dir, "stamped.json")
        PSIP.to_file(port, path; force=true)
        raw = JSON3.read(read(path, String), Dict)
        @test occursin(r"^\d+\.\d+\.\d+$", raw["schema_version"])

        rewrite(doc) = open(io -> JSON3.write(io, doc), path, "w")
        # A document from another compatibility line is refused before anything is decoded.
        rewrite(merge(raw, Dict("schema_version" => "99.0.0")))
        @test_throws PSIP.IC.SchemaVersionError PSIP.from_file(path)
        # So is one with no stamp at all: it predates versioning and must be regenerated.
        rewrite(delete!(copy(raw), "schema_version"))
        @test_throws PSIP.IC.SchemaVersionError PSIP.from_file(path)
    end
end

@testset "colocated subcomponents are masked, and re-masked on read" begin
    port = _build_roundtrip_portfolio()
    zone = PSY.get_component(PSY.Area, PSIP.get_base_system(port), "zone1")
    gen = PSIP.get_technology(SupplyTechnology{ThermalStandard}, port, "gen1")
    financial_data = PSIP.get_financial_data(gen)
    # Not attached to the portfolio: adding the colocated technology adds it masked.
    battery = StorageTechnology{PSY.EnergyReservoirStorage}(;
        name="battery",
        region=[zone],
        available=true,
        power_systems_type="EnergyReservoirStorage",
        financial_data=financial_data,
    )
    colocated = ColocatedSupplyStorageTechnology{PSY.ThermalStandard}(;
        name="colocated",
        financial_data=financial_data,
        power_systems_type="ThermalStandard",
        operation_costs_inverter=CostCurve(LinearCurve(0.8)),
        inverter_efficiency=0.96,
        inverter_supply_ratio=1.0,
        capital_costs_inverter=PSIP.CapitalCost(LinearCurve(70.0), 0.0),
        region=[zone],
        supply_technology=gen,
        storage_technology=battery,
    )
    PSIP.add_technology!(port, colocated)

    function check_masked(p)
        owner = PSIP.get_technology(
            ColocatedSupplyStorageTechnology{ThermalStandard},
            p,
            "colocated",
        )
        supply, storage = PSIP.get_subcomponents(owner)
        @test PSIP.get_name(supply) == "gen1" && PSIP.get_name(storage) == "battery"
        @test PSIP.is_masked(supply, p) && PSIP.is_masked(storage, p)
        # Out of the portfolio's own enumeration ...
        @test isnothing(PSIP.get_technology(SupplyTechnology{ThermalStandard}, p, "gen1"))
        @test collect(PSIP.get_technologies(Technology, p)) == [owner]
        # ... but still holding everything that was attached to them.
        @test length(collect(IS.get_supplemental_attributes(ExistingDevices, supply))) == 1
        @test length(collect(IS.get_time_series_multiple(supply))) == 1
        @test PSIP.get_name.(PSIP.get_requirements(supply)) == ["max_cap"]
        return
    end
    check_masked(port)

    mktempdir() do dir
        for path in joinpath.(dir, ("owned", "owned.json", "owned.snp"))
            PSIP.to_file(port, path; force=true)
            check_masked(PSIP.from_file(path))
        end
        # The document writes owned technologies as ordinary rows and records no mask state.
        raw = read(joinpath(dir, "owned.json"), String)
        @test !occursin("mask", lowercase(raw))
        @test length(JSON3.read(raw, Dict)["components"]["SupplyTechnology"]) == 1
    end
end

@testset "time series capital cost curves round trip" begin
    port = build_portfolio()
    thermal_type = SupplyTechnology{ThermalStandard}
    thermals = [
        PSIP.get_technology(thermal_type, port, name) for
        name in ("cheap_thermal", "expensive_thermal")
    ]
    wind = PSIP.get_technology(SupplyTechnology{RenewableDispatch}, port, "wind")
    storage =
        PSIP.get_technology(StorageTechnology{EnergyReservoirStorage}, port, "test_storage")
    series(name, data) = SingleTimeSeries(;
        name=name,
        data=TimeArray([DateTime(2030), DateTime(2035)], data),
        resolution=Year(5),
    )

    # One series shared by two technologies
    keys = PSIP.add_time_series!(
        port,
        thermals,
        series("capital_cost", LinearFunctionData.([1.2e6, 1.0e6])),
    )
    for (thermal, key) in zip(thermals, keys)
        PSIP.set_capital_costs!(thermal, PSIP.CapitalCost(TimeSeriesLinearCurve(key), 35.0))
    end
    key = PSIP.add_time_series!(
        port,
        wind,
        series(
            "capital_cost",
            [
                PiecewiseStepData([0.0, 50.0, 150.0], [1.0e6, 1.6e6]),
                PiecewiseStepData([0.0, 50.0, 150.0], [0.8e6, 1.3e6]),
            ],
        ),
    )
    PSIP.set_capital_costs!(
        wind,
        PSIP.CapitalCost(TimeSeriesPiecewiseIncrementalCurve(key, nothing), 0.0),
    )
    key = PSIP.add_time_series!(
        port,
        storage,
        series("discharge_capital_cost", LinearFunctionData.([2.0e5, 1.0e5])),
    )
    PSIP.set_capital_costs!(
        storage,
        PSIP.StorageCapitalCost(;
            charge_capital_cost=LinearCurve(0.0),
            discharge_capital_cost=TimeSeriesLinearCurve(key),
            energy_capital_cost=LinearCurve(25.0),
            interconnection_cost=0.0,
        ),
    )

    cases = (
        (thermal_type, "cheap_thermal", c -> PSIP.get_capital_cost(c, u"NU")),
        (thermal_type, "expensive_thermal", c -> PSIP.get_capital_cost(c, u"NU")),
        (SupplyTechnology{RenewableDispatch}, "wind", c -> PSIP.get_capital_cost(c, u"NU")),
        (
            StorageTechnology{EnergyReservoirStorage},
            "test_storage",
            c -> PSIP.get_discharge_capital_cost(c, u"NU"),
        ),
    )
    function resolved_curves(p)
        return map(cases) do (type, name, getter)
            technology = PSIP.get_technology(type, p, name)
            curve = getter(PSIP.get_capital_costs(technology))
            return (
                typeof(curve),
                [
                    get_function_data(
                        IS.build_static_curve(curve, technology, DateTime(year)),
                    ) for year in (2030, 2035)
                ],
            )
        end
    end
    before = resolved_curves(port)
    mktempdir() do dir
        for path in joinpath.(dir, ("curves", "curves.json", "curves.snp"))
            PSIP.to_file(port, path; force=true)
            @test resolved_curves(PSIP.from_file(path)) == before
        end
    end
end

@testset "time series operating cost curves round trip" begin
    port = build_portfolio()
    thermal_type = SupplyTechnology{ThermalStandard}
    cheap = PSIP.get_technology(thermal_type, port, "cheap_thermal")
    expensive = PSIP.get_technology(thermal_type, port, "expensive_thermal")
    storage =
        PSIP.get_technology(StorageTechnology{EnergyReservoirStorage}, port, "test_storage")
    series(technology, name, data) = PSIP.add_time_series!(
        port,
        technology,
        SingleTimeSeries(;
            name=name,
            data=TimeArray([DateTime(2030), DateTime(2035)], data),
            resolution=Year(5),
        ),
    )
    thermal_cost(curve) = ThermalGenerationCost(;
        variable_operation_cost=curve,
        fixed=1.0,
        start_up=0.0,
        shut_down=0.0,
    )

    PSIP.set_operation_costs!(
        cheap,
        thermal_cost(
            FuelCurve(
                TimeSeriesLinearCurve(
                    series(cheap, "heat_rate", LinearFunctionData.([10.0, 8.0])),
                ),
                PSIP.MMBtu,
                series(cheap, "fuel_price", [3.0, 4.0]),
                LinearCurve(20.0),
                LinearCurve(1.5),
            ),
        ),
    )
    PSIP.set_operation_costs!(
        expensive,
        thermal_cost(
            CostCurve(
                TimeSeriesPiecewiseIncrementalCurve(
                    series(
                        expensive,
                        "variable_cost",
                        [
                            PiecewiseStepData([0.0, 100.0, 200.0], [20.0, 25.0]),
                            PiecewiseStepData([0.0, 100.0, 200.0], [16.0, 30.0]),
                        ],
                    ),
                    nothing,
                ),
            ),
        ),
    )
    storage_cost = PSIP.get_operation_costs(storage, u"NU")
    set_charge_variable_cost!(
        storage_cost,
        CostCurve(
            TimeSeriesLinearCurve(
                series(storage, "charge_cost", LinearFunctionData.([1.0, 2.0])),
            ),
        ),
    )
    PSIP.set_operation_costs!(storage, storage_cost)

    resolve(curve, technology) = [
        get_function_data(IS.build_static_curve(curve, technology, DateTime(year))) for
        year in (2030, 2035)
    ]
    function resolved_costs(p)
        cheap_thermal = PSIP.get_technology(thermal_type, p, "cheap_thermal")
        cheap_curve =
            get_variable_operation_cost(PSIP.get_operation_costs(cheap_thermal, PSIP.MMBtu))
        expensive_thermal = PSIP.get_technology(thermal_type, p, "expensive_thermal")
        expensive_curve =
            get_variable_operation_cost(PSIP.get_operation_costs(expensive_thermal, u"NU"))
        battery = PSIP.get_technology(
            StorageTechnology{EnergyReservoirStorage},
            p,
            "test_storage",
        )
        charge_curve = get_charge_variable_cost(PSIP.get_operation_costs(battery, u"NU"))
        return (
            resolve(get_value_curve(cheap_curve), cheap_thermal),
            IS.get_time_series_values(
                cheap_thermal,
                get_fuel_cost_time_series(cheap_curve),
            ),
            IS.get_startup_fuel_offtake(cheap_curve),
            get_vom_cost(cheap_curve),
            resolve(get_value_curve(expensive_curve), expensive_thermal),
            resolve(get_value_curve(charge_curve), battery),
        )
    end
    before = resolved_costs(port)
    mktempdir() do dir
        for path in joinpath.(dir, ("costs", "costs.json", "costs.snp"))
            PSIP.to_file(port, path; force=true)
            @test resolved_costs(PSIP.from_file(path)) == before
        end
    end
end

# Tests the converters: a type that only holds defaults hides converter bugs, so the fixture
# holds every document and attribute type with each value shape it can take.

"""
The 5-bus portfolio, extended with every document type it does not hold and with the value
variants it only holds at their defaults.
"""
function _build_wide_roundtrip_portfolio()
    portfolio = build_portfolio()
    base = PSIP.get_base_system(portfolio)
    zone_1 = PSY.get_component(PSY.Area, base, "Zone_1")
    zone_2 = PSY.get_component(PSY.Area, base, "Zone_2")
    buses = sort!(collect(PSY.get_components(PSY.ACBus, base)); by=PSY.get_name)
    thermal = PSIP.get_technology(
        SupplyTechnology{PSY.ThermalStandard},
        portfolio,
        "cheap_thermal",
    )
    storage = first(PSIP.get_technologies(StorageTechnology, portfolio))
    financial_data = PSIP.get_financial_data(thermal)
    region = PSIP.get_region(thermal)

    # Multi-fuel thermal: FuelCurve cost (in GJ), multi-stage start-up, populated cofire maps,
    # per-topology capacity bounds, non-default compounds and enum.
    multifuel = SupplyTechnology{PSY.ThermalStandard}(;
        name="rt_multifuel",
        power_systems_type="ThermalStandard",
        region=[zone_1, zone_2],
        prime_mover_type=PrimeMovers.CC,
        fuel=[ThermalFuels.COAL, ThermalFuels.NATURAL_GAS],
        cofire_start_limits=Dict(
            ThermalFuels.COAL => (min=0.1, max=0.6),
            ThermalFuels.NATURAL_GAS => (min=0.2, max=0.9),
        ),
        cofire_level_limits=Dict(ThermalFuels.COAL => (min=0.0, max=0.5)),
        capital_costs=PSIP.CapitalCost(LinearCurve(1200.0), 35.0),
        operation_costs=ThermalGenerationCost(;
            variable_operation_cost=FuelCurve(LinearCurve(9.5), u"GJ", 3.25),
            fixed=4.0,
            start_up=(hot=1.0, warm=2.0, cold=3.0),
            shut_down=1.5,
        ),
        unit_size=120.0,
        capacity_limits=Dict{PSY.Topology, PSIP.MinMax}(
            zone_1 => (min=0.0, max=500.0),
            zone_2 => (min=10.0, max=250.0),
        ),
        outage_factor=(planned=0.04, forced=0.02),
        min_generation_fraction=0.3,
        ramp_limits=(up=0.5, down=0.4),
        time_limits=(up=4.0, down=2.0),
        start_fuel_mmbtu_per_mw=1.7,
        lifetime=40,
        # Rates differ from the other technologies', so each one's own rates round trip.
        financial_data=TechnologyFinancialData(;
            capital_recovery_period=25,
            technology_base_year=2023,
            debt_fraction=0.4,
            debt_rate=0.06,
            return_on_equity=0.12,
            tax_rate=0.21,
            discount_rate=0.09,
            inflation_rate=0.015,
            interest_rate=0.045,
        ),
    )
    PSIP.add_technology!(portfolio, multifuel)

    # Renewable with a non-zero curtailment cost (the zero one is omitted on the wire).
    renewable = SupplyTechnology{PSY.RenewableDispatch}(;
        name="rt_renewable_curtailed",
        power_systems_type="RenewableDispatch",
        region=region,
        prime_mover_type=PrimeMovers.WT,
        operation_costs=RenewableGenerationCost(;
            variable_operation_cost=CostCurve(LinearCurve(0.5)),
            curtailment_cost=CostCurve(LinearCurve(7.0)),
            fixed=1.0,
        ),
        financial_data=financial_data,
    )
    PSIP.add_technology!(portfolio, renewable)

    # Storage with every nullable / optional field set — the counterpart of the fixture's own
    # storage, which leaves them unset.
    storage_set = StorageTechnology{PSY.EnergyReservoirStorage}(;
        name="rt_storage_optionals",
        region=region,
        available=true,
        power_systems_type="EnergyReservoirStorage",
        storage_tech=StorageTech.LIB,
        capital_costs=PSIP.StorageCapitalCost(
            LinearCurve(1.0),
            LinearCurve(2.0),
            LinearCurve(3.0),
            4.0,
        ),
        operation_costs=StorageCost(;
            charge_variable_cost=CostCurve(LinearCurve(2.0)),
            discharge_variable_cost=CostCurve(LinearCurve(3.0)),
            fixed=1.0,
            start_up=(charge=0.5, discharge=0.7),
            shut_down=0.2,
            energy_shortage_cost=100.0,
            energy_surplus_cost=10.0,
        ),
        min_discharge_fraction=0.1,
        unit_size_charge=5.0,
        unit_size_discharge=6.0,
        unit_size_energy=20.0,
        capacity_limits_charge=Dict{PSY.Topology, PSIP.MinMax}(
            zone_1 => (min=0.0, max=80.0),
        ),
        duration_limits=(min=1.0, max=8.0),
        efficiency=(in=0.95, out=0.9),
        storage_level_limits=(min=0.1, max=0.9),
        losses=0.01,
        lifetime=15,
        financial_data=financial_data,
    )
    PSIP.add_technology!(portfolio, storage_set)

    # Pumped hydro with every field off its default, including per-topology capacity bounds.
    hydro = HydroTechnology{PSY.HydroPumpTurbine}(;
        name="rt_hydro_pumped",
        region=region,
        available=true,
        power_systems_type="HydroPumpTurbine",
        prime_mover_type=PrimeMovers.PS,
        capital_costs=PSIP.HydroCapitalCost(
            LinearCurve(900.0),
            LinearCurve(25.0),
            LinearCurve(100.0),
            4.0,
        ),
        operation_costs=HydroGenerationCost(;
            variable_operation_cost=CostCurve(LinearCurve(2.0)),
            fixed=1.5,
        ),
        reservoir_costs=HydroReservoirCost(;
            level_shortage_cost=100.0,
            level_surplus_cost=10.0,
            spillage_cost=5.0,
        ),
        unit_size=50.0,
        unit_size_reservoir=200.0,
        unit_size_pump=40.0,
        capacity_limits=Dict{PSY.Topology, PSIP.MinMax}(zone_1 => (min=0.0, max=300.0)),
        outage_factor=(planned=0.05, forced=0.02),
        min_outflow_fraction=0.1,
        ramp_limits=(up=2.0, down=3.0),
        reservoir_duration_limits=(min=240.0, max=720.0),
        reservoir_level_limits=(min=0.1, max=0.9),
        initial_reservoir_level=0.5,
        pump_capacity_ratio=0.8,
        pump_efficiency=0.85,
        lifetime=60,
        financial_data=financial_data,
    )
    PSIP.add_technology!(portfolio, hydro)

    PSIP.add_technology!(
        portfolio,
        HydroTechnology{PSY.HydroTurbine}(;
            name="rt_hydro_turbine",
            region=region,
            power_systems_type="HydroTurbine",
            capital_costs=PSIP.HydroCapitalCost(;
                turbine_capital_cost=LinearCurve(1200.0),
                interconnection_cost=3.0,
            ),
            financial_data=financial_data,
        ),
    )

    # Demand types with non-default curves from every value-curve family.
    PSIP.add_technology!(
        portfolio,
        DemandSideTechnology{PSY.PowerLoad}(;
            name="rt_demand_side",
            available=true,
            power_systems_type="PowerLoad",
            region=region,
            capacity_limits=(min=10.0, max=300.0),
            unit_size=25.0,
            capital_costs=PSIP.CapitalCost(LinearCurve(900.0), 12.0),
            operation_costs=PSY.LoadCost(CostCurve(LinearCurve(2.0)), 15.0),
            min_power=0.2,
            ramp_limits=(up=1.5, down=2.5),
            technology_efficiency=50.0,
            price_per_unit=PSY.QuadraticCurve(0.1, 2.0, 0.0),
            lifetime=25,
            financial_data=financial_data,
        ),
    )
    PSIP.add_technology!(
        portfolio,
        ProjectedDemand{PSY.PowerLoad}(;
            financial_data=financial_data,
            name="rt_projected_demand",
            power_systems_type="PowerLoad",
            region=region,
            peak_demand_mw=25.0,
            construction_year=2031,
            growth_rate=0.02,
            conformity=PSY.LoadConformity.CONFORMING,
            max_demand_curtailment=0.1,
            curtailment_cost=PSY.PiecewiseIncrementalCurve(
                0.0,
                [0.0, 0.05, 0.1],
                [200.0, 500.0],
            ),
            value_of_lost_load=9000.0,
            flexible_fraction=0.3,
            max_demand_delay=240.0,
            max_demand_advance=120.0,
            shift_efficiency=0.92,
            shift_cost=LinearCurve(4.5),
        ),
    )

    # One of the two document types the 5-bus portfolio does not hold at all; the other, the
    # colocated technology, is added last (below).
    PSIP.add_technology!(
        portfolio,
        NodalHVDCTransportTechnology{PSY.ACBranch}(;
            name="rt_hvdc",
            start_node=buses[1],
            end_node=buses[2],
            capacity_limits=(min=0.0, max=400.0),
            unit_size=50.0,
            line_loss=LinearCurve(0.03),
            financial_data=financial_data,
            power_systems_type="ACBranch",
            available=true,
        ),
    )

    # Supplemental attributes: populated string-keyed maps, a non-default retrofit, and an
    # empty device list — on several owners, so attribute ids land among the topology ids.
    retirement = first(IS.get_supplemental_attributes(RetirementPotential, thermal))
    PSIP.set_planned_retirement_year!(retirement, Dict("unit_a" => 2035))
    PSIP.set_build_year!(retirement, Dict("unit_a" => 1990, "unit_b" => 2001))
    PSIP.add_supplemental_attribute!(
        portfolio,
        multifuel,
        RetrofitPotential(;
            eligible_generators=["unit_a", "unit_b"],
            retrofit_efficiency=0.85,
            retrofit_cost=PSY.QuadraticCurve(0.01, 5.0, 2.0),
        ),
    )
    PSIP.add_supplemental_attribute!(
        portfolio,
        storage_set,
        ExistingDevices(; existing_devices=String[]),
    )

    # Requirement memberships across technology families.
    tax = PSIP.get_requirement(CarbonTax, portfolio, "test_tax")
    cap = PSIP.get_requirement(CarbonCaps, portfolio, "test_cap")
    crm = PSIP.get_requirement(CapacityReserveMargin, portfolio, "test_crm")
    PSIP.set_requirements!(thermal, [tax, cap])
    PSIP.set_requirements!(multifuel, [tax, crm])
    PSIP.set_requirements!(storage, [crm])
    PSIP.set_requirements!(storage_set, [crm])

    # Time series on more owner types than the fixture's supply technologies.
    timestamps =
        collect(DateTime("2030-01-01T00:00:00"):Hour(1):DateTime("2030-01-01T23:00:00"))
    for (owner, name) in ((storage_set, "rt_storage_ts"), (renewable, "rt_renewable_ts"))
        PSIP.add_time_series!(
            portfolio,
            owner,
            SingleTimeSeries(; data=TimeArray(timestamps, rand(24)), name=name);
            features=Dict("year" => "2030", "rep_day" => 1),
        )
    end

    PSIP.set_investment_schedule!(
        portfolio,
        InvestmentScheduleResults(
            Dict(
                (Date("2030-01-01"), Date("2034-12-31")) => Dict(
                    (SupplyTechnology{PSY.ThermalStandard}, "rt_multifuel") => 120.0,
                    (
                        StorageTechnology{PSY.EnergyReservoirStorage},
                        "rt_storage_optionals",
                    ) => (power=10.0, energy=40.0),
                ),
            ),
        ),
    )

    # Added last: it masks the supply and storage it owns, and attributes cannot be added to a
    # masked technology, so theirs are attached above.
    PSIP.add_technology!(
        portfolio,
        ColocatedSupplyStorageTechnology{PSY.RenewableDispatch}(;
            name="rt_colocated",
            financial_data=financial_data,
            power_systems_type="RenewableDispatch",
            operation_costs_inverter=CostCurve(LinearCurve(0.8)),
            inverter_efficiency=0.96,
            inverter_supply_ratio=1.0,
            capital_costs_inverter=PSIP.CapitalCost(LinearCurve(70.0), 0.0),
            available=true,
            region=region,
            supply_technology=renewable,
            storage_technology=storage_set,
        ),
    )
    return portfolio
end

"""
Every `to_openapi` payload of `T` in `portfolio`, as plain JSON keyed by id.
"""
function _roundtrip_payloads(portfolio, ::Type{T}) where {T}
    refs = PSIP._build_export_refs(portfolio)
    components = if T <: IS.SupplementalAttribute
        IS.get_supplemental_attributes(T, portfolio.data)
    else
        collect(PSIP._plan_components(portfolio, T))
    end
    return Dict(
        IS.get_id(c) =>
            JSON3.read(JSON3.write(PSIP.IC.encode(PSIP.to_openapi(c, refs))), Dict) for
        c in components
    )
end

"""
Ids of the technologies visible in the portfolio's own enumeration, and of the masked ones.
"""
_roundtrip_live_ids(portfolio) =
    Set(IS.get_id(t) for t in PSIP.get_technologies(Technology, portfolio))
_roundtrip_masked_ids(portfolio) =
    Set(IS.get_id(t) for t in PSIP.get_masked_technologies(Technology, portfolio))

"""
Each technology's requirement memberships, by technology id, as requirement names — masked
technologies included.
"""
_roundtrip_memberships(portfolio) = Dict(
    IS.get_id(t) => Set(PSIP.get_name.(PSIP.get_requirements(t))) for
    t in PSIP._all_technologies(Technology, portfolio) if PSIP.supports_requirements(t)
)

"""
Every time series in `portfolio` as a sorted `(owner id, name, values)` list — a multiset, so
same-name series attached under different features stay distinct by their values.
"""
_roundtrip_time_series(portfolio) = sort!(
    [
        (IS.get_id(t), IS.get_name(ts), TimeSeries.values(IS.get_data(ts))) for
        t in PSIP._all_technologies(Technology, portfolio) for
        ts in IS.get_time_series_multiple(t)
    ];
    by=string,
)

# A document stores installations as an object, so the key order of a NamedTuple does not
# survive a round trip. Compare them as Dicts.
_roundtrip_installations(x::NamedTuple) = Dict(pairs(x))
_roundtrip_installations(x) = x

function _roundtrip_schedule(portfolio)
    results = PSIP.get_investment_schedule(portfolio).results
    return Dict(
        period =>
            Dict(key => _roundtrip_installations(value) for (key, value) in capacities) for
        (period, capacities) in results
    )
end

function _check_wide_roundtrip(before, after, form)
    for (T, key) in vcat(PSIP.DOCUMENT_PLAN, PSIP.SUPPLEMENTAL_ATTRIBUTE_PLAN)
        payloads = _roundtrip_payloads(before, T)
        payloads2 = _roundtrip_payloads(after, T)
        # Coverage: a type the fixture does not hold is not exercised at all.
        @test !isempty(payloads)
        isempty(payloads) && @error "wide round-trip fixture holds no $key"
        @test keys(payloads2) == keys(payloads)
        for (id, payload) in payloads
            payload2 = get(payloads2, id, nothing)
            @test payload2 == payload
            payload2 == payload ||
                @error "$key id=$id changed across the $form round trip" payload payload2
        end
    end
    # Mask state is not in the document; it is re-derived from the colocated technology's
    # references, and must come back exactly.
    @test !isempty(_roundtrip_masked_ids(before))
    @test _roundtrip_masked_ids(after) == _roundtrip_masked_ids(before)
    @test _roundtrip_live_ids(after) == _roundtrip_live_ids(before)
    @test _roundtrip_memberships(after) == _roundtrip_memberships(before)
    @test _roundtrip_time_series(after) == _roundtrip_time_series(before)
    @test _roundtrip_schedule(after) == _roundtrip_schedule(before)
    return
end

@testset "every struct and value variant round trips through every form" begin
    portfolio = _build_wide_roundtrip_portfolio()
    mktempdir() do dir
        for (form, path) in (
            ("directory", joinpath(dir, "wide")),
            ("document", joinpath(dir, "wide.json")),
            ("archive", joinpath(dir, "wide.snp")),
        )
            PSIP.to_file(portfolio, path; force=true)
            _check_wide_roundtrip(portfolio, PSIP.from_file(path), form)
        end
    end
end
