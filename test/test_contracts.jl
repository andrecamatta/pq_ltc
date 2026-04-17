using Test, Dates
using LiquidityTermCurves

@testset "Contracts" begin
    c = Contract(id="L1", kind=:bullet_loan, side=:asset,
                 notional=100.0, rate=0.08,
                 start_date=Date(2026,1,1), maturity=Date(2028,1,1),
                 payment_freq_months=6, amortization=:bullet)
    @test c.notional == 100.0
    @test c.side == :asset

    @test_throws ErrorException Contract(id="x", kind=:bullet_loan, side=:weird,
                 notional=1.0, start_date=Date(2026,1,1), maturity=Date(2027,1,1))

    @test_throws ErrorException Contract(id="x", kind=:bullet_loan, side=:asset,
                 notional=-1.0, start_date=Date(2026,1,1), maturity=Date(2027,1,1))

    a = Asset(id="T1", kind=:treasury, market_value=250.0, base_haircut=0.01)
    @test a.market_value == 250.0
    @test a.encumbered_until === nothing

    p = Portfolio(Date(2026,1,1); contracts=[c], assets=[a])
    @test length(p.contracts) == 1
    @test p.t0 == Date(2026,1,1)
end
