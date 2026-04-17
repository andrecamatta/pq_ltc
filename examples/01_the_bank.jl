# =============================================================================
# Example 1 — The Bank: Understanding the Balance Sheet
# =============================================================================
#
# Before we can build liquidity term curves, we need a bank. This example
# loads a stylized bank from a TOML configuration and explores its structure.
#
# KEY INSIGHT: Liquidity risk is NOT about whether assets exceed liabilities.
# It is about WHEN cash arrives versus WHEN cash departs. A perfectly solvent
# bank can fail if it cannot pay its obligations on time.
# =============================================================================

using Pkg; Pkg.activate(joinpath(@__DIR__, ".."))
using LiquidityTermCurves
using Dates, DataFrames

cfg = joinpath(@__DIR__, "..", "data", "aggressive_bank.toml")
p, cap = load_stylized_bank(cfg)

println("=" ^ 70)
println("  THE STYLIZED BANK")
println("  Anchor date: $(p.t0)")
println("=" ^ 70)

# ── T-Account: Assets vs Liabilities ────────────────────────────────────

asset_contracts = filter(c -> c.side == :asset, p.contracts)
liability_contracts = filter(c -> c.side == :liability, p.contracts)
offbalance = filter(c -> c.side == :off_balance, p.contracts)

total_asset_notional = sum(c.notional for c in asset_contracts)
total_liab_notional = sum(c.notional for c in liability_contracts)
total_asset_mv = sum(a.market_value for a in p.assets)

println()
println("  BALANCE SHEET (simplified T-account)")
println("  " * "-" ^ 66)
println("  ASSETS                              |  LIABILITIES")
println("  " * "-" ^ 66)

for c in asset_contracts
    println("  $(rpad(c.id, 20)) $(lpad(string(Int(c.notional)), 6)) u.m.  |")
end
println("  " * "-" ^ 35 * " |")
println("  $(rpad("Contract total:", 20)) $(lpad(string(Int(total_asset_notional)), 6)) u.m.  |")
println("  $(rpad("Holding MV total:", 20)) $(lpad(string(Int(total_asset_mv)), 6)) u.m.  |")
println("  " * " " ^ 37 * "|")

for c in liability_contracts
    println("  " * " " ^ 37 * "|  $(rpad(c.id, 18)) $(lpad(string(Int(c.notional)), 6)) u.m.")
end
println("  " * " " ^ 37 * "|  " * "-" ^ 30)
println("  " * " " ^ 37 * "|  $(rpad("Total:", 18)) $(lpad(string(Int(total_liab_notional)), 6)) u.m.")
println("  " * "-" ^ 66)

if !isempty(offbalance)
    println()
    println("  OFF-BALANCE SHEET")
    for c in offbalance
        println("    $(c.id)  notional=$(Int(c.notional)) u.m. ($(c.kind))")
    end
end

# ── Asset Holdings (for liquidity generation) ────────────────────────────

println()
println("  ASSET HOLDINGS (market value, for TSAA/TSLGC)")
println("  " * "-" ^ 50)
for a in p.assets
    h = "h₀=$(round(a.base_haircut*100, digits=1))%"
    println("    $(rpad(a.id, 12)) [$(rpad(string(a.kind), 10))]  " *
            "MV=$(lpad(string(Int(a.market_value)), 4)) u.m.  $h")
end

# ── Contract Details ─────────────────────────────────────────────────────

println()
println("  CONTRACT DETAILS")
println("  " * "-" ^ 50)
for c in p.contracts
    mat_years = round(Dates.value(c.maturity - c.start_date) / 365, digits=1)
    rate_pct = round(c.rate * 100, digits=1)
    println("    $(rpad(c.id, 18))  $(rpad(string(c.kind), 18))  " *
            "$(rpad(string(c.side), 11))  r=$(lpad(string(rate_pct), 4))%  " *
            "mat=$(mat_years)y")
end

# ── The Temporal Mismatch ────────────────────────────────────────────────

println()
println("=" ^ 70)
println("  WHY DOES THIS BANK FACE LIQUIDITY RISK?")
println("=" ^ 70)
println()
println("  Look at the maturity structure:")
println()
println("    SHORT-TERM liabilities (the Achilles' heel):")
println("      - INTERBANK_3M matures in 3 months (300 u.m. to repay!)")
println("      - INTERBANK_6M matures in 6 months (150 u.m.)")
println("      - SIGHT_DEP can be withdrawn at any time (300 u.m.)")
println()
println("    LONG-TERM assets (locked up for years):")
println("      - Mortgages: 15 years")
println("      - Amortizing loans: 7 years")
println("      - Bullet loans: 1 year")
println()
println("    THIN liquid buffer:")
println("      - Only 250 u.m. in liquid securities (vs 900 in loans)")
println()
println("  This is the classic maturity transformation problem.")
println("  The bank borrows short and lends long.")
println()
println("  The LIQUIDITY TERM CURVES we will build in the next examples")
println("  quantify EXACTLY how much cash the bank needs, when, and")
println("  whether its liquidity arsenal can cover the gaps.")
println()
println("  Next: Example 02 → TSECF (the cash flow ladder)")
