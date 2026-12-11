function build_portfolio()
    # skip_serialization=true: PowerSystems.jl's OpenAPI export path
    # (export_cost_conversion.jl) still fails to serialize a CostCurve with no vom_cost
    # (passes `nothing` where PC.CostCurve requires an InputOutputCurve); that is a
    # PowerSystems.jl bug, out of scope here. Building in memory does not exercise it.
    sys = build_system(PSITestSystems, "c_sys5_re"; skip_serialization=true)

    ###################
    ###### Zones ######
    ###################

    z1 = PSY.Area(; input_basis=u"CU", name="Zone_1", base_power=100.0)

    z2 = PSY.Area(; input_basis=u"CU", name="Zone_2", base_power=100.0)

    lz1 = PSY.LoadZone(;
        input_basis=u"CU",
        name="Zone_1_load_zone",
        peak_active_power=0.0,
        peak_reactive_power=0.0,
        base_power=100.0,
    )

    lz2 = PSY.LoadZone(;
        input_basis=u"CU",
        name="Zone_2_load_zone",
        peak_active_power=0.0,
        peak_reactive_power=0.0,
        base_power=100.0,
    )

    n1 = PSY.ACBus(;
        input_basis=u"CU",
        number=101,
        name="node101",
        available=true,
        bustype=PSY.ACBusTypes.PQ,
        angle=0.0,
        magnitude=1.0,
        voltage_limits=(min=0.9, max=1.1),
        base_voltage=138.0,
        area=z1,
        load_zone=lz1,
    )

    n2 = PSY.ACBus(;
        input_basis=u"CU",
        number=102,
        name="node102",
        available=true,
        bustype=PSY.ACBusTypes.PQ,
        angle=0.0,
        magnitude=1.0,
        voltage_limits=(min=0.9, max=1.1),
        base_voltage=138.0,
        area=z2,
        load_zone=lz2,
    )

    ###################
    ### Time Series ###
    ###################

    tstamp_2024_ops = collect(
        DateTime("1/1/2024  0:00:00", "d/m/y  H:M:S"):Hour(1):DateTime(
            "1/1/2024  23:00:00",
            "d/m/y  H:M:S",
        ),
    )
    tstamp_2028_ops = collect(
        DateTime("1/1/2028  0:00:00", "d/m/y  H:M:S"):Hour(1):DateTime(
            "1/1/2028  23:00:00",
            "d/m/y  H:M:S",
        ),
    )

    tstamp_ops = vcat(tstamp_2024_ops, tstamp_2028_ops)
    tstamp_inv = [
        DateTime("1/1/2024  0:00:00", "d/m/y  H:M:S"),
        DateTime("1/1/2028  0:00:00", "d/m/y  H:M:S"),
    ]

    ####################
    ##### Thermals #####
    ####################

    tech_financials = TechnologyFinancialData(;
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

    thermals = collect(get_components(ThermalStandard, sys))
    var_cost = PSY.get_variable_operation_cost.(get_operation_cost.(thermals))
    op_cost = get_proportional_term.(get_value_curve.(var_cost))

    cheap_th_ixs = 2:4
    exp_th_ixs = [1, 5]
    cheap_th_var_cost = mean(op_cost[cheap_th_ixs])
    exp_th_var_cost = mean(op_cost[exp_th_ixs])

    initial_cap_cheap = 100.0
    initial_cap_exp = 100.0
    # From Conservative 2024-ABT CAPEX: year 2024
    coal_igcc_capex = 6937.377 # $/kW
    coal_new_capex = 3823.56 # $/kW

    coal_igcc_capex_2028 = 6869.263 # $/kW
    coal_new_capex_2028 = 3664.307 # $/kW

    ts_th_cheap_inv_capex = SingleTimeSeries(
        "inv_capex",
        TimeArray(tstamp_inv, [1.0, coal_igcc_capex / coal_igcc_capex_2028]),
    )
    #
    ts_th_exp_inv_capex = SingleTimeSeries(
        "inv_capex",
        TimeArray(tstamp_inv, [1.0, coal_new_capex / coal_new_capex_2028]),
    )
    #, coal_new_capex / coal_new_capex_2028
    t_th = SupplyTechnology{PSY.ThermalStandard}(;
        prime_mover_type=PrimeMovers.ST,
        capital_costs=PSIP.CapitalCost(LinearCurve(coal_igcc_capex * 1000.0), 0.0),
        available=true,
        name="cheap_thermal",
        fuel=[ThermalFuels.COAL],
        power_systems_type="ThermalStandard",
        operation_costs=ThermalGenerationCost(
            variable_operation_cost=EnergyInputCurve(
                LinearCurve(cheap_th_var_cost),
                MMBtu,
                1.12,
                USD / MMBtu,
            ),
            fixed=0.0,
            start_up=0.0,
            shut_down=0.0,
        ),#LinearCurve(0.0),
        capacity_limits=(min=0.0, max=3000.0),
        outage_factor=(planned=0.08, forced=0.0),
        region=[z1],
        unit_size=250.0,
        financial_data=tech_financials,
    )

    t_th_exp = SupplyTechnology{PSY.ThermalStandard}(;
        prime_mover_type=PrimeMovers.ST,
        capital_costs=PSIP.CapitalCost(LinearCurve(coal_new_capex * 1000.0), 0.0),
        available=true,
        name="expensive_thermal",
        fuel=[ThermalFuels.COAL],
        power_systems_type="ThermalStandard",
        operation_costs=ThermalGenerationCost(
            variable_operation_cost=CostCurve(LinearCurve(exp_th_var_cost)),
            fixed=0.0,
            start_up=0.0,
            shut_down=0.0,
        ),
        capacity_limits=(min=0.0, max=3000.0),
        outage_factor=(planned=0.05, forced=0.0),
        region=[z2],
        unit_size=75.0,
        financial_data=tech_financials,
    )

    ts_thermal_2024 = SingleTimeSeries(;
        data=TimeArray(tstamp_2024_ops, ones(24)),
        name="ops_variable_cap_factor",
    )
    ts_thermal_2028 = SingleTimeSeries(;
        data=TimeArray(tstamp_2028_ops, ones(24)),
        name="ops_variable_cap_factor",
    )
    #####################
    ##### Renewable #####
    #####################

    #### Wind ####
    local_path = @__DIR__
    data = CSV.read(joinpath(local_path, "data_utils/ts_data.csv"), DataFrame)
    wind_ts_vec = data[!, "Wind"] ./ 451.0
    renewables = collect(get_components(RenewableDispatch, sys))
    wind_op_costs =
        get_proportional_term.(
            get_value_curve.(
                PSY.get_variable_operation_cost.(get_operation_cost.(renewables))
            )
        )
    wind_op_cost = mean(wind_op_costs)
    # initial_cap_wind = sum(get_max_active_power.(renewables))
    initial_cap_wind = 0.0
    # From Conservative 2024-ABT CAPEX: year 2024 for Wind Class 4 Technology 1
    wind_capex = 1577.392 # $/kW
    wind_capex_2028 = 1522.152 #

    ts_wind_2024_data = wind_ts_vec[1:24]
    ts_wind_2028_data = wind_ts_vec[1:24]

    #ts_wind = SingleTimeSeries("ops_variable_cap_factor", TimeArray(tstamp_ops, vcat(ts_wind_2024, ts_wind_2028)))
    ts_wind_2024 = SingleTimeSeries(;
        data=TimeArray(tstamp_2024_ops, ts_wind_2024_data),
        name="ops_variable_cap_factor",
    )
    ts_wind_2028 = SingleTimeSeries(;
        data=TimeArray(tstamp_2028_ops, ts_wind_2028_data),
        name="ops_variable_cap_factor",
    )

    ts_wind_inv_capex = SingleTimeSeries(
        "inv_capex",
        TimeArray(tstamp_inv, [1.0, wind_capex / wind_capex_2028]),
    )

    t_wind = SupplyTechnology{PSY.RenewableDispatch}(;
        prime_mover_type=PrimeMovers.WT,
        capital_costs=PSIP.CapitalCost(LinearCurve(wind_capex * 1000.0), 0.0), # to $/MW
        available=true,
        name="wind",
        fuel=[ThermalFuels.OTHER],
        power_systems_type="RenewableDispatch",
        operation_costs=ThermalGenerationCost(
            variable_operation_cost=CostCurve(LinearCurve(0.0)),
            fixed=wind_op_cost,
            start_up=0.0,
            shut_down=0.0,
        ),
        capacity_limits=(min=0.0, max=300.0),
        outage_factor=(planned=0.08, forced=0.0),
        region=[z2],
        financial_data=tech_financials,
    )

    #### Solar ###
    pv1_ts = data[!, "SolarPV1"] ./ 384.0
    pv2_ts = data[!, "SolarPV2"] ./ 384.0

    # From Conservative 2024-ABT CAPEX: year 2024 for Utility PV Class 4 
    pv_capex = 1575.766 # $/kW
    pv_capex_2028 = 1189.247 #

    ts_pv1_2024_data = pv1_ts[1:24]
    ts_pv1_2028_data = pv1_ts[1:24]
    ts_pv2_2024_data = pv2_ts[1:24]
    ts_pv2_2028_data = pv2_ts[1:24]

    #ts_wind = SingleTimeSeries("ops_variable_cap_factor", TimeArray(tstamp_ops, vcat(ts_wind_2024, ts_wind_2028)))
    ts_pv1_2024 = SingleTimeSeries(;
        data=TimeArray(tstamp_2024_ops, ts_pv1_2024_data),
        name="ops_variable_cap_factor",
    )
    ts_pv1_2028 = SingleTimeSeries(;
        data=TimeArray(tstamp_2028_ops, ts_pv1_2028_data),
        name="ops_variable_cap_factor",
    )

    ts_pv2_2024 = SingleTimeSeries(;
        data=TimeArray(tstamp_2024_ops, ts_pv2_2024_data),
        name="ops_variable_cap_factor",
    )
    ts_pv2_2028 = SingleTimeSeries(;
        data=TimeArray(tstamp_2028_ops, ts_pv2_2028_data),
        name="ops_variable_cap_factor",
    )

    ts_pv1_inv_capex = SingleTimeSeries(
        "inv_capex",
        TimeArray(tstamp_inv, [1.0, pv_capex / pv_capex_2028]),
    )
    ts_pv2_inv_capex = SingleTimeSeries(
        "inv_capex",
        TimeArray(tstamp_inv, [1.0, pv_capex / pv_capex_2028]),
    )

    t_pv1 = SupplyTechnology{PSY.RenewableDispatch}(;
        prime_mover_type=PrimeMovers.PVe,
        capital_costs=PSIP.CapitalCost(LinearCurve(pv_capex * 1000.0), 0.0), # to $/MW
        available=true,
        name="PV1",
        fuel=[ThermalFuels.OTHER],
        power_systems_type="RenewableDispatch",
        operation_costs=ThermalGenerationCost(
            variable_operation_cost=CostCurve(LinearCurve(0.0)),
            fixed=0.0,
            start_up=0.0,
            shut_down=0.0,
        ),
        capacity_limits=(min=0.0, max=1e8),
        outage_factor=(planned=0.08, forced=0.0),
        region=[z1],
        financial_data=tech_financials,
    )

    t_pv2 = SupplyTechnology{PSY.RenewableDispatch}(;
        prime_mover_type=PrimeMovers.PVe,
        capital_costs=PSIP.CapitalCost(LinearCurve(pv_capex * 1000.0), 0.0), # to $/MW
        available=true,
        name="PV2",
        fuel=[ThermalFuels.OTHER],
        power_systems_type="RenewableDispatch",
        operation_costs=ThermalGenerationCost(
            variable_operation_cost=CostCurve(LinearCurve(0.0)),
            fixed=0.0,
            start_up=0.0,
            shut_down=0.0,
        ),
        capacity_limits=(min=0.0, max=1e8),
        outage_factor=(planned=0.08, forced=0.0),
        region=[z2],
        financial_data=tech_financials,
    )

    #############################################################
    ######## Retirement, Retrofits, and Existing Capacity #######
    #############################################################

    # Named explicitly: the container iteration order is not stable across Julia versions.
    existing_thermal = ["Park City", "Solitude", "Alta"]
    candidate_thermal = ["Sundance", "Brighton"]

    retro1 = RetrofitPotential(
        eligible_generators=candidate_thermal,
        retrofit_efficiency=0.5,
        retrofit_cost=LinearCurve(0.0),
    )

    retire1 = RetirementPotential(
        eligible_generators=candidate_thermal,
        retirement_cost=LinearCurve(0.0),
    )

    retro2 =
        RetrofitPotential(eligible_generators=existing_thermal, retrofit_efficiency=0.9)

    retire2 = RetirementPotential(
        eligible_generators=candidate_thermal,
        retirement_cost=LinearCurve(0.0),
    )

    existing = ExistingDevices(existing_devices=existing_thermal)
    existing2 = ExistingDevices(existing_devices=["Solitude", "dummy name", "Alta"])

    ########################
    ######## Storage #######
    ########################
    stor_kw_capex = 1343.15 #$/kW
    stor_kwh_capex = 745.25 #$/kW
    t_stor = StorageTechnology{PSY.EnergyReservoirStorage}(;
        name="test_storage",
        region=[z1],
        storage_tech=StorageTech.LIB,
        capacity_limits_discharge=(min=0.0, max=300.0),
        capacity_limits_energy=(min=0.0, max=1000.0),
        power_systems_type="EnergyReservoirStorage",
        prime_mover_type=PrimeMovers.BT,
        available=true,
        capital_costs=PSIP.StorageCapitalCost(
            LinearCurve(0.0),
            LinearCurve(stor_kw_capex * 1000),
            LinearCurve(stor_kwh_capex * 1000),
            0.0,
        ),
        operation_costs=StorageCost(
            charge_variable_cost=CostCurve(LinearCurve(0.0)),
            discharge_variable_cost=CostCurve(LinearCurve(0.0)),
            fixed=0.0,
        ),
        unit_size_discharge=10.0,
        unit_size_energy=10.0,
        financial_data=tech_financials,
    )
    ts_sto_2024 = SingleTimeSeries(;
        data=TimeArray(tstamp_2024_ops, ts_wind_2024_data),
        name="ops_variable_cap_factor",
    )
    ts_sto_2028 = SingleTimeSeries(;
        data=TimeArray(tstamp_2028_ops, ts_wind_2028_data),
        name="ops_variable_cap_factor",
    )

    #####################
    ######## Load #######
    #####################

    loads = collect(get_components(PowerLoad, sys))

    load_b_ts = data[!, "node_b"]
    load_c_ts = data[!, "node_c"]
    load_d_ts = data[!, "node_d"]

    ts_load_b_2024 = load_b_ts[1:24]
    ts_load_b_2028 = load_b_ts[1:24]

    ts_load_c_2024 = load_c_ts[1:24]
    ts_load_c_2028 = load_c_ts[1:24]

    ts_load_d_2024 = load_d_ts[1:24]
    ts_load_d_2028 = load_d_ts[1:24]

    ts_demand_b_2024 = SingleTimeSeries(
        "ops_peak_load",
        TimeArray(tstamp_2024_ops, ts_load_b_2024),
        #scaling_factor_multiplier=get_peak_load,
    )
    ts_demand_b_2028 = SingleTimeSeries(
        "ops_peak_load",
        TimeArray(tstamp_2028_ops, ts_load_b_2028),
        #scaling_factor_multiplier=get_peak_load,
    )

    t_demand_b = ProjectedDemand{PSY.PowerLoad}(
        financial_data=tech_financials,
        #load_growth=0.05,
        name="demand_b",
        available=true,
        power_systems_type="PowerLoad",
        region=[z1],
        value_of_lost_load=10_000.0,
        peak_demand_mw=120.0,
        construction_year=2030,
        #peak_load=peak_load,
    )

    ts_demand_c_2024 = SingleTimeSeries(
        "ops_peak_load",
        TimeArray(tstamp_2024_ops, ts_load_c_2024),
        #scaling_factor_multiplier=get_peak_load,
    )
    ts_demand_c_2028 = SingleTimeSeries(
        "ops_peak_load",
        TimeArray(tstamp_2028_ops, ts_load_c_2028),
        #scaling_factor_multiplier=get_peak_load,
    )

    t_demand_c = ProjectedDemand{PSY.PowerLoad}(
        financial_data=tech_financials,
        #load_growth=0.05,
        name="demand_c",
        available=true,
        power_systems_type="PowerLoad",
        region=[z1],
        #peak_load=peak_load,
    )

    ts_demand_d_2024 =
        SingleTimeSeries("ops_peak_load", TimeArray(tstamp_2024_ops, ts_load_d_2024))
    ts_demand_d_2028 =
        SingleTimeSeries("ops_peak_load", TimeArray(tstamp_2028_ops, ts_load_d_2028))

    t_demand_d = ProjectedDemand{PSY.PowerLoad}(
        financial_data=tech_financials,
        name="demand_d",
        available=true,
        power_systems_type="PowerLoad",
        region=[z2],
    )

    demand_technology = DemandSideTechnology{PSY.PowerLoad}(
        name="test_demand",
        available=true,
        power_systems_type="PowerLoad",
        region=[z1],
        capital_costs=CapitalCost(LinearCurve(1000.0), 0.0),
        financial_data=tech_financials,
    )

    ########################
    ##### Transmission #####
    ########################

    line = AggregateTransportTechnology{PSY.ACBranch}(
        name="test_branch",
        start_region=z1,
        end_region=z2,
        capacity_limits=(min=0.0, max=900.0),
        line_loss=0.05,
        capital_costs=PSIP.CapitalCost(LinearCurve(5000.0), 0.0),
        available=true,
        power_systems_type=string(nameof(PSY.ACBranch)),
        financial_data=tech_financials,
    )

    line2 = AggregateTransportTechnology{PSY.ACBranch}(
        name="test_branch2",
        start_region=z1,
        end_region=z2,
        capacity_limits=(min=0.0, max=900.0),
        line_loss=0.05,
        capital_costs=PSIP.CapitalCost(LinearCurve(5000.0), 0.0),
        available=true,
        power_systems_type=string(nameof(PSY.ACBranch)),
        financial_data=tech_financials,
    )

    acline = NodalACTransportTechnology{PSY.ACBranch}(
        name="test",
        available=true,
        power_systems_type=string(nameof(PSY.ACBranch)),
        capacity_limits=(min=0.0, max=900.0),
        capital_costs=PSIP.CapitalCost(LinearCurve(5000.0), 0.0),
        start_node=n1,
        end_node=n2,
        financial_data=tech_financials,
        reactance=1.0,
    )

    ts_line_2024 = SingleTimeSeries(;
        data=TimeArray(tstamp_2024_ops, ts_wind_2024_data),
        name="ops_variable_cap_factor",
    )
    ts_line_2028 = SingleTimeSeries(;
        data=TimeArray(tstamp_2028_ops, ts_wind_2028_data),
        name="ops_variable_cap_factor",
    )

    ########################
    ##### Requirements #####
    ########################

    carbon_tax = CarbonTax(; name="test_tax", available=true, target_year=2030)
    carbon_cap = CarbonCaps(; name="test_cap", available=true, target_year=2030)

    crm = CapacityReserveMargin(; name="test_crm", available=true, target_year=2030)

    matching = HourlyMatching(; name="hourly_matching", available=true)
    max_req =
        MaximumCapacityRequirements(; name="test_max", available=true, target_year=2030)
    min_req =
        MinimumCapacityRequirements(; name="test_min", available=true, target_year=2030)

    esr = EnergyShareRequirements(;
        name="test_esr",
        available=true,
        generation_fraction_requirement=0.5,
    )

    #####################
    ##### Portfolio #####
    #####################

    # Build portfolio with base_system
    p_5bus = Portfolio(sys)

    #Regions
    PSIP.add_topology!(p_5bus, z1)
    PSIP.add_topology!(p_5bus, z2)
    PSIP.add_topology!(p_5bus, lz1)
    PSIP.add_topology!(p_5bus, lz2)
    PSIP.add_topology!(p_5bus, n1)
    PSIP.add_topology!(p_5bus, n2)

    #Supply
    PSIP.add_technology!(p_5bus, t_th)
    PSIP.add_technology!(p_5bus, t_wind)
    PSIP.add_technology!(p_5bus, t_pv1)
    PSIP.add_technology!(p_5bus, t_pv2)
    PSIP.add_technology!(p_5bus, t_th_exp)

    #Demands
    PSIP.add_technology!(p_5bus, t_demand_b)
    PSIP.add_technology!(p_5bus, t_demand_c)
    PSIP.add_technology!(p_5bus, t_demand_d)
    PSIP.add_technology!(p_5bus, demand_technology)

    #storage
    PSIP.add_technology!(p_5bus, t_stor)

    #Transmission
    PSIP.add_technology!(p_5bus, line)
    PSIP.add_technology!(p_5bus, line2)
    PSIP.add_technology!(p_5bus, acline)

    #Policy requirement
    PSIP.add_requirement!(p_5bus, carbon_tax)
    PSIP.add_requirement!(p_5bus, carbon_cap)
    PSIP.add_requirement!(p_5bus, crm)
    PSIP.add_requirement!(p_5bus, matching)
    PSIP.add_requirement!(p_5bus, min_req)
    PSIP.add_requirement!(p_5bus, max_req)
    PSIP.add_requirement!(p_5bus, esr)

    #Supplemental attributes
    PSIP.add_supplemental_attribute!(p_5bus, t_th_exp, retro1)
    PSIP.add_supplemental_attribute!(p_5bus, t_th_exp, retire1)
    # cheap_thermal (the source) can be retrofitted into expensive_thermal (the option)
    PSIP.add_supplemental_attribute!(p_5bus, t_th, retro2)
    PSIP.add_supplemental_attribute!(p_5bus, t_th_exp, retro2)
    PSIP.add_supplemental_attribute!(p_5bus, t_th, retire2)
    PSIP.add_supplemental_attribute!(p_5bus, t_th, existing)
    PSIP.add_supplemental_attribute!(p_5bus, t_th_exp, existing2)

    #Time series
    PSIP.add_time_series!(p_5bus, t_th, ts_th_cheap_inv_capex)
    PSIP.add_time_series!(p_5bus, t_th_exp, ts_th_exp_inv_capex)
    PSIP.add_time_series!(
        p_5bus,
        t_th,
        ts_thermal_2024;
        features=Dict("year" => "2024", "rep_day" => 1),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_th,
        ts_thermal_2028;
        features=Dict("year" => "2028", "rep_day" => 2),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_th_exp,
        ts_thermal_2024;
        features=Dict("year" => "2024", "rep_day" => 1),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_th_exp,
        ts_thermal_2028;
        features=Dict("year" => "2028", "rep_day" => 2),
    )

    PSIP.add_time_series!(
        p_5bus,
        t_wind,
        ts_wind_2024;
        features=Dict("year" => "2024", "rep_day" => 1),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_wind,
        ts_wind_2028;
        features=Dict("year" => "2028", "rep_day" => 2),
    )
    PSIP.add_time_series!(p_5bus, t_wind, ts_wind_inv_capex)

    PSIP.add_time_series!(
        p_5bus,
        t_pv1,
        ts_pv1_2024;
        features=Dict("year" => "2024", "rep_day" => 1),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_pv1,
        ts_pv1_2028;
        features=Dict("year" => "2028", "rep_day" => 2),
    )
    PSIP.add_time_series!(p_5bus, t_pv1, ts_pv1_inv_capex)
    PSIP.add_time_series!(
        p_5bus,
        t_pv2,
        ts_pv2_2024;
        features=Dict("year" => "2024", "rep_day" => 1),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_pv2,
        ts_pv2_2028;
        features=Dict("year" => "2028", "rep_day" => 2),
    )
    PSIP.add_time_series!(p_5bus, t_pv2, ts_pv2_inv_capex)

    PSIP.add_time_series!(
        p_5bus,
        t_stor,
        ts_sto_2024;
        features=Dict("year" => "2024", "rep_day" => 1),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_stor,
        ts_sto_2028;
        features=Dict("year" => "2028", "rep_day" => 2),
    )

    PSIP.add_time_series!(
        p_5bus,
        line,
        ts_line_2024;
        features=Dict("year" => "2024", "rep_day" => 1),
    )
    PSIP.add_time_series!(
        p_5bus,
        line,
        ts_line_2028;
        features=Dict("year" => "2028", "rep_day" => 2),
    )

    PSIP.add_time_series!(
        p_5bus,
        t_demand_b,
        ts_demand_b_2024;
        features=Dict("year" => "2024", "rep_day" => 1),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_demand_b,
        ts_demand_b_2028;
        features=Dict("year" => "2028", "rep_day" => 2),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_demand_c,
        ts_demand_c_2024;
        features=Dict("year" => "2024", "rep_day" => 1),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_demand_c,
        ts_demand_c_2028;
        features=Dict("year" => "2028", "rep_day" => 2),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_demand_d,
        ts_demand_d_2024;
        features=Dict("year" => "2024", "rep_day" => 1),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_demand_d,
        ts_demand_d_2028;
        features=Dict("year" => "2028", "rep_day" => 2),
    )

    PSIP.add_time_series!(
        p_5bus,
        t_th,
        ts_thermal_2024;
        features=Dict("year" => "2024", "rep_day" => 3),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_th,
        ts_thermal_2028;
        features=Dict("year" => "2028", "rep_day" => 4),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_th_exp,
        ts_thermal_2024;
        features=Dict("year" => "2024", "rep_day" => 3),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_th_exp,
        ts_thermal_2028;
        features=Dict("year" => "2028", "rep_day" => 4),
    )

    PSIP.add_time_series!(
        p_5bus,
        t_wind,
        ts_wind_2024;
        features=Dict("year" => "2024", "rep_day" => 3),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_wind,
        ts_wind_2028;
        features=Dict("year" => "2028", "rep_day" => 4),
    )

    PSIP.add_time_series!(
        p_5bus,
        t_pv1,
        ts_pv1_2024;
        features=Dict("year" => "2024", "rep_day" => 3),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_pv1,
        ts_pv1_2028;
        features=Dict("year" => "2028", "rep_day" => 4),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_pv2,
        ts_pv2_2024;
        features=Dict("year" => "2024", "rep_day" => 3),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_pv2,
        ts_pv2_2028;
        features=Dict("year" => "2028", "rep_day" => 4),
    )

    PSIP.add_time_series!(
        p_5bus,
        t_stor,
        ts_sto_2024;
        features=Dict("year" => "2024", "rep_day" => 3),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_stor,
        ts_sto_2028;
        features=Dict("year" => "2028", "rep_day" => 4),
    )

    PSIP.add_time_series!(
        p_5bus,
        line,
        ts_line_2024;
        features=Dict("year" => "2024", "rep_day" => 3),
    )
    PSIP.add_time_series!(
        p_5bus,
        line,
        ts_line_2028;
        features=Dict("year" => "2028", "rep_day" => 4),
    )

    PSIP.add_time_series!(
        p_5bus,
        t_demand_b,
        ts_demand_b_2024;
        features=Dict("year" => "2024", "rep_day" => 3),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_demand_b,
        ts_demand_b_2028;
        features=Dict("year" => "2028", "rep_day" => 4),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_demand_c,
        ts_demand_c_2024;
        features=Dict("year" => "2024", "rep_day" => 3),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_demand_c,
        ts_demand_c_2028;
        features=Dict("year" => "2028", "rep_day" => 4),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_demand_d,
        ts_demand_d_2024;
        features=Dict("year" => "2024", "rep_day" => 3),
    )
    PSIP.add_time_series!(
        p_5bus,
        t_demand_d,
        ts_demand_d_2028;
        features=Dict("year" => "2028", "rep_day" => 4),
    )
    return p_5bus
end
