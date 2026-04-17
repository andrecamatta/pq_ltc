using Test, Dates
using LiquidityTermCurves
using DataFrames

@testset "TermStructures" begin
    t0 = Date(2026,1,1)
    @test bucketize(t0, t0) == "overnight"
    @test bucketize(t0 + Day(10), t0) == "2w"
    @test bucketize(t0 + Day(200), t0) == "9m"
    @test bucketize(t0 + Year(6), t0) == ">5y"

    c_in  = Contract(id="L", kind=:bullet_loan, side=:asset,
                     notional=1000.0, rate=0.10,
                     start_date=t0, maturity=t0+Year(1),
                     payment_freq_months=12, amortization=:bullet)
    c_out = Contract(id="D", kind=:term_deposit, side=:liability,
                     notional=900.0, rate=0.05,
                     start_date=t0, maturity=t0+Year(1),
                     payment_freq_months=12, amortization=:bullet)
    p = Portfolio(t0; contracts=[c_in, c_out])
    ts = TSECF(p; horizon=t0+Year(2))
    @test sum(ts.cf_in) > 0
    @test sum(ts.cf_out) < 0

    tsc = TSECCF(ts)
    @test tsc.cf_cum[end] ≈ sum(ts.cf_net) atol=1e-8

    a1 = Asset(id="T1", kind=:treasury, market_value=200.0)
    a2 = Asset(id="T2", kind=:treasury, market_value=300.0,
               encumbered_until = t0 + Day(60))
    tsaa = TSAA([a1, a2], t0)
    # In the "1m" bucket only the unencumbered asset is available.
    @test tsaa.available_mv[tsaa.bucket .== "1m"][1] == 200.0
    # In ">5y", both available.
    @test tsaa.available_mv[tsaa.bucket .== ">5y"][1] == 500.0
end
