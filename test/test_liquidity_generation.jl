using Test, Dates
using LiquidityTermCurves

@testset "LiquidityGeneration" begin
    a = Asset(id="T", kind=:treasury, market_value=100.0,
              base_haircut=0.01, haircut_beta=0.5)
    @test haircut(a, 0.0) ≈ 0.01
    @test haircut(a, 0.1) ≈ 0.06

    @test asset_sale_capacity(a, 0.0) ≈ 99.0
    @test repo_capacity(a, 0.0) ≈ 98.0  # +1% extra haircut

    p = Portfolio(Date(2026,1,1);
        assets=[Asset(id="T", kind=:treasury, market_value=100.0, base_haircut=0.01),
                Asset(id="E", kind=:equity,   market_value=50.0,  base_haircut=0.15),
                Asset(id="L", kind=:loan,     market_value=500.0)])
    lgc = TSLGC(p; σ_market=0.0,
                unsecured_cap=Dict("overnight"=>10.0, "1m"=>50.0))
    @test all(lgc.AS .>= 0)
    # Loan shouldn't contribute to AS or RP
    row = lgc[lgc.bucket .== "1m", :]
    @test row.AS[1] ≈ (100*0.99 + 50*0.85) atol=1e-6
    @test row.RP[1] ≈ 100*0.98 atol=1e-6
    @test row.USF[1] ≈ 50.0
end
