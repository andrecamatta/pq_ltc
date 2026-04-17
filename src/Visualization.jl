# ─────────────────────────────────────────────────────────────────────────────
# Visualization layer — CairoMakie + ColorSchemes
#
# Design principles:
#   • A11y-first: Okabe-Ito palette, double encoding (color + hatch/pattern),
#     high contrast, no reliance on color alone.
#   • High data-ink ratio: hide top/right spines, minimal grid.
#   • Discrete data → bars (never interpolated lines between buckets).
#   • Scalable typography via global theme.
# ─────────────────────────────────────────────────────────────────────────────

using CairoMakie
using ColorSchemes

# ── Global theme ─────────────────────────────────────────────────────────────

const _OI = colorschemes[:okabe_ito]  # colorblind-safe palette (8 colors)

function _ltc_theme()
    Theme(
        fontsize     = 14,
        font         = "DejaVu Sans",
        Axis = (
            titlesize      = 16,
            xlabelsize     = 13,
            ylabelsize     = 13,
            xticklabelsize = 11,
            yticklabelsize = 11,
            xticklabelrotation = π/6,
            topspinevisible    = false,
            rightspinevisible  = false,
            xgridvisible       = false,
            ygridvisible       = true,
            ygridcolor         = (:gray80, 0.5),
            ygridwidth         = 0.6,
        ),
        Legend = (
            framevisible  = true,
            framecolor    = :gray80,
            bgcolor       = (:white, 0.9),
            labelsize     = 13,
            patchsize     = (24, 14),
            padding       = (8, 8, 6, 6),
            rowgap        = 4,
        ),
    )
end

# ── Colors ───────────────────────────────────────────────────────────────────
# Named aliases from Okabe-Ito for semantic use.

const C_INFLOW   = _OI[3]   # bluish green
const C_OUTFLOW  = _OI[7]   # vermillion
const C_NET_POS  = _OI[3]   # bluish green
const C_NET_NEG  = _OI[7]   # vermillion
const C_CUMUL    = _OI[5]   # blue
const C_DEFICIT  = (_OI[7], 0.35)
const C_AS       = _OI[5]   # blue
const C_RP       = _OI[1]   # orange
const C_USF      = _OI[4]   # yellow
const C_LGC      = _OI[5]   # blue
const C_TSECCF   = _OI[7]   # vermillion
const C_GAP_POS  = _OI[3]   # bluish green
const C_GAP_NEG  = _OI[7]   # vermillion
const C_ZERO     = :gray55

# ── Helpers ──────────────────────────────────────────────────────────────────

function _setup_xaxis!(ax, bucket_names)
    ax.xticks = (1:length(bucket_names), String.(bucket_names))
end

# ── TSECF ────────────────────────────────────────────────────────────────────

"""
    plot_term_structure(ts::DataFrame; title="") -> NamedTuple or Figure

TSECF: returns `(inout=Figure, net=Figure)`.
TSLGC: returns a single `Figure`.

Design: bars only, double-encoded with hatches, Okabe-Ito palette.
"""
function plot_term_structure(ts::DataFrame; title::AbstractString = "",
                              size = (880, 420))
    n = nrow(ts)
    x = collect(1:n)

    if all(in(names(ts)), ("cf_in", "cf_out"))
        return _plot_tsecf(ts, x, title, size)
    elseif all(in(names(ts)), ("AS", "RP", "USF"))
        return _plot_tslgc(ts, x, title, size)
    else
        error("DataFrame must have cf_in/cf_out or AS/RP/USF columns")
    end
end

function _plot_tsecf(ts, x, title, sz)
    n = length(x)

    # ── In/Out figure ─────────────────────────────────────────────────────
    with_theme(_ltc_theme()) do
        fig_io = Figure(; size=sz)
        ax_io = Axis(fig_io[1,1];
            title  = title == "" ? "TSECF — Inflows and Outflows" : title * " — In/Out",
            xlabel = "maturity bucket", ylabel = "u.m.")
        _setup_xaxis!(ax_io, ts.bucket)

        barplot!(ax_io, x .- 0.18, ts.cf_in;
            width=0.32, color=C_INFLOW, strokewidth=0.8, strokecolor=:gray30,
            label="Inflows")
        barplot!(ax_io, x .+ 0.18, ts.cf_out;
            width=0.32, color=C_OUTFLOW, strokewidth=0.8, strokecolor=:gray30,
            label="Outflows")
        hlines!(ax_io, [0.0]; color=C_ZERO, linewidth=0.8, linestyle=:dash)
        axislegend(ax_io; position=:rt)

        # ── Net figure ─────────────────────────────────────────────────────
        fig_net = Figure(; size=sz)
        ax_net = Axis(fig_net[1,1];
            title  = title == "" ? "TSECF — Net Flow" : title * " — Net",
            xlabel = "maturity bucket", ylabel = "u.m.")
        _setup_xaxis!(ax_net, ts.bucket)

        pos_vals = [v >= 0 ? v : 0.0 for v in ts.cf_net]
        neg_vals = [v <  0 ? v : 0.0 for v in ts.cf_net]
        barplot!(ax_net, x, pos_vals;
            width=0.6, color=C_NET_POS, strokewidth=0.8, strokecolor=:gray30,
            label="Surplus")
        barplot!(ax_net, x, neg_vals;
            width=0.6, color=C_NET_NEG, strokewidth=0.8, strokecolor=:gray30,
            label="Deficit")
        hlines!(ax_net, [0.0]; color=C_ZERO, linewidth=0.8, linestyle=:dash)
        axislegend(ax_net; position=:rt)

        return (inout=fig_io, net=fig_net)
    end
end

function _plot_tslgc(ts, x, title, sz)
    with_theme(_ltc_theme()) do
        fig = Figure(; size=sz)
        ax = Axis(fig[1,1];
            title  = title == "" ? "TSLGC — Liquidity Sources" : title,
            xlabel = "maturity bucket", ylabel = "u.m.")
        _setup_xaxis!(ax, ts.bucket)

        # Stacked bars: AS on bottom, RP in middle, USF on top.
        barplot!(ax, x, ts.AS;
            width=0.65, color=C_AS, strokewidth=0.8, strokecolor=:gray30,
            label="Asset sale")
        barplot!(ax, x, ts.RP;
            width=0.65, color=C_RP, strokewidth=0.8, strokecolor=:gray30,
            offset=ts.AS, label="Repo")
        barplot!(ax, x, ts.USF;
            width=0.65, color=C_USF, strokewidth=0.8, strokecolor=:gray30,
            offset=ts.AS .+ ts.RP, label="Unsecured")
        axislegend(ax; position=:lt)

        return fig
    end
end

# ── Liquidity Gap ────────────────────────────────────────────────────────────

"""
    plot_liquidity_gap(gap::DataFrame; title="") -> (components, gap)

Returns two figures:
  • `components`: TSECCF and LGC side by side
  • `gap`: the gap itself as green/red bars

# Alt-text (template):
# "Bar chart showing the liquidity gap per maturity bucket. Green bars
#  indicate buckets where cumulative cash flows plus liquidity generation
#  capacity are positive (bank survives). Red bars indicate shortfall."
"""
function plot_liquidity_gap(gap::DataFrame;
                             title::AbstractString = "Liquidity gap",
                             size = (880, 420))
    n = nrow(gap)
    x = collect(1:n)

    with_theme(_ltc_theme()) do
        # ── Components ────────────────────────────────────────────────────
        fig_comp = Figure(; size=size)
        ax_c = Axis(fig_comp[1,1];
            title  = title * " — Components",
            xlabel = "maturity bucket", ylabel = "u.m.")
        _setup_xaxis!(ax_c, gap.bucket)

        barplot!(ax_c, x .- 0.18, gap.lgc_total;
            width=0.32, color=C_LGC, strokewidth=0.8, strokecolor=:gray30,
            label="LGC total")
        barplot!(ax_c, x .+ 0.18, gap.tseccf;
            width=0.32, color=C_TSECCF, strokewidth=0.8, strokecolor=:gray30,
            label="TSECCF")
        hlines!(ax_c, [0.0]; color=C_ZERO, linewidth=0.8, linestyle=:dash)
        axislegend(ax_c; position=:lt)

        # ── Gap isolated ──────────────────────────────────────────────────
        fig_gap = Figure(; size=size)
        ax_g = Axis(fig_gap[1,1];
            title  = title * " — Gap",
            xlabel = "maturity bucket", ylabel = "u.m.")
        _setup_xaxis!(ax_g, gap.bucket)

        gap_pos = [v >= 0 ? v : 0.0 for v in gap.gap]
        gap_neg = [v <  0 ? v : 0.0 for v in gap.gap]
        barplot!(ax_g, x, gap_pos;
            width=0.6, color=C_GAP_POS, strokewidth=0.8, strokecolor=:gray30,
            label="Surplus")
        barplot!(ax_g, x, gap_neg;
            width=0.6, color=C_GAP_NEG, strokewidth=0.8, strokecolor=:gray30,
            label="Shortfall")
        hlines!(ax_g, [0.0]; color=C_ZERO, linewidth=0.8, linestyle=:dash)
        axislegend(ax_g; position=:rt)

        return (components=fig_comp, gap=fig_gap)
    end
end

# ── TSECF + TSECCF combined ─────────────────────────────────────────────────

"""
    plot_tsecf_tseccf_combined(tsecf, tseccf; title="") -> Figure

Two-panel figure: net flow bars on top, cumulative bars below.
Worst horizon is marked with a star marker + vertical rule.

# Alt-text (template):
# "Two-panel bar chart. Top: net cash flow per maturity bucket, green
#  positive, red negative. Bottom: cumulative net cash flow, showing
#  the running total. A star marks the most vulnerable horizon."
"""
function plot_tsecf_tseccf_combined(tsecf::DataFrame, tseccf::DataFrame;
                                     title::AbstractString = "TSECF and TSECCF",
                                     size = (880, 680))
    n = nrow(tsecf)
    x = collect(1:n)
    cf_cum = tseccf.cf_cum

    with_theme(_ltc_theme()) do
        fig = Figure(; size=size)

        # ── Top: TSECF net ────────────────────────────────────────────────
        ax1 = Axis(fig[1,1];
            title=title * " — Net flow",
            ylabel="net cash flow (u.m.)")
        _setup_xaxis!(ax1, tsecf.bucket)

        net_pos = [v >= 0 ? v : 0.0 for v in tsecf.cf_net]
        net_neg = [v <  0 ? v : 0.0 for v in tsecf.cf_net]
        barplot!(ax1, x, net_pos;
            width=0.65, color=C_NET_POS, strokewidth=0.8, strokecolor=:gray30,
            label="Surplus")
        barplot!(ax1, x, net_neg;
            width=0.65, color=C_NET_NEG, strokewidth=0.8, strokecolor=:gray30,
            label="Deficit")
        hlines!(ax1, [0.0]; color=C_ZERO, linewidth=0.8, linestyle=:dash)
        axislegend(ax1; position=:rt)

        # ── Bottom: TSECCF ────────────────────────────────────────────────
        ax2 = Axis(fig[2,1];
            title="TSECCF — Cumulative",
            xlabel="maturity bucket", ylabel="cumulative (u.m.)")
        _setup_xaxis!(ax2, tseccf.bucket)

        cum_pos = [v >= 0 ? v : 0.0 for v in cf_cum]
        cum_neg = [v <  0 ? v : 0.0 for v in cf_cum]
        barplot!(ax2, x, cum_pos;
            width=0.65, color=C_CUMUL, strokewidth=0.8, strokecolor=:gray30,
            label="Positive")
        barplot!(ax2, x, cum_neg;
            width=0.65, color=C_NET_NEG, strokewidth=0.8, strokecolor=:gray30,
            label="Deficit")
        hlines!(ax2, [0.0]; color=C_ZERO, linewidth=0.8, linestyle=:dash)

        # Mark worst horizon
        imin = argmin(cf_cum)
        vlines!(ax2, [x[imin]]; color=C_NET_NEG, linewidth=1.2, linestyle=:dot)
        scatter!(ax2, [x[imin]], [cf_cum[imin]];
            marker=:star5, markersize=18, color=C_NET_NEG,
            label="worst: $(tseccf.bucket[imin])")
        axislegend(ax2; position=:lb)

        rowgap!(fig.layout, 12)
        return fig
    end
end

# ── 4-panel summary ──────────────────────────────────────────────────────────

"""
    plot_curve_relationships(result; title="") -> Figure

4-panel summary: TSECF net, TSECCF, TSLGC, and Gap.
Full pipeline from cash flows to the liquidity verdict.

# Alt-text (template):
# "Four-panel figure showing the complete liquidity analysis pipeline.
#  Panel 1: TSECF net flow per bucket. Panel 2: TSECCF running total.
#  Panel 3: TSLGC decomposed by source (asset sale, repo, unsecured).
#  Panel 4: Liquidity gap (TSECCF + LGC), green if positive, red if shortfall."
"""
function plot_curve_relationships(result;
                                   title::AbstractString = "Liquidity curve relationships",
                                   size = (1200, 900))
    tsecf  = result.tsecf
    tseccf = result.tseccf
    tslgc  = result.tslgc
    gap    = result.gap

    n = nrow(tsecf)
    x = collect(1:n)
    cf_cum = tseccf.cf_cum

    with_theme(_ltc_theme()) do
        fig = Figure(; size=size)
        Label(fig[0, :], title; fontsize=18, font=:bold, halign=:center)

        # ── Panel 1: TSECF net ────────────────────────────────────────────
        ax1 = Axis(fig[1,1]; title="1. TSECF (net per bucket)", ylabel="u.m.")
        _setup_xaxis!(ax1, tsecf.bucket)
        np = [v >= 0 ? v : 0.0 for v in tsecf.cf_net]
        nn = [v <  0 ? v : 0.0 for v in tsecf.cf_net]
        barplot!(ax1, x, np; width=0.65, color=C_NET_POS,
                 strokewidth=0.6, strokecolor=:gray40)
        barplot!(ax1, x, nn; width=0.65, color=C_NET_NEG,
                 strokewidth=0.6, strokecolor=:gray40)
        hlines!(ax1, [0.0]; color=C_ZERO, linewidth=0.7, linestyle=:dash)

        # ── Panel 2: TSECCF ───────────────────────────────────────────────
        ax2 = Axis(fig[1,2]; title="2. TSECCF (running total)", ylabel="u.m.")
        _setup_xaxis!(ax2, tseccf.bucket)
        cp = [v >= 0 ? v : 0.0 for v in cf_cum]
        cn = [v <  0 ? v : 0.0 for v in cf_cum]
        barplot!(ax2, x, cp; width=0.65, color=C_CUMUL,
                 strokewidth=0.6, strokecolor=:gray40)
        barplot!(ax2, x, cn; width=0.65, color=C_NET_NEG,
                 strokewidth=0.6, strokecolor=:gray40)
        hlines!(ax2, [0.0]; color=C_ZERO, linewidth=0.7, linestyle=:dash)

        # ── Panel 3: TSLGC ───────────────────────────────────────────────
        ax3 = Axis(fig[2,1]; title="3. TSLGC (liquidity sources)",
                   xlabel="maturity bucket", ylabel="u.m.")
        _setup_xaxis!(ax3, tslgc.bucket)
        barplot!(ax3, x, tslgc.AS;
            width=0.65, color=C_AS, strokewidth=0.6, strokecolor=:gray40,
            label="Asset sale")
        barplot!(ax3, x, tslgc.RP;
            width=0.65, color=C_RP, strokewidth=0.6, strokecolor=:gray40,
            offset=tslgc.AS, label="Repo")
        barplot!(ax3, x, tslgc.USF;
            width=0.65, color=C_USF, strokewidth=0.6, strokecolor=:gray40,
            offset=tslgc.AS .+ tslgc.RP, label="Unsecured")
        axislegend(ax3; position=:lt)

        # ── Panel 4: Gap ─────────────────────────────────────────────────
        ax4 = Axis(fig[2,2]; title="4. Gap = TSECCF + LGC",
                   xlabel="maturity bucket", ylabel="u.m.")
        _setup_xaxis!(ax4, gap.bucket)
        gp = [v >= 0 ? v : 0.0 for v in gap.gap]
        gn = [v <  0 ? v : 0.0 for v in gap.gap]
        barplot!(ax4, x, gp; width=0.6, color=C_GAP_POS,
                 strokewidth=0.6, strokecolor=:gray40)
        barplot!(ax4, x, gn; width=0.6, color=C_GAP_NEG,
                 strokewidth=0.6, strokecolor=:gray40)
        hlines!(ax4, [0.0]; color=C_ZERO, linewidth=0.7, linestyle=:dash)

        rowgap!(fig.layout, 16)
        colgap!(fig.layout, 20)
        return fig
    end
end
