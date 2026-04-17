# Term structures of cash flows and available assets.
#
# A term structure is a DataFrame indexed by maturity bucket with columns for
# inflows, outflows, and net flow (plus source breakdown if needed).

"""
    default_buckets() :: Vector{Pair{String,Tuple{Int,Int}}}

Basel-inspired bucket scheme. Each bucket is `(name, (lo_days, hi_days))`
with `hi_days = typemax(Int)` meaning "open ended".
"""
function default_buckets()
    Pair{String,Tuple{Int,Int}}[
        "overnight"  => (0, 1),
        "1w"         => (2, 7),
        "2w"         => (8, 14),
        "1m"         => (15, 30),
        "2m"         => (31, 60),
        "3m"         => (61, 90),
        "6m"         => (91, 180),
        "9m"         => (181, 270),
        "1y"         => (271, 365),
        "2y"         => (366, 730),
        "5y"         => (731, 1825),
        ">5y"        => (1826, typemax(Int)),
    ]
end

"""
    bucketize(date, t0; buckets=default_buckets()) -> String

Assign a cash-flow date to a bucket relative to the anchor `t0`.
"""
function bucketize(date::Date, t0::Date; buckets = default_buckets())
    days = Dates.value(date - t0)
    for (name, (lo, hi)) in buckets
        if days >= lo && days <= hi
            return name
        end
    end
    # Past-due → earliest bucket
    return first(buckets).first
end

"""
    TSECF(flows, t0; buckets=default_buckets()) -> DataFrame

Term Structure of Expected Cash Flows. Columns: `bucket, lo_days, cf_in,
cf_out, cf_net`. Buckets with no flows are preserved (zero rows) so that
the curve plots as a proper ladder.
"""
function TSECF(flows::Vector{CashFlow}, t0::Date;
               buckets = default_buckets())
    bnames = [b.first for b in buckets]
    lo = [b.second[1] for b in buckets]
    cf_in  = zeros(length(bnames))
    cf_out = zeros(length(bnames))
    idx_of = Dict(n => i for (i, n) in enumerate(bnames))
    for f in flows
        b = bucketize(f.date, t0; buckets=buckets)
        i = idx_of[b]
        if f.amount >= 0
            cf_in[i] += f.amount
        else
            cf_out[i] += f.amount
        end
    end
    DataFrame(bucket = bnames, lo_days = lo,
              cf_in = cf_in, cf_out = cf_out, cf_net = cf_in .+ cf_out)
end

TSECF(p::Portfolio; horizon::Date, buckets = default_buckets()) =
    TSECF(project_expected(p; horizon=horizon), p.t0; buckets=buckets)

"""
    TSECCF(tsecf) -> DataFrame

Cumulated version of TSECF. Adds column `cf_cum`.
"""
function TSECCF(ts::DataFrame)
    out = copy(ts)
    out.cf_cum = cumsum(out.cf_net)
    out
end

"""
    TSAA(assets, t0; buckets=default_buckets()) -> DataFrame

Term Structure of Available Assets. For each bucket, reports the market
value of assets *in possession* (unencumbered or whose encumbrance expires
by the bucket end).
"""
function TSAA(assets::Vector{Asset}, t0::Date;
              buckets = default_buckets())
    bnames = [b.first for b in buckets]
    hi = [b.second[2] for b in buckets]
    mv = zeros(length(bnames))
    for (i, hidays) in enumerate(hi)
        horizon = hidays == typemax(Int) ? t0 + Year(100) :
                                            t0 + Day(hidays)
        for a in assets
            if a.encumbered_until === nothing || a.encumbered_until <= horizon
                mv[i] += a.market_value
            end
        end
    end
    DataFrame(bucket = bnames, hi_days = hi, available_mv = mv)
end

TSAA(p::Portfolio; buckets = default_buckets()) =
    TSAA(p.assets, p.t0; buckets=buckets)
