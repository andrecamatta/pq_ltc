# TOML → Portfolio loader for the stylized bank.

function _as_date(x)
    x isa Date && return x
    x isa DateTime && return Date(x)
    x isa AbstractString && return Date(x)
    error("cannot coerce $(typeof(x)) to Date")
end

function _contract_from(dict::AbstractDict)
    md = Dict{Symbol,Any}()
    for k in (:core_share, :monthly_runoff, :runoff_vol,
              :expected_draw_share)
        sk = String(k)
        haskey(dict, sk) && (md[k] = dict[sk])
    end
    Contract(
        id = dict["id"],
        kind = Symbol(dict["kind"]),
        side = Symbol(dict["side"]),
        notional = dict["notional"],
        rate = get(dict, "rate", 0.0),
        start_date = _as_date(dict["start_date"]),
        maturity = _as_date(dict["maturity"]),
        payment_freq_months = get(dict, "payment_freq_months", 12),
        amortization = Symbol(get(dict, "amortization", "bullet")),
        metadata = md,
    )
end

function _asset_from(dict::AbstractDict)
    Asset(
        id = dict["id"],
        kind = Symbol(dict["kind"]),
        market_value = dict["market_value"],
        base_haircut = get(dict, "base_haircut", 0.02),
        haircut_beta = get(dict, "haircut_beta", 0.5),
    )
end

"""
    load_stylized_bank(path) -> (portfolio, unsecured_cap)
"""
function load_stylized_bank(path::AbstractString)
    raw = TOML.parsefile(path)
    t0 = _as_date(raw["t0"])
    contracts = [_contract_from(d) for d in get(raw, "contracts", [])]
    assets    = [_asset_from(d)    for d in get(raw, "assets", [])]
    cap_raw   = get(raw, "unsecured_cap", Dict{String,Any}())
    cap = Dict{String,Float64}(k => Float64(v) for (k, v) in cap_raw)
    Portfolio(t0; contracts=contracts, assets=assets), cap
end

"""
    build_portfolio(; t0, contracts, assets) -> Portfolio

Small convenience for tests.
"""
build_portfolio(; t0::Date, contracts::Vector{Contract} = Contract[],
                  assets::Vector{Asset} = Asset[]) =
    Portfolio(t0; contracts=contracts, assets=assets)
