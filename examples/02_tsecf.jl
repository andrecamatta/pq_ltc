# =============================================================================
# Example 2 — TSECF: The Cash Flow Ladder
# =============================================================================
#
# The Term Structure of Expected Cash Flows (TSECF) is the foundation.
# It answers: "How much cash does the bank EXPECT to receive and pay out
# at each time horizon?"
#
# Cash flows are bucketed into Basel-inspired maturity buckets:
#   overnight, 1w, 2w, 1m, 2m, 3m, 6m, 9m, 1y, 2y, 5y, >5y
#
# Convention:
#   Positive = cash INFLOW to the bank (loan repayments, interest received)
#   Negative = cash OUTFLOW from the bank (deposits returned, interest paid)
#   Net = Inflow + Outflow (can be positive or negative per bucket)
# =============================================================================

using Pkg; Pkg.activate(joinpath(@__DIR__, ".."))
using LiquidityTermCurves
using Dates, DataFrames, CairoMakie

p, _ = load_stylized_bank(joinpath(@__DIR__, "..", "data", "aggressive_bank.toml"))
horizon = p.t0 + Year(10)

# ── Step 1: A single contract ────────��───────────────────────────────────

println("=" ^ 70)
println("  STEP 1: Cash flows from a single contract")
println("=" ^ 70)

bullet = filter(c -> c.id == "CORP_BULLET_1Y", p.contracts)[1]
flows_bullet = project_expected(bullet; horizon=horizon)

println()
println("  Contract: $(bullet.id)")
println("  Type: $(bullet.kind), Side: $(bullet.side)")
println("  Notional: $(Int(bullet.notional)) u.m., Rate: $(bullet.rate*100)%")
println("  Maturity: $(bullet.maturity) ($(bullet.payment_freq_months)-month payments)")
println()
println("  Expected cash flows:")
for f in flows_bullet
    sign_str = f.amount >= 0 ? "+" : ""
    println("    $(f.date)  $(sign_str)$(round(f.amount, digits=2)) u.m.  ($(f.kind))")
end
println()
println("  A bullet loan pays periodic interest (positive inflows),")
println("  then returns the full notional at maturity (large positive inflow).")

# ── Step 2: Bucket the single contract into TSECF ────────────────────────

ts_single = TSECF([flows_bullet...], p.t0)
println()
println("=" ^ 70)
println("  STEP 2: Bucketing into TSECF (single contract)")
println("=" ^ 70)
println()
println("  Each flow is assigned to a maturity bucket based on days from t0.")
println("  Buckets: overnight, 1w, 2w, 1m, 2m, 3m, 6m, 9m, 1y, 2y, 5y, >5y")
println()
nonzero = filter(row -> abs(row.cf_net) > 0.01, ts_single)
show(stdout, MIME"text/plain"(), nonzero); println()

# ── Step 3: Full portfolio TSECF ─────────────────────────────────────────

println()
println("=" ^ 70)
println("  STEP 3: Full portfolio TSECF")
println("=" ^ 70)
println()
println("  Now we combine ALL contracts. Asset-side flows are positive,")
println("  liability-side flows are negative. The NET column shows the")
println("  bank's expected cash surplus or deficit at each horizon.")
println()

ts = TSECF(p; horizon=horizon)
show(stdout, MIME"text/plain"(), ts); println()

# Identify the most stressed bucket
worst_idx = argmin(ts.cf_net)
best_idx = argmax(ts.cf_net)
println()
println("  Largest NET deficit:  $(ts.bucket[worst_idx]) = $(round(ts.cf_net[worst_idx], digits=2)) u.m.")
println("  Largest NET surplus:  $(ts.bucket[best_idx]) = $(round(ts.cf_net[best_idx], digits=2)) u.m.")

# Short-end pressure from interbank
println()
println("  NOTE: The 3m bucket shows massive pressure because 300 u.m.")
println("  of interbank funding matures there — the bank's Achilles' heel.")

# ── Plot ───────��─────────────────────────────────────────────────────────

mkpath(joinpath(@__DIR__, "figs"))
figs = plot_term_structure(ts; title="TSECF — Aggressive Bank")
save(joinpath(@__DIR__, "figs", "02_tsecf_inout.png"), figs.inout; px_per_unit=2)
save(joinpath(@__DIR__, "figs", "02_tsecf_net.png"), figs.net; px_per_unit=2)
println()
println("  Saved: examples/figs/02_tsecf_inout.png (inflows vs outflows)")
println("  Saved: examples/figs/02_tsecf_net.png   (net flow per bucket)")
println()
println("  In the inout plot, green bars = inflows, red bars = outflows.")
println("  In the net plot, green bars = surplus, red bars = deficit.")
println("  Where net is negative, the bank EXPECTS to pay more than it")
println("  receives at that horizon.")
println()
println("  But is this a problem? The TSECF alone cannot tell us —")
println("  a deficit at 3 months might be covered by surpluses from")
println("  earlier buckets. To see the cumulative picture, we need")
println("  the TSECCF (Example 03).")
