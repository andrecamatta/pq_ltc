# =============================================================================
# Example 3 — TSECCF: The Running Total
# =============================================================================
#
# The TSECCF is simply the cumulative sum of the TSECF's net column.
# It answers: "Up to each horizon, does the bank have enough cumulative
# cash inflows to cover its cumulative outflows?"
#
# Interpretation:
#   TSECCF > 0 at bucket k → up to horizon k, inflows exceed outflows
#   TSECCF < 0 at bucket k → cash shortfall: the bank needs additional
#                              liquidity from somewhere
#
# The minimum of the TSECCF curve identifies the "most vulnerable horizon" —
# the point in time where the bank's cumulative cash position is weakest.
# =============================================================================

using Pkg; Pkg.activate(joinpath(@__DIR__, ".."))
using LiquidityTermCurves
using Dates, DataFrames, CairoMakie

p, _ = load_stylized_bank(joinpath(@__DIR__, "..", "data", "aggressive_bank.toml"))
horizon = p.t0 + Year(10)

ts = TSECF(p; horizon=horizon)
tsc = TSECCF(ts)

println("=" ^ 70)
println("  TSECCF — Cumulative Expected Cash Flows")
println("=" ^ 70)
println()
println("  Each row shows the RUNNING TOTAL of expected net cash flows")
println("  from the overnight bucket up to that horizon.")
println()
show(stdout, MIME"text/plain"(), tsc[!, [:bucket, :cf_net, :cf_cum]]); println()

# ── Identify the critical horizon ────────────────────────────────────────

imin = argmin(tsc.cf_cum)
min_val = round(tsc.cf_cum[imin], digits=2)

println()
println("=" ^ 70)
println("  INTERPRETATION")
println("=" ^ 70)
println()
println("  Most vulnerable horizon: $(tsc.bucket[imin])")
println("  Cumulative cash position: $(min_val) u.m.")
println()

if min_val < 0
    println("  The TSECCF goes NEGATIVE at $(tsc.bucket[imin])!")
    println("  This means the bank's expected cash inflows up to that point")
    println("  are INSUFFICIENT to cover its expected outflows.")
    println()
    println("  The bank must find additional liquidity of at least")
    println("  $(abs(min_val)) u.m. to survive to that horizon.")
else
    println("  The TSECCF stays positive throughout — expected cash flows")
    println("  alone can cover all obligations. But this is under the")
    println("  EXPECTED scenario. Stress would change the picture.")
end

# Show which buckets are negative
neg_buckets = filter(row -> row.cf_cum < 0, tsc)
if nrow(neg_buckets) > 0
    println()
    println("  Buckets with cumulative deficit:")
    for row in eachrow(neg_buckets)
        println("    $(rpad(row.bucket, 10))  cf_cum = $(round(row.cf_cum, digits=2)) u.m.")
    end
end

println()
println("  HOW the bank covers these gaps — through asset sales, repos,")
println("  and unsecured funding — is what TSAA and TSLGC reveal.")
println("  See Example 04.")

# ── Plot ────────────��───────────────────────────────────────────────���────

mkpath(joinpath(@__DIR__, "figs"))
fig = plot_tsecf_tseccf_combined(ts, tsc;
        title="TSECF and TSECCF — Aggressive Bank")
save(joinpath(@__DIR__, "figs", "03_tsecf_tseccf.png"), fig; px_per_unit=2)

println()
println("  Saved: examples/figs/03_tsecf_tseccf.png")
println()
println("  Top panel: TSECF bars (per-bucket flows)")
println("  Bottom panel: TSECCF line (running total)")
println("  Red shading = cumulative deficit zones")
println("  Annotation = most vulnerable horizon")
