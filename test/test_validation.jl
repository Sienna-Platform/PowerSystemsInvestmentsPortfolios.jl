@testset "Storage validation" begin
    port = Portfolio()
    attached_region =
        PSY.Area(; input_basis=u"CU", name="attached_region", base_power=100.0)
    add_topology!(port, attached_region)

    financial_data = TechnologyFinancialData(;
        capital_recovery_period=20,
        technology_base_year=2030,
        debt_fraction=0.4,
        debt_rate=0.05,
        return_on_equity=0.12,
        tax_rate=0.21,
        discount_rate=0.07,
        inflation_rate=0.025,
        interest_rate=0.05,
    )
    storage_defaults = (;
        available=true,
        power_systems_type="EnergyReservoirStorage",
        storage_tech=StorageTech.LIB,
        financial_data,
    )

    valid_storage = StorageTechnology{PSY.EnergyReservoirStorage}(;
        storage_defaults...,
        name="valid_storage",
        region=PSY.Topology[attached_region],
    )
    add_technology!(port, valid_storage)
    @test get_technology(typeof(valid_storage), port, "valid_storage") === valid_storage

    invalid_duration = StorageTechnology{PSY.EnergyReservoirStorage}(;
        storage_defaults...,
        name="invalid_duration",
        region=PSY.Topology[attached_region],
        duration_limits=(min=4.0, max=2.0),
    )
    @test_logs(
        (:error, r"Storage duration limits must be in ascending order"),
        min_level = Logging.Error,
        @test_throws(IS.InvalidValue, add_technology!(port, invalid_duration)),
    )
    @test isnothing(get_technology(typeof(invalid_duration), port, "invalid_duration"))

    for (name, level_limits, message) in (
        (
            "descending_level",
            (min=0.6, max=0.4),
            r"Storage level limits must be in ascending order",
        ),
        (
            "level_above_one",
            (min=0.0, max=1.2),
            r"Storage maximum level must be in \[0, 1\]",
        ),
    )
        storage = StorageTechnology{PSY.EnergyReservoirStorage}(;
            storage_defaults...,
            name=name,
            region=PSY.Topology[attached_region],
            storage_level_limits=level_limits,
        )
        @test_logs(
            (:error, message),
            min_level = Logging.Error,
            @test_throws(IS.InvalidValue, add_technology!(port, storage)),
        )
    end

    detached_region =
        PSY.Area(; input_basis=u"CU", name="detached_region", base_power=100.0)
    invalid_region = StorageTechnology{PSY.EnergyReservoirStorage}(;
        storage_defaults...,
        name="invalid_region",
        region=PSY.Topology[detached_region],
    )
    @test_logs(
        (:error, r"region that is not attached to the portfolio"),
        min_level = Logging.Error,
        @test_throws(IS.InvalidValue, add_technology!(port, invalid_region)),
    )
    @test isnothing(get_technology(typeof(invalid_region), port, "invalid_region"))

    skipped_invalid = StorageTechnology{PSY.EnergyReservoirStorage}(;
        storage_defaults...,
        name="skipped_invalid",
        region=PSY.Topology[attached_region],
        duration_limits=(min=4.0, max=2.0),
    )
    add_technology!(port, skipped_invalid; skip_validation=true)
    @test get_technology(typeof(skipped_invalid), port, "skipped_invalid") ===
          skipped_invalid
end

@testset "Hydro validation" begin
    port = Portfolio()
    attached_region =
        PSY.Area(; input_basis=u"CU", name="attached_region", base_power=100.0)
    add_topology!(port, attached_region)

    hydro_defaults = (;
        power_systems_type="HydroPumpTurbine",
        region=PSY.Topology[attached_region],
        financial_data=TechnologyFinancialData(;
            capital_recovery_period=20,
            technology_base_year=2030,
            debt_fraction=0.4,
            debt_rate=0.05,
            return_on_equity=0.12,
            tax_rate=0.21,
            discount_rate=0.07,
            inflation_rate=0.025,
            interest_rate=0.05,
        ),
    )
    valid = HydroTechnology{PSY.HydroPumpTurbine}(;
        hydro_defaults...,
        name="valid_hydro",
        reservoir_duration_limits=(min=60.0, max=600.0),
        pump_capacity_ratio=0.5,
        pump_efficiency=0.8,
    )
    add_technology!(port, valid)
    @test get_technology(typeof(valid), port, "valid_hydro") === valid

    for (name, message, kwargs) in (
        (
            "bad_duration",
            r"Hydro reservoir duration limits must be in ascending order",
            (; reservoir_duration_limits=(min=600.0, max=60.0)),
        ),
        (
            "bad_level",
            r"Hydro maximum reservoir level must be in \[0, 1\]",
            (; reservoir_level_limits=(min=0.2, max=1.2)),
        ),
        (
            "bad_initial_level",
            r"Hydro initial reservoir level must be in \[0, 1\]",
            (; initial_reservoir_level=-0.1),
        ),
        (
            "bad_efficiency",
            r"Hydro pump efficiency must be in \(0, 1\]",
            (; pump_efficiency=0.0),
        ),
        (
            "bad_outflow",
            r"Hydro minimum outflow fraction must be in \[0, 1\]",
            (; min_outflow_fraction=1.5),
        ),
    )
        invalid =
            HydroTechnology{PSY.HydroPumpTurbine}(; hydro_defaults..., name, kwargs...)
        @test_logs(
            (:error, message),
            min_level = Logging.Error,
            @test_throws(IS.InvalidValue, add_technology!(port, invalid)),
        )
        @test isnothing(get_technology(typeof(invalid), port, name))
    end
end

@testset "Technology checking" begin
    port = build_portfolio()
    supply = first(get_technologies(SupplyTechnology, port))
    set_lifetime!(supply, 0u"yr")

    @test_logs(
        (:error, r"Technology lifetime must be finite and positive"),
        min_level = Logging.Error,
        @test_throws(IS.InvalidValue, check_technology(port, supply)),
    )
    @test_logs(
        (:error, r"Technology lifetime must be finite and positive"),
        min_level = Logging.Error,
        @test_throws(IS.InvalidValue, check_technologies(port, [supply])),
    )
end

@testset "Supply validation" begin
    supply = first(get_technologies(SupplyTechnology, build_portfolio()))

    capacity_limits = get_capacity_limits(supply, u"NU")
    set_capacity_limits!(supply, (min=-1.0u"MW", max=capacity_limits.max * u"MW"))
    @test_logs(
        (:error, r"Supply capacity limits must be nonnegative"),
        min_level = Logging.Error,
        @test(!validate_technology(supply)),
    )
    set_capacity_limits!(supply, map(x -> x * u"MW", capacity_limits))

    unit_size = get_unit_size(supply, u"NU")
    set_unit_size!(supply, (-1.0) * u"MW")
    @test_logs(
        (:error, r"Supply unit size must be finite and nonnegative"),
        min_level = Logging.Error,
        @test(!validate_technology(supply)),
    )
    set_unit_size!(supply, unit_size * u"MW")

    min_generation_fraction = get_min_generation_fraction(supply)
    set_min_generation_fraction!(supply, 1.1)
    @test_logs(
        (:error, r"Supply minimum generation fraction must be in \[0, 1\]"),
        min_level = Logging.Error,
        @test(!validate_technology(supply)),
    )
    set_min_generation_fraction!(supply, min_generation_fraction)

    outage_factor = PSIP.get_outage_factor(supply)
    for (factors, message) in (
        ((planned=-0.2, forced=0.0), r"Planned outage derating must be in \[0, 1\]"),
        ((planned=0.0, forced=1.1), r"Forced outage derating must be in \[0, 1\]"),
    )
        PSIP.set_outage_factor!(supply, factors)
        @test_logs(
            (:error, message),
            min_level = Logging.Error,
            @test(!validate_technology(supply)),
        )
    end
    PSIP.set_outage_factor!(supply, (planned=1.0, forced=1.0))
    @test validate_technology(supply)
    PSIP.set_outage_factor!(supply, outage_factor)
end

@testset "Demand validation" begin
    p_5bus = build_portfolio()
    demand = first(get_technologies(ProjectedDemand, p_5bus))
    for (setter!, value, message) in (
        (
            PSIP.set_peak_demand_mw!,
            -1.0u"MW",
            r"Peak demand must be finite and nonnegative",
        ),
        (PSIP.set_max_demand_curtailment!, 1.5, r"Demand curtailment must be in \[0, 1\]"),
        (PSIP.set_flexible_fraction!, -0.1, r"Demand flexibility must be in \[0, 1\]"),
        (
            PSIP.set_shift_efficiency!,
            0.0,
            r"Demand shifting efficiency must be in \(0, 1\]",
        ),
        (
            PSIP.set_max_demand_delay!,
            -2.0u"hr",
            r"Maximum demand delay must be finite and nonnegative",
        ),
        (
            PSIP.set_value_of_lost_load!,
            0.0 * USD / (u"MW" * u"hr"),
            r"Demand value of lost load must be finite and positive",
        ),
    )
        original = deepcopy(demand)
        setter!(demand, value)
        @test_logs(
            (:error, message),
            min_level = Logging.Error,
            @test(!validate_technology(demand)),
        )
        demand = original
    end
    @test validate_technology(demand)

    demand_side = get_technology(DemandSideTechnology{PowerLoad}, p_5bus, "test_demand")
    for (setter!, value, message) in (
        (PSIP.set_technology_efficiency!, 0.0, r"efficiency must be finite and positive"),
        (PSIP.set_min_power!, 1.2, r"minimum power must be in \[0, 1\]"),
        (
            PSIP.set_ramp_limits!,
            (up=-0.1u"minute^-1", down=1.0u"minute^-1"),
            r"ramp up limit must be finite",
        ),
        (
            PSIP.set_capacity_limits!,
            (min=40.0u"MW", max=10.0u"MW"),
            r"must be in ascending order",
        ),
    )
        original = deepcopy(demand_side)
        setter!(demand_side, value)
        @test_logs(
            (:error, message),
            min_level = Logging.Error,
            @test(!validate_technology(demand_side)),
        )
        demand_side = original
    end
    @test validate_technology(demand_side)
end

@testset "Colocated supply-storage validation" begin
    port = Portfolio()
    attached_region =
        PSY.Area(; input_basis=u"CU", name="colocated_region", base_power=100.0)
    add_topology!(port, attached_region)

    financial_data = TechnologyFinancialData(;
        capital_recovery_period=20,
        technology_base_year=2030,
        debt_fraction=0.4,
        debt_rate=0.05,
        return_on_equity=0.12,
        tax_rate=0.21,
        discount_rate=0.07,
        inflation_rate=0.025,
        interest_rate=0.05,
    )
    supply_ref = SupplyTechnology{PSY.RenewableDispatch}(;
        name="colocated_supply_ref",
        available=true,
        power_systems_type="RenewableDispatch",
        financial_data=financial_data,
        region=PSY.Topology[attached_region],
    )
    storage_ref = StorageTechnology{PSY.EnergyReservoirStorage}(;
        name="colocated_storage_ref",
        available=true,
        power_systems_type="EnergyReservoirStorage",
        storage_tech=StorageTech.OTHER_CHEM,
        financial_data=financial_data,
        region=PSY.Topology[attached_region],
    )
    add_technology!(port, supply_ref)
    add_technology!(port, storage_ref)

    colocated = ColocatedSupplyStorageTechnology{PSY.RenewableDispatch}(;
        name="valid_colocated",
        operation_costs_inverter=CostCurve(LinearCurve(0.0)),
        financial_data,
        inverter_efficiency=0.96,
        power_systems_type="RenewableDispatch",
        inverter_supply_ratio=1.0,
        capital_costs_inverter=PSIP.CapitalCost(LinearCurve(0.0), 0.0),
        available=true,
        region=PSY.Topology[attached_region],
        supply_technology=supply_ref,
        storage_technology=storage_ref,
    )
    add_technology!(port, colocated)
    @test get_technology(typeof(colocated), port, "valid_colocated") === colocated

    inverter_capacity_limits = get_inverter_capacity_limits(colocated, u"NU")
    set_inverter_capacity_limits!(colocated, (min=2.0u"MW", max=1.0u"MW"))
    @test_logs(
        (:error, r"Colocated inverter capacity limits must be in ascending order"),
        min_level = Logging.Error,
        @test(!validate_technology(colocated)),
    )
    set_inverter_capacity_limits!(colocated, map(x -> x * u"MW", inverter_capacity_limits))

    set_inverter_efficiency!(colocated, 1.1)
    @test_logs(
        (:error, r"Colocated inverter efficiency must be in \(0, 1\]"),
        min_level = Logging.Error,
        @test(!validate_technology(colocated)),
    )
    set_inverter_efficiency!(colocated, 0.96)

    set_inverter_supply_ratio!(colocated, 0.0)
    @test_logs(
        (:error, r"Colocated inverter supply ratio must be finite and positive"),
        min_level = Logging.Error,
        @test(!validate_technology(colocated)),
    )

    # ── ownership: a colocated technology masks the supply and storage it owns ──
    # Adding `valid_colocated` above already masked both attached references.
    @test PSIP.is_masked(supply_ref, port) && PSIP.is_masked(storage_ref, port)
    @test isnothing(get_technology(typeof(supply_ref), port, "colocated_supply_ref"))
    @test collect(PSIP.get_subcomponents(colocated)) == [supply_ref, storage_ref]
    @test Set(PSIP.get_masked_technologies(Technology, port)) ==
          Set([supply_ref, storage_ref])
    # Re-checking an attached colocated technology accepts its already-masked subcomponents.
    set_inverter_supply_ratio!(colocated, 1.0)
    @test PSIP.validate_technology_with_portfolio(colocated, port)

    colocated_with(name, supply, storage) =
        ColocatedSupplyStorageTechnology{PSY.RenewableDispatch}(;
            name=name,
            operation_costs_inverter=CostCurve(LinearCurve(0.0)),
            financial_data,
            inverter_efficiency=0.96,
            power_systems_type="RenewableDispatch",
            inverter_supply_ratio=1.0,
            capital_costs_inverter=PSIP.CapitalCost(LinearCurve(0.0), 0.0),
            available=true,
            region=PSY.Topology[attached_region],
            supply_technology=supply,
            storage_technology=storage,
        )
    new_supply(name; region=PSY.Topology[attached_region]) =
        SupplyTechnology{PSY.RenewableDispatch}(;
            name=name,
            available=true,
            power_systems_type="RenewableDispatch",
            financial_data=financial_data,
            region=region,
        )
    new_storage(name) = StorageTechnology{PSY.EnergyReservoirStorage}(;
        name=name,
        available=true,
        power_systems_type="EnergyReservoirStorage",
        storage_tech=StorageTech.OTHER_CHEM,
        financial_data=financial_data,
        region=PSY.Topology[attached_region],
    )

    # Subcomponents that are not attached yet are added straight to the masked container.
    fresh_supply = new_supply("fresh_supply")
    fresh_storage = new_storage("fresh_storage")
    fresh = colocated_with("fresh_colocated", fresh_supply, fresh_storage)
    add_technology!(port, fresh)
    @test PSIP.is_masked(fresh_supply, port) && PSIP.is_masked(fresh_storage, port)
    @test isnothing(get_technology(typeof(fresh_supply), port, "fresh_supply"))

    # A technology can be owned by one colocated technology only.
    @test_throws ArgumentError add_technology!(
        port,
        colocated_with("double_owner", fresh_supply, new_storage("another_storage")),
    )
    @test isnothing(get_technology(typeof(fresh), port, "double_owner"))

    # Same name and type as a technology the portfolio holds, but a different object —
    # whether the held one is live or masked.
    live_supply = new_supply("live_supply")
    add_technology!(port, live_supply)
    for (name, impostor) in (
        ("impostor_of_live", new_supply("live_supply")),
        ("impostor_of_masked", new_supply("colocated_supply_ref")),
    )
        invalid = colocated_with(name, impostor, new_storage("storage_for_$name"))
        @test_logs(
            (:error, r"Colocated supply technology does not match the technology"),
            min_level = Logging.Error,
            @test_throws(IS.InvalidValue, add_technology!(port, invalid)),
        )
        @test isnothing(get_technology(typeof(invalid), port, name))
    end

    # An unattached subcomponent is validated against the portfolio before anything is
    # attached, so a bad one leaves nothing behind.
    detached_region =
        PSY.Area(; input_basis=u"CU", name="detached_colocated_region", base_power=100.0)
    bad_supply = new_supply("bad_supply"; region=PSY.Topology[detached_region])
    bad = colocated_with("bad_part_colocated", bad_supply, new_storage("unused_storage"))
    @test_logs(
        (:error, r"region that is not attached to the portfolio"),
        min_level = Logging.Error,
        @test_throws(IS.InvalidValue, add_technology!(port, bad)),
    )
    @test isnothing(get_technology(typeof(bad), port, "bad_part_colocated"))
    @test !PSIP.is_masked(bad_supply, port)

    # Removing a colocated technology removes the subcomponents it owns.
    PSIP.remove_technology!(port, fresh)
    @test !PSIP.is_masked(fresh_supply, port) && !PSIP.is_masked(fresh_storage, port)
    @test Set(PSIP.get_masked_technologies(Technology, port)) ==
          Set([supply_ref, storage_ref])
end

@testset "Demand region validation" begin
    port = Portfolio()
    attached_region = PSY.Area(; input_basis=u"CU", name="demand_region", base_power=100.0)
    second_region =
        PSY.Area(; input_basis=u"CU", name="second_demand_region", base_power=100.0)
    add_topology!(port, attached_region)
    add_topology!(port, second_region)

    valid_demand = ProjectedDemand{PSY.PowerLoad}(;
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
        available=true,
        name="valid_demand",
        power_systems_type="PowerLoad",
        value_of_lost_load=1000.0,
        region=PSY.Topology[attached_region, second_region],
    )
    add_technology!(port, valid_demand)
    @test get_technology(typeof(valid_demand), port, "valid_demand") === valid_demand

    duplicate_region_demand = ProjectedDemand{PSY.PowerLoad}(;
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
        available=true,
        name="duplicate_region_demand",
        power_systems_type="PowerLoad",
        value_of_lost_load=1000.0,
        region=PSY.Topology[attached_region, attached_region],
    )
    @test_logs(
        (:error, r"Technology contains duplicate region references"),
        min_level = Logging.Error,
        @test_throws(IS.InvalidValue, add_technology!(port, duplicate_region_demand),),
    )
    @test isnothing(
        get_technology(typeof(duplicate_region_demand), port, "duplicate_region_demand"),
    )

    invalid_demand = ProjectedDemand{PSY.PowerLoad}(;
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
        available=true,
        name="invalid_demand",
        power_systems_type="PowerLoad",
        value_of_lost_load=1000.0,
        region=PSY.Topology[],
    )
    @test_logs(
        (:error, r"Technology must reference at least one region"),
        min_level = Logging.Error,
        @test_throws(IS.InvalidValue, add_technology!(port, invalid_demand)),
    )
    @test isnothing(get_technology(typeof(invalid_demand), port, "invalid_demand"))
end

@testset "Region ID uniqueness" begin
    port = Portfolio()
    attached_region =
        PSY.Area(; input_basis=u"CU", name="attached_region", base_power=100.0)
    IS.set_id!(attached_region, 101)
    add_topology!(port, attached_region)

    duplicate_region_load_zone = PSY.LoadZone(;
        input_basis=u"CU",
        name="duplicate_region_load_zone",
        peak_active_power=0.0,
        peak_reactive_power=0.0,
        base_power=100.0,
    )
    duplicate_region_id = PSY.ACBus(;
        input_basis=u"CU",
        number=903,
        name="duplicate_region_id",
        available=true,
        bustype=PSY.ACBusTypes.PQ,
        angle=0.0,
        magnitude=1.0,
        voltage_limits=(min=0.9, max=1.1),
        base_voltage=138.0,
        area=attached_region,
        load_zone=duplicate_region_load_zone,
    )
    IS.set_id!(duplicate_region_id, 101)
    @test_logs(
        (:error, r"Region ID is already attached to the portfolio"),
        min_level = Logging.Error,
        @test_throws(IS.InvalidValue, add_topology!(port, duplicate_region_id)),
    )
    @test isnothing(get_topology(PSY.ACBus, port, "duplicate_region_id"))
end

@testset "Transport validation" begin
    port = Portfolio()
    start_zone = PSY.Area(; input_basis=u"CU", name="start_zone", base_power=100.0)
    end_zone = PSY.Area(; input_basis=u"CU", name="end_zone", base_power=100.0)
    start_lz = PSY.LoadZone(;
        input_basis=u"CU",
        name="start_zone_lz",
        peak_active_power=0.0,
        peak_reactive_power=0.0,
        base_power=100.0,
    )
    end_lz = PSY.LoadZone(;
        input_basis=u"CU",
        name="end_zone_lz",
        peak_active_power=0.0,
        peak_reactive_power=0.0,
        base_power=100.0,
    )
    start_node = PSY.ACBus(;
        input_basis=u"CU",
        number=904,
        name="start_node",
        available=true,
        bustype=PSY.ACBusTypes.PQ,
        angle=0.0,
        magnitude=1.0,
        voltage_limits=(min=0.9, max=1.1),
        base_voltage=138.0,
        area=start_zone,
        load_zone=start_lz,
    )
    end_node = PSY.ACBus(;
        input_basis=u"CU",
        number=905,
        name="end_node",
        available=true,
        bustype=PSY.ACBusTypes.PQ,
        angle=0.0,
        magnitude=1.0,
        voltage_limits=(min=0.9, max=1.1),
        base_voltage=138.0,
        area=end_zone,
        load_zone=end_lz,
    )
    foreach(
        topology -> add_topology!(port, topology),
        (start_zone, end_zone, start_lz, end_lz, start_node, end_node),
    )

    financial_data = TechnologyFinancialData(;
        capital_recovery_period=20,
        technology_base_year=2030,
        debt_fraction=0.4,
        debt_rate=0.05,
        return_on_equity=0.12,
        tax_rate=0.21,
        discount_rate=0.07,
        inflation_rate=0.025,
        interest_rate=0.05,
    )
    transport_defaults = (; available=true, power_systems_type="ACBranch", financial_data)

    valid_transport = AggregateTransportTechnology{PSY.ACBranch}(;
        transport_defaults...,
        name="valid_transport",
        start_region=start_zone,
        end_region=end_zone,
        capacity_limits=(min=0.0, max=100.0),
        unit_size=1.0,
        line_loss=0.05,
        capital_costs=PSIP.CapitalCost(LinearCurve(0.0), 0.0),
    )
    add_technology!(port, valid_transport)
    @test get_technology(typeof(valid_transport), port, "valid_transport") ===
          valid_transport

    invalid_capacity = AggregateTransportTechnology{PSY.ACBranch}(;
        transport_defaults...,
        name="invalid_capacity",
        start_region=start_zone,
        end_region=end_zone,
        capacity_limits=(min=100.0, max=50.0),
        capital_costs=PSIP.CapitalCost(LinearCurve(0.0), 0.0),
    )
    @test_logs(
        (:error, r"Transport capacity limits must be in ascending order"),
        min_level = Logging.Error,
        @test_throws(IS.InvalidValue, add_technology!(port, invalid_capacity)),
    )

    invalid_unit_size = NodalACTransportTechnology{PSY.ACBranch}(;
        transport_defaults...,
        name="invalid_unit_size",
        start_node,
        end_node,
        unit_size=0.0,
        capital_costs=PSIP.CapitalCost(LinearCurve(0.0), 0.0),
    )
    @test_logs(
        (:error, r"Transport unit size must be finite and positive"),
        min_level = Logging.Error,
        @test_throws(IS.InvalidValue, add_technology!(port, invalid_unit_size)),
    )

    invalid_line_loss = AggregateTransportTechnology{PSY.ACBranch}(;
        transport_defaults...,
        name="invalid_line_loss",
        start_region=start_zone,
        end_region=end_zone,
        line_loss=1.1,
        capital_costs=PSIP.CapitalCost(LinearCurve(0.0), 0.0),
    )
    @test_logs(
        (:error, r"Aggregate transport line loss must be in \[0, 1\]"),
        min_level = Logging.Error,
        @test_throws(IS.InvalidValue, add_technology!(port, invalid_line_loss)),
    )

    detached_lz = PSY.LoadZone(;
        input_basis=u"CU",
        name="detached_node_lz",
        peak_active_power=0.0,
        peak_reactive_power=0.0,
        base_power=100.0,
    )
    detached_node = PSY.ACBus(;
        input_basis=u"CU",
        number=906,
        name="detached_node",
        available=true,
        bustype=PSY.ACBusTypes.PQ,
        angle=0.0,
        magnitude=1.0,
        voltage_limits=(min=0.9, max=1.1),
        base_voltage=138.0,
        area=end_zone,
        load_zone=detached_lz,
    )
    invalid_endpoint = NodalHVDCTransportTechnology{PSY.ACBranch}(;
        transport_defaults...,
        name="invalid_endpoint",
        start_node,
        end_node=detached_node,
        capital_costs=PSIP.CapitalCost(LinearCurve(0.0), 0.0),
    )
    @test_logs(
        (:error, r"Transport endpoint is not attached to the portfolio"),
        min_level = Logging.Error,
        @test_throws(IS.InvalidValue, add_technology!(port, invalid_endpoint)),
    )
end
