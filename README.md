# LiquidityTermCurves.jl

**Liquidity Term Curves** — a didactic Julia package implementing the
term structures of liquidity from Castagna & Fede,
*Measuring and Managing Liquidity Risk* (Ch. 6), for a stylized bank.

## The Four Curves

| Curve | Name | Question it answers |
|-------|------|---------------------|
| **TSECF** | Term Structure of Expected Cash Flows | How much cash arrives and departs at each horizon? |
| **TSECCF** | Cumulative TSECF | Up to each horizon, is there enough cumulative cash? |
| **TSAA** | Term Structure of Available Assets | What assets can the bank liquidate? |
| **TSLGC** | Term Structure of Liquidity Generation Capacity | How much cash can those assets actually produce (after haircuts)? |

**Liquidity Gap** = TSECCF + TSLGC — the final verdict. Negative gap = crisis.

## Quick start

```julia
julia --project=.
using Pkg; Pkg.instantiate()
include("examples/01_the_bank.jl")       # Understand the balance sheet
include("examples/02_tsecf.jl")          # Cash flow ladder
include("examples/03_tseccf.jl")         # Cumulative — where are the gaps?
include("examples/04_tsaa_tslgc.jl")     # Liquidity arsenal and haircuts
include("examples/05_liquidity_gap.jl")  # The verdict: baseline vs stress
```

Figures land in `examples/figs/`. Run the tests with:

```julia
using Pkg; Pkg.test()
```

The reference bank balance sheet lives in `data/stylized_bank.toml`
(~1,000 u.m., mix of treasuries, corporate loans, mortgages, sight/term
deposits, interbank funding and senior debt). Edit the TOML to explore
alternative portfolios.

## Pipeline

```
Contracts/Assets (data/stylized_bank.toml)
        |
        v
CashFlowEngine (deterministic projection)
        |
        v
TermStructures (TSECF -> TSECCF, TSAA)
        |
        v
LiquidityGeneration (haircuts + sources -> TSLGC)
        |
        v
StressScenarios (deposit stress + haircut stress -> Liquidity Gap)
```
