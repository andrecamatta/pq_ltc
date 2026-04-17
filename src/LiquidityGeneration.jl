# Liquidity Generation Capacity: how much cash can the bank raise by selling
# assets, repoing them, or tapping unsecured funding at each horizon.

"""
    dynamic_haircut(asset, σ_market) -> Float64

Linear haircut model: `h(σ) = h₀ + β·σ_market`, capped at 1.
"""
dynamic_haircut(a::Asset, σ_market::Real) = min(1.0, a.base_haircut + a.haircut_beta * σ_market)

"""
    asset_sale_capacity(asset, σ_market) -> Float64

Net proceeds from selling the asset outright (market value × (1 − haircut)).
"""
function asset_sale_capacity(a::Asset, σ_market::Real)
    a.market_value * (1 - dynamic_haircut(a, σ_market))
end

"""
    repo_capacity(asset, σ_market; repo_haircut_add=0.01) -> Float64

Cash available via repo: same as asset sale with a small extra haircut.
Asset remains on balance sheet but is encumbered for repo tenor.
"""
function repo_capacity(a::Asset, σ_market::Real; repo_haircut_add::Real = 0.01)
    a.market_value * (1 - min(1.0, dynamic_haircut(a, σ_market) + repo_haircut_add))
end

"""
    TSLGC(portfolio; σ_market=0.0, unsecured_cap=Dict(bucket=>limit))
        -> DataFrame

Term Structure of Liquidity Generation Capacity, decomposed by source:
  * AS  — asset sales (liquid assets only)
  * RP  — repo transactions (repo-eligible assets)
  * USF — unsecured funding lines available (exogenous cap per bucket)

Assets mapped to source by `kind`:
  :treasury, :corp_bond → AS, RP (repo-eligible)
  :equity              → AS only
  :loan                → neither (illiquid)
"""
function TSLGC(p::Portfolio;
               σ_market::Real = 0.0,
               unsecured_cap::Dict{String,Float64} = Dict{String,Float64}(),
               buckets = default_buckets())
    bnames = [b.first for b in buckets]
    hi = [b.second[2] for b in buckets]
    AS = zeros(length(bnames))
    RP = zeros(length(bnames))
    USF = zeros(length(bnames))
    for (i, hidays) in enumerate(hi)
        horizon = hidays == typemax(Int) ? p.t0 + Year(100) :
                                            p.t0 + Day(hidays)
        for a in p.assets
            available = a.encumbered_until === nothing ||
                        a.encumbered_until <= horizon
            available || continue
            if a.kind in (:treasury, :corp_bond)
                AS[i] += asset_sale_capacity(a, σ_market)
                RP[i] += repo_capacity(a, σ_market)
            elseif a.kind == :equity
                AS[i] += asset_sale_capacity(a, σ_market)
            end
        end
        USF[i] = get(unsecured_cap, bnames[i], 0.0)
    end
    DataFrame(bucket = bnames, hi_days = hi,
              AS = AS, RP = RP, USF = USF,
              BSL = AS .+ RP,                    # balance-sheet liquidity
              total = AS .+ RP .+ USF)
end

"""
    haircut(asset, σ_market)

Convenience re-export of the haircut function.
"""
haircut(a::Asset, σ_market::Real) = dynamic_haircut(a, σ_market)
