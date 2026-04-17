using Test
using LiquidityTermCurves

@testset "LiquidityTermCurves" begin
    include("test_contracts.jl")
    include("test_cashflow_engine.jl")
    include("test_term_structures.jl")
    include("test_liquidity_generation.jl")
    include("test_stress.jl")
end
