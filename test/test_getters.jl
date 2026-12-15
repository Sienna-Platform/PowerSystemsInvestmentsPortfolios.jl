@testset "get_max / get_min on MinMax" begin
    x = (min=3.0, max=7.5)
    @test PSIP.get_max(x) == 7.5
    @test PSIP.get_min(x) == 3.0
end

@testset "get_in / get_out on InOut" begin
    x = (in=0.9, out=0.85)
    @test PSIP.get_in(x) == 0.9
    @test PSIP.get_out(x) == 0.85
end

@testset "get_parameter_type" begin
    p_5bus = build_portfolio()
    thermal = get_technology(SupplyTechnology{ThermalStandard}, p_5bus, "cheap_thermal")
    storage = get_technology(StorageTechnology, p_5bus, "test_storage")
    agg_line = get_technology(AggregateTransportTechnology{ACBranch}, p_5bus, "test_branch")
    ac_line = get_technology(NodalACTransportTechnology{ACBranch}, p_5bus, "test")
    demand_r = get_technology(ProjectedDemand{PowerLoad}, p_5bus, "demand_b")
    demand_s = get_technology(DemandSideTechnology{PowerLoad}, p_5bus, "test_demand")

    @test PSIP.get_parameter_type(thermal) == PSY.ThermalStandard
    @test PSIP.get_parameter_type(typeof(thermal)) == PSY.ThermalStandard
    @test PSIP.get_parameter_type(storage) == PSY.EnergyReservoirStorage
    @test PSIP.get_parameter_type(typeof(storage)) == PSY.EnergyReservoirStorage
    @test PSIP.get_parameter_type(agg_line) == PSY.ACBranch
    @test PSIP.get_parameter_type(typeof(agg_line)) == PSY.ACBranch
    @test PSIP.get_parameter_type(ac_line) == PSY.ACBranch
    @test PSIP.get_parameter_type(typeof(ac_line)) == PSY.ACBranch
    @test PSIP.get_parameter_type(demand_r) == PSY.PowerLoad
    @test PSIP.get_parameter_type(typeof(demand_r)) == PSY.PowerLoad
    @test PSIP.get_parameter_type(demand_s) == PSY.PowerLoad
    @test PSIP.get_parameter_type(typeof(demand_s)) == PSY.PowerLoad
end

@testset "is_new" begin
    p_5bus = build_portfolio()
    thermal = get_technology(SupplyTechnology{ThermalStandard}, p_5bus, "cheap_thermal")
    expensive =
        get_technology(SupplyTechnology{ThermalStandard}, p_5bus, "expensive_thermal")
    renewable = get_technology(SupplyTechnology{RenewableDispatch}, p_5bus, "wind")
    storage = get_technology(StorageTechnology, p_5bus, "test_storage")
    demand = get_technology(ProjectedDemand{PowerLoad}, p_5bus, "demand_b")

    # existing devices are attached to thermal and expensive_thermal
    @test !is_new(thermal)
    @test !is_new(expensive)
    # no ExistingDevices attached to these
    @test is_new(renewable)
    @test is_new(storage)
    @test is_new(demand)
end

@testset "get_existing_capacity_mw" begin
    p_5bus = build_portfolio()
    thermal = get_technology(SupplyTechnology{ThermalStandard}, p_5bus, "cheap_thermal")
    renewable = get_technology(SupplyTechnology{RenewableDispatch}, p_5bus, "wind")
    storage = get_technology(StorageTechnology, p_5bus, "test_storage")

    # sum of the existing units' maximum active power (their MVA ratings sum to 791.25)
    @test get_existing_capacity_mw(p_5bus, thermal) == 730.0
    # new technology → 0
    @test get_existing_capacity_mw(p_5bus, renewable) == 0.0
    @test get_existing_capacity_mw(p_5bus, storage) == 0.0

    # A demand side technology takes the maximum active power of its existing loads
    demand_side = get_technology(DemandSideTechnology{PowerLoad}, p_5bus, "test_demand")
    @test get_existing_capacity_mw(p_5bus, demand_side) == 0.0
    load = first(get_components(PowerLoad, get_base_system(p_5bus)))
    PSIP.add_supplemental_attribute!(
        p_5bus,
        demand_side,
        ExistingDevices(; existing_devices=[PSY.get_name(load)]),
    )
    @test get_existing_capacity_mw(p_5bus, demand_side) ==
          PSY.get_max_active_power(load, u"MW")
end

@testset "Retrofit getters" begin
    p_5bus = build_portfolio()
    source = get_technology(SupplyTechnology{ThermalStandard}, p_5bus, "cheap_thermal")
    retrofit = only(PSIP.get_supplemental_attributes(RetrofitPotential, source))

    # The attribute is shared by the source and its retrofit option
    @test Set(PSIP.get_name.(get_associated_technologies(p_5bus, retrofit))) ==
          Set(["cheap_thermal", "expensive_thermal"])
    @test get_retrofit_efficiency(retrofit) == 0.9
    # The eligible units are the source's existing units
    @test get_retrofit_capacity_mw(p_5bus, source, retrofit) == 730.0
    units = get_eligible_generators(retrofit)
    PSIP.set_eligible_generators!(retrofit, [units; first(units)])
    @test_throws r"are repeated" get_retrofit_capacity_mw(p_5bus, source, retrofit)
    PSIP.set_eligible_generators!(retrofit, ["missing_unit"])
    @test_throws r"missing_unit" get_retrofit_capacity_mw(p_5bus, source, retrofit)
end

@testset "get_existing_capacity_mwh" begin
    p_5bus = build_portfolio()
    storage = get_technology(StorageTechnology, p_5bus, "test_storage")
    # new storage → 0
    @test get_existing_capacity_mwh(p_5bus, storage) == 0.0
    @test get_existing_charge_capacity_mw(p_5bus, storage) == 0.0
end

@testset "existing storage capacity" begin
    # c_sys5_bat's battery is rated 400 MW, charges and discharges at up to 200 MW and stores
    # 400 MWh.
    sys = build_system(PSITestSystems, "c_sys5_bat"; skip_serialization=true)
    p = Portfolio(sys)
    battery = only(PSY.get_components(PSY.EnergyReservoirStorage, sys))
    storage = StorageTechnology{PSY.EnergyReservoirStorage}(;
        name="battery",
        power_systems_type="EnergyReservoirStorage",
        available=true,
        region=PSY.Topology[PSY.get_bus(battery)],
        financial_data=TechnologyFinancialData(;
            capital_recovery_period=30,
            technology_base_year=2025,
            debt_fraction=0.5,
            debt_rate=0.07,
            return_on_equity=0.1,
            tax_rate=0.257,
            discount_rate=0.07,
            inflation_rate=0.02,
            interest_rate=0.05,
        ),
    )
    add_technology!(p, storage)
    PSIP.add_supplemental_attribute!(
        p,
        storage,
        ExistingDevices(; existing_devices=[PSY.get_name(battery)]),
    )
    @test get_existing_capacity_mw(p, storage) == 200.0
    @test get_existing_charge_capacity_mw(p, storage) == 200.0
    @test get_existing_capacity_mwh(p, storage) == 400.0
end

@testset "existing hydro capacity" begin
    sys = PSY.System(100.0)
    bus = ACBus(nothing)
    set_bustype!(bus, ACBusTypes.REF)
    add_component!(sys, bus)
    turbine = HydroTurbine(nothing)
    PSY.set_name!(turbine, "turbine")
    PSY.set_bus!(turbine, bus)
    add_component!(sys, turbine)
    PSY.set_active_power_limits!(turbine, (min=0.0u"MW", max=150.0u"MW"))
    p = Portfolio(sys)
    hydro = HydroTechnology{PSY.HydroTurbine}(;
        name="hydro",
        power_systems_type="HydroTurbine",
        available=true,
        region=PSY.Topology[bus],
        financial_data=TechnologyFinancialData(;
            capital_recovery_period=30,
            technology_base_year=2025,
            debt_fraction=0.5,
            debt_rate=0.07,
            return_on_equity=0.1,
            tax_rate=0.257,
            discount_rate=0.07,
            inflation_rate=0.02,
            interest_rate=0.05,
        ),
    )
    add_technology!(p, hydro)
    @test get_existing_capacity_mw(p, hydro) == 0.0
    PSIP.add_supplemental_attribute!(
        p,
        hydro,
        ExistingDevices(; existing_devices=["turbine"]),
    )
    @test get_existing_capacity_mw(p, hydro) == 150.0
end

@testset "existing pumped hydro charge capacity" begin
    sys = PSY.System(100.0)
    bus = ACBus(nothing)
    set_bustype!(bus, ACBusTypes.REF)
    add_component!(sys, bus)
    unit = HydroPumpTurbine(nothing)
    PSY.set_name!(unit, "pumped")
    PSY.set_bus!(unit, bus)
    add_component!(sys, unit)
    PSY.set_active_power_limits!(unit, (min=0.0u"MW", max=150.0u"MW"))
    PSY.set_active_power_limits_pump!(unit, (min=0.0u"MW", max=120.0u"MW"))
    p = Portfolio(sys)
    hydro = HydroTechnology{PSY.HydroPumpTurbine}(;
        name="hydro",
        power_systems_type="HydroPumpTurbine",
        available=true,
        region=PSY.Topology[bus],
        financial_data=TechnologyFinancialData(;
            capital_recovery_period=30,
            technology_base_year=2025,
            debt_fraction=0.5,
            debt_rate=0.07,
            return_on_equity=0.1,
            tax_rate=0.257,
            discount_rate=0.07,
            inflation_rate=0.02,
            interest_rate=0.05,
        ),
    )
    add_technology!(p, hydro)
    @test get_existing_charge_capacity_mw(p, hydro) == 0.0
    PSIP.add_supplemental_attribute!(
        p,
        hydro,
        ExistingDevices(; existing_devices=["pumped"]),
    )
    @test get_existing_capacity_mw(p, hydro) == 150.0
    @test get_existing_charge_capacity_mw(p, hydro) == 120.0
end

@testset "get_peak_demand_mw" begin
    p_5bus = build_portfolio()
    demand_b = get_technology(ProjectedDemand{PowerLoad}, p_5bus, "demand_b")

    # No ExistingDevices: the demand's own peak demand
    @test get_peak_demand_mw(p_5bus, demand_b) == 120.0
end

# Portfolio whose base system has one load per (name, max active power, time series), and a
# demand mapped to the given load names.
function peak_demand_portfolio(loads, existing_names)
    sys = PSY.System(100.0)
    bus = ACBus(nothing)
    set_bustype!(bus, ACBusTypes.REF)
    add_component!(sys, bus)
    for (name, max_power, time_series) in loads
        load = PowerLoad(nothing)
        PSY.set_name!(load, name)
        PSY.set_bus!(load, bus)
        add_component!(sys, load)
        PSY.set_max_active_power!(load, max_power * u"MW")
        isnothing(time_series) || PSY.add_time_series!(sys, load, time_series)
    end
    port = Portfolio(sys)
    zone = PSY.Area(; input_basis=u"CU", name="zone", base_power=100.0)
    add_topology!(port, zone)
    demand = ProjectedDemand{PowerLoad}(;
        financial_data=TechnologyFinancialData(;
            capital_recovery_period=30,
            technology_base_year=2025,
            debt_fraction=0.5,
            debt_rate=0.07,
            return_on_equity=0.1,
            tax_rate=0.257,
            discount_rate=0.07,
            inflation_rate=0.025,
            interest_rate=0.05,
        ),
        name="demand",
        power_systems_type="PowerLoad",
        region=PSY.Topology[zone],
    )
    add_technology!(port, demand)
    PSIP.add_supplemental_attribute!(
        port,
        demand,
        ExistingDevices(; existing_devices=existing_names),
    )
    return port, demand
end

@testset "get_peak_demand_mw of existing loads" begin
    stamps =
        collect(DateTime("2025-01-01T00:00:00"):Hour(1):DateTime("2025-01-01T02:00:00"))
    # Profiles in MW, labeled so PowerSystems can convert them
    profile(values; stamps=stamps) = SingleTimeSeries(
        "max_active_power",
        TimeArray(stamps, values);
        units="MW",
        quantity_kind="active_power",
    )
    offset_loads = [
        ("load1", 100.0, profile([100.0, 50.0, 20.0])),
        ("load2", 50.0, profile([10.0, 50.0, 20.0])),
    ]

    # Coincident peak (110 MW in the first hour), below the sum of the maxima (150 MW)
    port, demand = peak_demand_portfolio(offset_loads, ["load1", "load2"])
    @test get_peak_demand_mw(port, demand) ≈ 110.0

    # A load without a profile counts at its maximum in every time step
    port, demand = peak_demand_portfolio(
        [offset_loads..., ("load3", 30.0, nothing)],
        ["load1", "load2", "load3"],
    )
    @test (@test_logs (:warn, r"load3") get_peak_demand_mw(port, demand)) ≈ 140.0

    # Profiles must share their time stamps
    shifted = profile([100.0, 50.0, 20.0]; stamps=stamps .+ Hour(1))
    port, demand = peak_demand_portfolio(
        [offset_loads[1], ("load2", 50.0, shifted)],
        ["load1", "load2"],
    )
    @test_throws ErrorException get_peak_demand_mw(port, demand)

    # Every name must be a load of the base system
    port, demand = peak_demand_portfolio(offset_loads, ["load1", "missing_load"])
    @test_throws r"missing_load" get_peak_demand_mw(port, demand)

    # Profiles without units labels cannot be read in MW
    unlabeled = SingleTimeSeries("max_active_power", TimeArray(stamps, [1.0, 0.5, 0.2]))
    port, demand = peak_demand_portfolio([("load1", 100.0, unlabeled)], ["load1"])
    @test_throws r"no units labels" get_peak_demand_mw(port, demand)

    # Forecast windows that do not overlap are joined into one profile
    t0 = DateTime("2025-01-01T00:00:00")
    forecast(windows) = Deterministic(
        "max_active_power",
        windows,
        Hour(1);
        units="MW",
        quantity_kind="active_power",
    )
    port, demand = peak_demand_portfolio(
        [
            (
                "load1",
                100.0,
                forecast(Dict(t0 => [100.0, 50.0], t0 + Hour(2) => [20.0, 30.0])),
            ),
            (
                "load2",
                50.0,
                forecast(Dict(t0 => [10.0, 50.0], t0 + Hour(2) => [20.0, 50.0])),
            ),
        ],
        ["load1", "load2"],
    )
    @test get_peak_demand_mw(port, demand) ≈ 110.0

    # Overlapping windows are an error
    port, demand = peak_demand_portfolio(
        [(
            "load1",
            100.0,
            forecast(Dict(t0 => [100.0, 50.0], t0 + Hour(1) => [20.0, 30.0])),
        )],
        ["load1"],
    )
    @test_throws r"overlapping" get_peak_demand_mw(port, demand)

    # A single forecast window does not overlap
    port, demand = peak_demand_portfolio(
        [("load1", 100.0, forecast(Dict(t0 => [60.0, 80.0, 30.0])))],
        ["load1"],
    )
    @test get_peak_demand_mw(port, demand) ≈ 80.0
end

@testset "get_heat_rate / get_fuel_cost / get_variable_cost" begin
    p_5bus = build_portfolio()
    # cheap_thermal uses a FuelCurve — heat_rate and fuel_cost are defined
    # Operating costs carry their own units: natural units, or a fuel unit for fuel curves
    fc_units = MMBtu
    cost_units = u"NU"
    thermal = get_technology(SupplyTechnology{ThermalStandard}, p_5bus, "cheap_thermal")
    @test PSIP.get_heat_rate(thermal, fc_units) isa Float64
    @test PSIP.get_heat_rate(thermal, fc_units) > 0
    @test PSIP.get_fuel_cost(thermal, fc_units) isa Float64
    @test PSIP.get_fuel_cost(thermal, fc_units) == 1.12

    # both FuelCurve and CostCurve technologies expose get_variable_cost
    expensive =
        get_technology(SupplyTechnology{ThermalStandard}, p_5bus, "expensive_thermal")
    @test PSIP.get_variable_cost(expensive, cost_units) isa Float64
    @test PSIP.get_variable_cost(thermal, fc_units) isa Float64
end

@testset "get_variable_cost_charge / get_variable_cost_discharge" begin
    p_5bus = build_portfolio()

    cost_units = u"NU"
    storage = get_technology(StorageTechnology, p_5bus, "test_storage")
    @test get_variable_cost_charge(storage, cost_units) isa Float64
    @test get_variable_cost_discharge(storage, cost_units) isa Float64
    # storage in 5bus fixture has zero variable costs
    @test get_variable_cost_charge(storage, cost_units) == 0.0
    @test get_variable_cost_discharge(storage, cost_units) == 0.0
end

@testset "get_fixed_cost / get_fixed_cost_charge / get_fixed_cost_discharge" begin
    p_5bus = build_portfolio()

    # Operating costs carry their own units: natural units, or a fuel unit for fuel curves
    fc_units = MMBtu
    cost_units = u"NU"
    thermal = get_technology(SupplyTechnology{ThermalStandard}, p_5bus, "cheap_thermal")
    wind = get_technology(SupplyTechnology{RenewableDispatch}, p_5bus, "wind")
    storage = get_technology(StorageTechnology, p_5bus, "test_storage")

    @test get_fixed_cost(thermal, fc_units) isa Float64
    @test get_fixed_cost(wind, cost_units) isa Float64
    @test get_fixed_cost(storage, cost_units) isa Float64

    @test get_fixed_cost_charge(storage, cost_units) isa Float64
    @test get_fixed_cost_discharge(storage, cost_units) isa Float64
end

@testset "get_wacc" begin
    # Standard case: WACC = D*Rd*(1-Tc) + E*Re
    fd = TechnologyFinancialData(
        capital_recovery_period=30,
        technology_base_year=2025,
        debt_fraction=0.5,
        debt_rate=0.07,
        return_on_equity=0.1,
        tax_rate=0.257,
        discount_rate=0.07,
        inflation_rate=0.025,
        interest_rate=0.05,
    )
    expected = 0.5 * 0.07 * (1.0 - 0.257) + 0.5 * 0.1
    @test get_wacc(fd) ≈ expected

    # Also matches the value from the 5bus fixture
    p_5bus = build_portfolio()
    thermal = get_technology(SupplyTechnology{ThermalStandard}, p_5bus, "cheap_thermal")
    @test get_wacc(PSIP.get_financial_data(thermal)) ≈ expected

    set_discount_rate!(fd, 0.05)
    set_inflation_rate!(fd, 0.02)
    set_interest_rate!(fd, 0.04)
    @test (get_discount_rate(fd), get_inflation_rate(fd), get_interest_rate(fd)) ==
          (0.05, 0.02, 0.04)

    # All-equity (debt_fraction = 0): WACC = Re
    fd_equity = TechnologyFinancialData(
        capital_recovery_period=20,
        technology_base_year=2020,
        debt_fraction=0.0,
        debt_rate=0.05,
        return_on_equity=0.12,
        tax_rate=0.21,
        discount_rate=0.07,
        inflation_rate=0.025,
        interest_rate=0.05,
    )
    @test get_wacc(fd_equity) ≈ 0.12

    # All-debt (debt_fraction = 1): WACC = Rd*(1-Tc)
    fd_debt = TechnologyFinancialData(
        capital_recovery_period=20,
        technology_base_year=2020,
        debt_fraction=1.0,
        debt_rate=0.06,
        return_on_equity=0.1,
        tax_rate=0.25,
        discount_rate=0.07,
        inflation_rate=0.025,
        interest_rate=0.05,
    )
    @test get_wacc(fd_debt) ≈ 0.06 * (1.0 - 0.25)

    # Debt fraction out of [0,1] should throw
    fd_invalid = TechnologyFinancialData(
        capital_recovery_period=20,
        technology_base_year=2020,
        debt_fraction=1.5,
        debt_rate=0.05,
        return_on_equity=0.1,
        tax_rate=0.21,
        discount_rate=0.07,
        inflation_rate=0.025,
        interest_rate=0.05,
    )
    @test_throws ErrorException get_wacc(fd_invalid)
end

@testset "getters edge cases (ExistingDevices branches)" begin
    p_5bus = build_portfolio()
    sys = get_base_system(p_5bus)
    load_names = [PSY.get_name(l) for l in get_components(PowerLoad, sys)]
    @test !isempty(load_names)

    # --- ColocatedSupplyStorageTechnology short-circuits with a warning -> 0.0 ---
    tech_fd = TechnologyFinancialData(;
        capital_recovery_period=30,
        technology_base_year=2025,
        debt_fraction=0.5,
        debt_rate=0.07,
        return_on_equity=0.1,
        tax_rate=0.257,
        discount_rate=0.07,
        inflation_rate=0.025,
        interest_rate=0.05,
    )
    supply_ref = SupplyTechnology{PSY.RenewableDispatch}(;
        name="colo_edge_supply_ref",
        available=true,
        power_systems_type="RenewableDispatch",
        financial_data=tech_fd,
    )
    storage_ref = StorageTechnology{PSY.EnergyReservoirStorage}(;
        name="colo_edge_storage_ref",
        available=true,
        power_systems_type="EnergyReservoirStorage",
        storage_tech=StorageTech.OTHER_CHEM,
        financial_data=tech_fd,
    )
    colocated = ColocatedSupplyStorageTechnology{PSY.RenewableDispatch}(;
        name="colo_edge",
        financial_data=tech_fd,
        power_systems_type="RenewableDispatch",
        operation_costs_inverter=CostCurve(LinearCurve(0.0)),
        inverter_efficiency=0.96,
        inverter_supply_ratio=1.0,
        capital_costs_inverter=PSIP.CapitalCost(LinearCurve(0.0), 0.0),
        available=true,
        region=[get_topology(PSY.Area, p_5bus, "Zone_1")],
        supply_technology=supply_ref,
        storage_technology=storage_ref,
    )
    @test get_existing_capacity_mw(p_5bus, colocated) == 0.0

    # --- get_existing_capacity_mw: multiple ExistingDevices attributes -> 0.0 ---
    thermal = get_technology(SupplyTechnology{ThermalStandard}, p_5bus, "cheap_thermal")
    PSIP.add_supplemental_attribute!(
        p_5bus,
        thermal,
        ExistingDevices(existing_devices=["extra"]),
    )
    @test get_existing_capacity_mw(p_5bus, thermal) == 0.0

    # --- get_existing_capacity_mw: empty ExistingDevices name list -> 0.0 ---
    wind = get_technology(SupplyTechnology{RenewableDispatch}, p_5bus, "wind")
    PSIP.add_supplemental_attribute!(
        p_5bus,
        wind,
        ExistingDevices(existing_devices=String[]),
    )
    @test get_existing_capacity_mw(p_5bus, wind) == 0.0

    # --- get_existing_capacity_mwh: multiple attributes -> 0.0 ---
    storage = get_technology(StorageTechnology, p_5bus, "test_storage")
    PSIP.add_supplemental_attribute!(
        p_5bus,
        storage,
        ExistingDevices(existing_devices=["a"]),
    )
    PSIP.add_supplemental_attribute!(
        p_5bus,
        storage,
        ExistingDevices(existing_devices=["b"]),
    )
    @test get_existing_capacity_mwh(p_5bus, storage) == 0.0

    # --- get_peak_demand_mw: non-new demand with real loads attached -> > 0 ---
    demand_b = get_technology(ProjectedDemand{PowerLoad}, p_5bus, "demand_b")
    PSIP.add_supplemental_attribute!(
        p_5bus,
        demand_b,
        ExistingDevices(existing_devices=load_names),
    )
    peak = get_peak_demand_mw(p_5bus, demand_b)
    @test peak isa Float64
    @test peak > 0.0

    # --- get_peak_demand_mw: multiple ExistingDevices attributes -> 0.0 ---
    demand_c = get_technology(ProjectedDemand{PowerLoad}, p_5bus, "demand_c")
    PSIP.add_supplemental_attribute!(
        p_5bus,
        demand_c,
        ExistingDevices(existing_devices=["x"]),
    )
    PSIP.add_supplemental_attribute!(
        p_5bus,
        demand_c,
        ExistingDevices(existing_devices=["y"]),
    )
    @test get_peak_demand_mw(p_5bus, demand_c) == 0.0

    # --- get_peak_demand_mw: empty names -> 0.0 ---
    demand_d = get_technology(ProjectedDemand{PowerLoad}, p_5bus, "demand_d")
    PSIP.add_supplemental_attribute!(
        p_5bus,
        demand_d,
        ExistingDevices(existing_devices=String[]),
    )
    @test get_peak_demand_mw(p_5bus, demand_d) == 0.0
end
