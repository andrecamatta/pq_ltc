# Contract and portfolio types for the stylized bank.
#
# A Contract describes a deterministic or partly stochastic financial position.
# `kind` drives the projection rule in CashFlowEngine and behavioral models:
#   :bullet_loan       — corporate loan with periodic interest + bullet principal
#   :amortizing_loan   — level-payment (French/Price) amortizing loan
#   :mortgage          — amortizing loan with prepayment option
#   :zero_coupon_bond  — treasury zero-coupon
#   :term_deposit      — fixed maturity interest-bearing deposit (liability)
#   :sight_deposit     — non-maturity deposit (liability, behavioral)
#   :credit_line       — committed undrawn facility (off-balance, asset side)
#   :interbank_funding — short-term unsecured funding (liability)
#   :senior_debt       — amortizing/bullet senior bond (liability)

struct Contract
    id::String
    kind::Symbol
    side::Symbol                # :asset or :liability (or :off_balance)
    notional::Float64
    rate::Float64               # annualised
    start_date::Date
    maturity::Date
    payment_freq_months::Int    # 0 for non-scheduled
    amortization::Symbol        # :bullet, :level, :none
    metadata::Dict{Symbol,Any}
end

function Contract(; id, kind, side, notional, rate=0.0, start_date,
                    maturity, payment_freq_months=12,
                    amortization=:bullet, metadata=Dict{Symbol,Any}())
    side in (:asset, :liability, :off_balance) || error("side must be :asset, :liability or :off_balance")
    notional >= 0 || error("notional must be non-negative")
    maturity >= start_date || error("maturity must be >= start_date")
    Contract(id, kind, side, Float64(notional), Float64(rate),
             start_date, maturity, payment_freq_months, amortization, metadata)
end

struct CashFlow
    date::Date
    amount::Float64   # positive = inflow to the bank, negative = outflow
    source::String    # contract id or generator name
    kind::Symbol      # :principal, :interest, :behavioral, :fee, :default_recovery
end

# Asset holdings tracked for TSAA (Term Structure of Available Assets).
# `encumbered_until` marks dates where the asset is tied up in a repo and
# therefore not available for further liquidity generation.
mutable struct Asset
    id::String
    kind::Symbol              # :treasury, :corp_bond, :equity, :loan
    market_value::Float64
    base_haircut::Float64     # fraction 0..1 (e.g. 0.02 = 2%)
    haircut_beta::Float64     # sensitivity to σ_market
    encumbered_until::Union{Date,Nothing}
end

Asset(; id, kind, market_value, base_haircut=0.02,
       haircut_beta=0.5, encumbered_until=nothing) =
    Asset(id, kind, Float64(market_value), Float64(base_haircut),
          Float64(haircut_beta), encumbered_until)

# Portfolio = contracts + asset holdings + anchor date t0.
struct Portfolio
    t0::Date
    contracts::Vector{Contract}
    assets::Vector{Asset}
    metadata::Dict{Symbol,Any}
end

Portfolio(t0::Date; contracts=Contract[], assets=Asset[],
          metadata=Dict{Symbol,Any}()) =
    Portfolio(t0, contracts, assets, metadata)
