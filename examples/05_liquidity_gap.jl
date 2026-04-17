# =============================================================================
# Example 5 — The Verdict: Liquidity Gap
# =============================================================================
#
# The Liquidity Gap is the culmination of all four curves:
#
#   Gap(k) = TSECCF(k) + TSLGC_total(k)
#
# Interpretation:
#   Gap > 0 → The bank can meet obligations at horizon k, combining its
#             expected cash flows AND its liquidity generation capacity.
#   Gap < 0 → SHORTFALL. Even after selling assets, doing repos, and
#             tapping unsecured funding, the bank cannot pay its bills.
#             This is a liquidity crisis.
#
# We compare the baseline scenario (calm markets) with a combined stress
# scenario (market crash + deposit run + funding squeeze) to see how
# quickly a healthy bank can become illiquid.
# =============================================================================

using Pkg; Pkg.activate(joinpath(@__DIR__, ".."))
using LiquidityTermCurves
using Dates, DataFrames, CairoMakie

p, cap = load_stylized_bank(joinpath(@__DIR__, "..", "data", "aggressive_bank.toml"))
scen = standard_scenarios()
horizon = p.t0 + Year(5)

# ── Baseline scenario ────────────────────────────────────────────────────

println("=" ^ 70)
println("  LIQUIDITY GAP ANALYSIS")
println("=" ^ 70)

base = apply_scenario_deterministic(p, scen[:baseline];
        horizon=horizon, base_unsecured_cap=cap)

println()
println("  BASELINE SCENARIO")
println("  σ_market=2%, deposit runoff=normal, full unsecured caps")
println()
println("  Gap by bucket:")
for row in eachrow(base.gap)
    marker = row.gap < 0 ? " ← SHORTFALL" : ""
    println("    $(rpad(row.bucket, 10))  TSECCF=$(lpad(string(round(row.tseccf, digits=1)), 8))  " *
            "LGC=$(lpad(string(round(row.lgc_total, digits=1)), 8))  " *
            "Gap=$(lpad(string(round(row.gap, digits=1)), 8))$marker")
end

base_min = minimum(base.gap.gap)
println()
if base_min >= 0
    println("  Verdict: All gaps POSITIVE. The bank survives under baseline.")
else
    println("  Verdict: SHORTFALL detected even under baseline!")
end

# ── All scenarios comparison ────��────────────────────────────────────────

println()
println("=" ^ 70)
println("  SCENARIO COMPARISON")
println("=" ^ 70)
println()
println("  $(rpad("Scenario", 16))  $(rpad("σ_market", 10))  $(rpad("Dep.stress", 12))  " *
        "$(rpad("USF mult", 10))  Min Gap")
println("  " * "-" ^ 66)

for name in [:baseline, :market_crash, :deposit_run, :combined]
    s = scen[name]
    r = apply_scenario_deterministic(p, s; horizon=horizon,
            base_unsecured_cap=cap)
    mg = round(minimum(r.gap.gap), digits=1)
    status = mg < 0 ? " CRISIS" : " OK"
    println("  $(rpad(String(name), 16))  $(rpad(string(s.σ_market), 10))  " *
            "$(rpad(string(s.deposit_stress), 12))  " *
            "$(rpad(string(s.unsecured_cap_mult), 10))  $(lpad(string(mg), 8))$status")
end

# ── Detailed stress analysis ──────���──────────────────────────────────────

stress = apply_scenario_deterministic(p, scen[:combined];
        horizon=horizon, base_unsecured_cap=cap)

println()
println("=" ^ 70)
println("  COMBINED STRESS — Detailed Breakdown")
println("=" ^ 70)
println()
println("  σ_market=15%, deposit stress=3.5×, unsecured caps=20%")
println()

shortfall_buckets = filter(row -> row.gap < 0, stress.gap)
if nrow(shortfall_buckets) > 0
    println("  SHORTFALL BUCKETS:")
    for row in eachrow(shortfall_buckets)
        println("    $(rpad(row.bucket, 10))  gap = $(round(row.gap, digits=1)) u.m.")
    end
    println()
    println("  The bank would need at least $(round(maximum(abs.(shortfall_buckets.gap)), digits=1)) u.m.")
    println("  of additional liquidity at the worst horizon to survive.")
else
    println("  No shortfall detected even under combined stress.")
end

# ── Plots ──────────��─────────────────────────────────────────────────────

mkpath(joinpath(@__DIR__, "figs"))

# Baseline gap
figs_base = plot_liquidity_gap(base.gap; title="Baseline")
save(joinpath(@__DIR__, "figs", "05_baseline_components.png"), figs_base.components; px_per_unit=2)
save(joinpath(@__DIR__, "figs", "05_baseline_gap.png"), figs_base.gap; px_per_unit=2)

# Stress gap
figs_stress = plot_liquidity_gap(stress.gap; title="Combined Stress")
save(joinpath(@__DIR__, "figs", "05_stress_components.png"), figs_stress.components; px_per_unit=2)
save(joinpath(@__DIR__, "figs", "05_stress_gap.png"), figs_stress.gap; px_per_unit=2)

# 4-panel curve relationships for stress scenario
fig_rel = plot_curve_relationships(stress;
        title="All Curves — Combined Stress Scenario")
save(joinpath(@__DIR__, "figs", "05_curve_relationships.png"), fig_rel; px_per_unit=3)

println()
println("  Saved: examples/figs/05_baseline_components.png")
println("  Saved: examples/figs/05_baseline_gap.png")
println("  Saved: examples/figs/05_stress_components.png")
println("  Saved: examples/figs/05_stress_gap.png")
println("  Saved: examples/figs/05_curve_relationships.png")
println()
println("=" ^ 70)
println("  SUMMARY: THE FOUR CURVES AND THEIR RELATIONSHIPS")
println("=" ^ 70)
println()
println("  1. TSECF   → Expected cash flows per bucket (the raw ladder)")
println("  2. TSECCF  → Cumulative TSECF (where are the cash shortfalls?)")
println("  3. TSAA    → What assets are available to generate liquidity?")
println("     TSLGC   → How much cash can those assets actually produce?")
println("  4. Gap     → TSECCF + TSLGC (the final verdict)")
println()
println("  The curves form a pipeline:")
println("    Contracts → Cash Flows → Buckets → TSECF → TSECCF")
println("    Assets → Haircuts → TSLGC")
println("    Gap = TSECCF + TSLGC → Survive or Fail?")
