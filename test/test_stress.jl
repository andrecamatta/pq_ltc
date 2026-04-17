using Test, Dates
using LiquidityTermCurves

@testset "Stress scenarios (deterministic)" begin
    p, cap = load_stylized_bank(
        joinpath(@__DIR__, "..", "data", "stylized_bank.toml"))
    scen = standard_scenarios()

    # Combined scenario
    rep = apply_scenario_deterministic(p, scen[:combined];
                         horizon=p.t0 + Year(2),
                         base_unsecured_cap=cap)
    @test "gap" in names(rep.gap)
    @test length(rep.gap.gap) == length(rep.tseccf.cf_cum)

    # Combined scenario shrinks USF vs baseline
    base = apply_scenario_deterministic(p, scen[:baseline];
                          horizon=p.t0 + Year(2),
                          base_unsecured_cap=cap)
    @test sum(rep.tslgc.USF) < sum(base.tslgc.USF)

    # Deposit stress increases outflows (more negative cf_cum at short end)
    dep_run = apply_scenario_deterministic(p, scen[:deposit_run];
                          horizon=p.t0 + Year(2),
                          base_unsecured_cap=cap)
    # Under deposit run, short-term outflows are accelerated (faster runoff).
    # Check that the 6m bucket has larger outflows (more negative) than baseline.
    dep_6m = dep_run.tsecf[dep_run.tsecf.bucket .== "6m", :cf_out][1]
    base_6m = base.tsecf[base.tsecf.bucket .== "6m", :cf_out][1]
    @test dep_6m < base_6m  # more negative = larger outflows under stress
end
