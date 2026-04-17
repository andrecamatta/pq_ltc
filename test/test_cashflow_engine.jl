using Test, Dates
using LiquidityTermCurves

@testset "CashFlowEngine" begin
    @testset "bullet loan" begin
        c = Contract(id="L", kind=:bullet_loan, side=:asset,
                     notional=1000.0, rate=0.10,
                     start_date=Date(2026,1,1), maturity=Date(2027,1,1),
                     payment_freq_months=12, amortization=:bullet)
        cfs = project_expected(c)
        # one interest + one principal
        interest = sum(f.amount for f in cfs if f.kind == :interest)
        principal = sum(f.amount for f in cfs if f.kind == :principal)
        @test principal ≈ 1000.0
        @test interest > 90 && interest < 110   # ACT/360 ≈ 101.4
    end

    @testset "level amortizing" begin
        c = Contract(id="M", kind=:amortizing_loan, side=:asset,
                     notional=1000.0, rate=0.12,
                     start_date=Date(2026,1,1), maturity=Date(2029,1,1),
                     payment_freq_months=12, amortization=:level)
        cfs = project_expected(c)
        tot_princ = sum(f.amount for f in cfs if f.kind == :principal)
        @test tot_princ ≈ 1000.0 atol=1e-6
    end

    @testset "sight deposit decay" begin
        c = Contract(id="D", kind=:sight_deposit, side=:liability,
                     notional=400.0,
                     start_date=Date(2026,1,1), maturity=Date(2030,1,1),
                     payment_freq_months=0, amortization=:none,
                     metadata=Dict{Symbol,Any}(:core_share=>0.7,
                                               :monthly_runoff=>0.02))
        cfs = project_expected(c; horizon=Date(2027,1,1))
        # Total outflow should equal notional (liability → sign -1).
        @test sum(f.amount for f in cfs) ≈ -400.0 atol=1e-6
    end
end
