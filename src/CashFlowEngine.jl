# Deterministic (expected) cash-flow projection for contracts.
#
# Convention: asset-side contracts generate positive flows for the bank
# (principal repayment, interest received); liability-side contracts generate
# negative flows (interest paid, principal returned to depositors/creditors).

sign_for_side(side::Symbol) = side == :asset ? 1.0 : -1.0

function schedule_dates(c::Contract)
    c.payment_freq_months == 0 && return Date[c.maturity]
    dates = Date[]
    d = c.start_date + Month(c.payment_freq_months)
    while d < c.maturity
        push!(dates, d)
        d += Month(c.payment_freq_months)
    end
    push!(dates, c.maturity)
    dates
end

# Year fraction ACT/360 — good enough for didactic purposes.
yearfrac(d1::Date, d2::Date) = Dates.value(d2 - d1) / 360.0

function project_bullet(c::Contract)
    sgn = sign_for_side(c.side)
    dates = schedule_dates(c)
    flows = CashFlow[]
    prev = c.start_date
    for (i, d) in enumerate(dates)
        τ = yearfrac(prev, d)
        push!(flows, CashFlow(d, sgn * c.rate * c.notional * τ, c.id, :interest))
        prev = d
    end
    push!(flows, CashFlow(c.maturity, sgn * c.notional, c.id, :principal))
    flows
end

function project_level_amortizing(c::Contract)
    # Level payment (French). Compute installment A such that PV = notional
    # using periodic rate r_per and n periods.
    sgn = sign_for_side(c.side)
    dates = schedule_dates(c)
    n = length(dates)
    r_per = c.rate * c.payment_freq_months / 12
    A = r_per == 0 ? c.notional / n :
        c.notional * r_per / (1 - (1 + r_per)^(-n))
    balance = c.notional
    flows = CashFlow[]
    for d in dates
        interest = balance * r_per
        principal = A - interest
        principal = min(principal, balance)
        balance -= principal
        push!(flows, CashFlow(d, sgn * interest, c.id, :interest))
        push!(flows, CashFlow(d, sgn * principal, c.id, :principal))
    end
    flows
end

# Expected runoff for a non-maturity (sight) deposit.
# Uses a simple exponential decay of the non-core portion; the core part
# stays indefinitely (conservatively modelled as a flow at the horizon).
function project_sight_deposit(c::Contract; horizon::Date,
                                core_share::Float64 = 0.7,
                                monthly_runoff::Float64 = 0.01)
    sgn = sign_for_side(c.side)
    core = c.notional * core_share
    noncore = c.notional * (1 - core_share)
    flows = CashFlow[]
    d = c.start_date + Month(1)
    prev_balance = noncore
    while d <= horizon && prev_balance > 1e-8
        bal = prev_balance * (1 - monthly_runoff)
        out = prev_balance - bal
        push!(flows, CashFlow(d, sgn * out, c.id, :behavioral))
        prev_balance = bal
        d += Month(1)
    end
    # Core is assumed repaid at horizon (mechanical close of books).
    push!(flows, CashFlow(horizon, sgn * (core + prev_balance), c.id, :behavioral))
    flows
end

# Expected draw on a committed credit line. Simple baseline: a fraction is
# drawn linearly over the first year, then repaid at maturity.
function project_credit_line(c::Contract;
                              expected_draw_share::Float64 = 0.2)
    # An undrawn asset-side commitment means: the bank *pays out* if drawn
    # (outflow) and gets repaid at maturity (inflow). So from bank POV:
    #   draw → outflow
    #   repay → inflow
    flows = CashFlow[]
    drawn = c.notional * expected_draw_share
    # Assume draw occurs 3 months after start.
    draw_date = min(c.start_date + Month(3), c.maturity)
    push!(flows, CashFlow(draw_date, -drawn, c.id, :behavioral))
    # Interest during drawn period.
    τ = yearfrac(draw_date, c.maturity)
    push!(flows, CashFlow(c.maturity, c.rate * drawn * τ, c.id, :interest))
    push!(flows, CashFlow(c.maturity, drawn, c.id, :principal))
    flows
end

"""
    project_expected(c::Contract; horizon::Date = c.maturity) -> Vector{CashFlow}

Return the expected (E[·]) contractual cash flows for `c`.
For behavioral instruments the default assumption set is embedded here
(overridable via `c.metadata`).
"""
function project_expected(c::Contract; horizon::Date = c.maturity)
    if c.kind == :sight_deposit
        return project_sight_deposit(c; horizon=horizon,
                core_share=get(c.metadata, :core_share, 0.7),
                monthly_runoff=get(c.metadata, :monthly_runoff, 0.01))
    elseif c.kind == :credit_line
        return project_credit_line(c;
                expected_draw_share=get(c.metadata, :expected_draw_share, 0.2))
    elseif c.amortization == :level || c.kind == :mortgage
        return project_level_amortizing(c)
    else
        return project_bullet(c)
    end
end

project_expected(p::Portfolio; horizon::Date) =
    reduce(vcat, (project_expected(c; horizon=horizon) for c in p.contracts);
           init=CashFlow[])
