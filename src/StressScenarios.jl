# Declarative stress scenarios (deterministic). A scenario bundles shocks on
# key model parameters (market vol, deposit runoff, unsecured funding caps).
# Scenarios are applied deterministically to TSECF/TSECCF/TSLGC.

struct Scenario
    name::Symbol
    σ_market::Float64          # absolute level of market vol (for haircuts)
    deposit_stress::Float64    # multiplier on sight-deposit monthly runoff
    unsecured_cap_mult::Float64  # scales unsecured funding caps
end

function Scenario(name::Symbol; σ_market=0.02, deposit_stress=1.0,
                  unsecured_cap_mult=1.0)
    Scenario(name, Float64(σ_market), Float64(deposit_stress),
             Float64(unsecured_cap_mult))
end

"""
    standard_scenarios() -> Dict{Symbol,Scenario}
"""
function standard_scenarios()
    Dict(
        :baseline     => Scenario(:baseline;     σ_market=0.02, deposit_stress=1.0,
                                                  unsecured_cap_mult=1.0),
        :market_crash => Scenario(:market_crash; σ_market=0.10, deposit_stress=1.2,
                                                  unsecured_cap_mult=0.5),
        :deposit_run  => Scenario(:deposit_run;  σ_market=0.04, deposit_stress=3.0,
                                                  unsecured_cap_mult=0.7),
        :combined     => Scenario(:combined;     σ_market=0.15, deposit_stress=3.5,
                                                  unsecured_cap_mult=0.2),
    )
end

"""
    apply_scenario_deterministic(portfolio, scenario; horizon, base_unsecured_cap)
        -> NamedTuple

Deterministic scenario analysis: stresses deposit runoff and haircuts, then
computes TSECF, TSECCF, TSLGC, and the liquidity gap.
"""
function apply_scenario_deterministic(p::Portfolio, s::Scenario;
        horizon::Date,
        base_unsecured_cap::Dict{String,Float64} = Dict{String,Float64}())
    # Override deposit runoff metadata for stress
    stressed_contracts = map(p.contracts) do c
        if c.kind == :sight_deposit
            md = copy(c.metadata)
            md[:monthly_runoff] = get(md, :monthly_runoff, 0.01) * s.deposit_stress
            Contract(c.id, c.kind, c.side, c.notional, c.rate,
                     c.start_date, c.maturity, c.payment_freq_months,
                     c.amortization, md)
        else
            c
        end
    end
    p_stressed = Portfolio(p.t0; contracts=collect(stressed_contracts), assets=p.assets)
    tsecf = TSECF(p_stressed; horizon=horizon)
    tseccf = TSECCF(tsecf)
    cap = Dict(k => v * s.unsecured_cap_mult for (k, v) in base_unsecured_cap)
    tslgc = TSLGC(p_stressed; σ_market=s.σ_market, unsecured_cap=cap)
    gap = liquidity_gap(tseccf, tslgc)
    (scenario=s, tsecf=tsecf, tseccf=tseccf, tslgc=tslgc, gap=gap)
end

"""
    liquidity_gap(tseccf, tslgc) -> DataFrame

Computes the residual liquidity at each bucket: counterbalancing capacity
(total) + cumulative expected cash flow. Negative values mark buckets
where the bank cannot meet its obligations.
"""
function liquidity_gap(tseccf::DataFrame, tslgc::DataFrame)
    DataFrame(bucket = tseccf.bucket,
              tseccf = tseccf.cf_cum,
              lgc_total = tslgc.total,
              gap = tseccf.cf_cum .+ tslgc.total)
end
