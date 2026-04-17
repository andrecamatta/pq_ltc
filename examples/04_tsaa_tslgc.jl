# =============================================================================
# Example 4 — TSAA and TSLGC: The Liquidity Arsenal
# =============================================================================
#
# When the TSECCF shows a deficit, the bank needs to GENERATE liquidity.
# Two curves describe how:
#
# TSAA (Term Structure of Available Assets):
#   "What assets does the bank possess, and when are they available?"
#   An asset might be encumbered (tied up in a repo) and only becomes
#   available after the repo expires.
#
# TSLGC (Term Structure of Liquidity Generation Capacity):
#   "How much cash can the bank ACTUALLY raise from its assets?"
#   Three sources:
#     AS  = Asset Sales (sell the asset outright, receive MV × (1 - haircut))
#     RP  = Repo (borrow against the asset, extra haircut vs AS)
#     USF = Unsecured Funding (bank's credit lines from other banks)
#   Total = AS + RP + USF
#
# The HAIRCUT is crucial: you cannot sell a 100 u.m. bond for 100 u.m.
# in a crisis. The haircut reflects the market discount:
#   Treasury: ~0-2% haircut (very liquid, safe)
#   Corporate bond: ~5%+ haircut
#   Equity: ~15%+ haircut
#   Loans: effectively illiquid (no AS/RP contribution)
#
# Under stress, σ_market rises → haircuts increase → TSLGC shrinks.
# This is the "liquidity spiral" effect.
# =============================================================================

using Pkg; Pkg.activate(joinpath(@__DIR__, ".."))
using LiquidityTermCurves
using Dates, DataFrames, CairoMakie

p, cap = load_stylized_bank(joinpath(@__DIR__, "..", "data", "aggressive_bank.toml"))

# ── TSAA: What assets are available? ───────���─────────────────────────────

tsaa = TSAA(p)
println("=" ^ 70)
println("  TSAA — Term Structure of Available Assets")
println("=" ^ 70)
println()
println("  Market value of unencumbered assets available at each horizon:")
println()
show(stdout, MIME"text/plain"(), tsaa); println()

total_mv = sum(a.market_value for a in p.assets)
println()
println("  Total asset MV: $(Int(total_mv)) u.m.")
println("  All assets are currently unencumbered (no repos outstanding),")
println("  so full MV is available from the overnight bucket onward.")

# ── Haircut demonstration ───────��─────────────────────────────���──────────

println()
println("=" ^ 70)
println("  HAIRCUTS: From Market Value to Cash Proceeds")
println("=" ^ 70)
println()
println("  The TSLGC converts asset MV into realizable cash via haircuts.")
println("  Haircut model: h(σ) = h₀ + β × σ_market, capped at 100%.")
println()

for σ in [0.02, 0.10, 0.15]
    println("  σ_market = $(Int(σ*100))%:")
    for a in p.assets
        h = round(LiquidityTermCurves.dynamic_haircut(a, σ) * 100, digits=1)
        proceeds = round(LiquidityTermCurves.asset_sale_capacity(a, σ), digits=1)
        loss = round(a.market_value - proceeds, digits=1)
        println("    $(rpad(a.id, 12)) MV=$(lpad(string(Int(a.market_value)), 4))  " *
                "haircut=$(lpad(string(h), 5))%  " *
                "proceeds=$(lpad(string(proceeds), 6))  " *
                "loss=$(lpad(string(loss), 5))")
    end
    println()
end

# ── TSLGC: Baseline vs Stress ───────────────────────────────────────────

lgc_base = TSLGC(p; σ_market=0.02, unsecured_cap=cap)
lgc_stress = TSLGC(p; σ_market=0.15,
                   unsecured_cap=Dict(k => 0.2v for (k, v) in cap))

println("=" ^ 70)
println("  TSLGC — Liquidity Generation Capacity")
println("=" ^ 70)
println()
println("  BASELINE (σ=2%, full unsecured caps):")
show(stdout, MIME"text/plain"(), lgc_base[!, [:bucket, :AS, :RP, :USF, :total]]); println()

println()
println("  STRESS (σ=15%, unsecured caps × 0.2):")
show(stdout, MIME"text/plain"(), lgc_stress[!, [:bucket, :AS, :RP, :USF, :total]]); println()

# Compare at 1y bucket
row_base = lgc_base[lgc_base.bucket .== "1y", :total][1]
row_stress = lgc_stress[lgc_stress.bucket .== "1y", :total][1]
reduction = round((1 - row_stress / row_base) * 100, digits=1)

println()
println("  At the 1-year horizon:")
println("    Baseline LGC: $(round(row_base, digits=1)) u.m.")
println("    Stress LGC:   $(round(row_stress, digits=1)) u.m.")
println("    Reduction:    $(reduction)%")
println()
println("  Under stress, higher haircuts erode asset sale/repo proceeds,")
println("  AND unsecured funding shrinks (counterparties pull back).")
println("  This double squeeze is the liquidity spiral.")

# ── Plots ────────────────��───────────────────────────────────────────────

mkpath(joinpath(@__DIR__, "figs"))
fig1 = plot_term_structure(lgc_base; title="TSLGC — Baseline (σ=2%)")
save(joinpath(@__DIR__, "figs", "04_tslgc_baseline.png"), fig1; px_per_unit=2)

fig2 = plot_term_structure(lgc_stress; title="TSLGC — Stress (σ=15%, caps×0.2)")
save(joinpath(@__DIR__, "figs", "04_tslgc_stress.png"), fig2; px_per_unit=2)

println()
println("  Saved: examples/figs/04_tslgc_baseline.png")
println("  Saved: examples/figs/04_tslgc_stress.png")
println()
println("  Next: Example 05 → The Verdict (Liquidity Gap)")
