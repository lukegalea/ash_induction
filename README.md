# ash_induction

<!-- package-card:overview:start -->

Searches for candidate rules or tables that fit recorded cases, for a person to review. Seeded and budgeted, with no runtime dependencies.

- **Status:** early. 0.x and git only. Source-available, not open source.
- **On the [spectrum](https://github.com/lukegalea/ash_enterprise/blob/main/docs/manifesto/08-models-observe-declarations-decide.md#the-spectrum):** an induced candidate, waiting for a person. It proposes. A person reviews and activates.
- **Where it fits:** [the domain map](https://github.com/lukegalea/ash_enterprise/blob/main/docs/DOMAIN-MAP.md).

<!-- package-card:overview:end -->

## The idea in thirty seconds

You write three small modules for your own kind of candidate: an `AshInduction.Space` (what a
candidate is and how to run it), one or more `AshInduction.Proposer`s (how to vary it) and an
`AshInduction.Scorer` (how wrong a prediction is). The kernel searches. This is the call the test
suite makes with its fixtures
([`test/support/fixtures.ex`](test/support/fixtures.ex)):

```elixir
{:ok, result} =
  AshInduction.search(ChoiceSpace, [Crosser, RootFlips], TargetScorer, [0, 1],
    max_generations: 5,
    top_k_total: 1,
    early_stop_rounds: 0
  )

best = hd(result.candidates)
best.candidate.choices #=> [:y, :z]
best.total_score       #=> 0.0
```

The same seed and options give the same result. Search is bounded by generation counts and
evaluation budgets, never by the clock. There is no `Code.eval`: candidates are data, and your
`Space` is the only thing that runs them.

A second entry point looks for the conditions that separate one group of records from another:

```elixir
{:ok, %{separators: [top | _]}} =
  AshInduction.separate(ingroup, outgroup, triples, %{jurisdiction: %{missing: nil}})

top.predicates #=> [{:has, :jurisdiction, :regulated}]
```

## Installation

Not on Hex. Read [Licence](#licence) first: this is source-available, not open source.

```elixir
defp deps do
  [
    {:ash_induction, github: "lukegalea/ash_induction"}
  ]
end
```

It needs Elixir 1.18 or later and has no runtime dependencies. It needs no database. It does not
depend on Ash. If another dependency pins it to a different commit (`ash_decisions` and
`ash_agent_tools` do), add `override: true`.

## Scope

* `AshInduction.Search` — execution-guided evolutionary search over a
  caller-declared candidate space. Islands for total score, structural score
  and per-case score bound what is worth executing (branch-and-bound on the
  candidate's complexity, which is a lower bound on every island score).
* `AshInduction.Posterior` — a Boltzmann (softmax) pseudo-posterior over the
  ranked candidates with a synthetic out-of-model program at a constant score.
  `calibrated?` is always `false`: the raw MDL softmax orders candidates, it
  is not a probability until earned on a disjoint held-out split.
* `AshInduction.Bongard` — a three-valued Bongard-style separator search:
  find the conjunction of `:has`/`:neg` probes that puts the in-group in `in`,
  the out-group in `out`, and honestly reports what no fact decides as
  `unknown`. Bitset kernels mirror the short-circuit clause-order semantics of
  an exact-equality three-valued evaluator (strict `===`, absence resolved by
  the schema's `missing` declaration).
* `AshInduction.Contest` — the honest comparison an induced model has to
  survive: a chronological `split/2`, per-contender Brier and log loss with
  abstentions counted (never averaged in), and a pre-registered `verdict/3`
  that lets the challenger claim only by beating *every* named comparator by
  a stated relative gain on a stated number of cases.
  `paired_interval/3` is the other half of a claim: a seeded paired bootstrap of
  the per-case Brier difference, so a gain has to clear its own noise, not only
  a point estimate.

`Space`, `Proposer` and `Scorer` are the only extension points: one `Space` per
target IR, with its own validity checker; proposers are bounded and pure;
scorers return non-negative costs where zero is exact.

## Works with

<!-- package-card:works-with:start -->

| With | You get | How it arrives | Where they join |
|---|---|---|---|
| `ash_decisions` | Searches for candidate decision tables from recorded cases. | joined by the host, or by the other package | [code](lib/ash_induction/space.ex) |
| `ash_mdm` | Searches for match rules nobody wrote, from pairs a person has judged. | joined by the host, or by the other package | [code](lib/ash_induction/bongard.ex) |
| `ash_agent_tools` | Searches for better code-check patterns from lines marked as hits or misses. | joined by the host, or by the other package | [code](lib/ash_induction/search.ex) |

<!-- package-card:works-with:end -->

## What it adds

<!-- package-card:surfaces:start -->

| Surface | Kind |
|---|---|
| [`AshInduction.search/5`](lib/ash_induction/search.ex) | seeded, budgeted search |
| [`AshInduction.Space`, `Proposer`, `Scorer`](lib/ash_induction/space.ex) | behaviours you implement |
| [`AshInduction.separate/5`](lib/ash_induction/bongard.ex) | conditions that separate two groups, with unknowns counted |
| [`AshInduction.posterior/2`](lib/ash_induction/posterior.ex) | an uncalibrated ranking with a "none of the above" share |
| [`AshInduction.Contest`](lib/ash_induction/contest.ex) | held-out comparison against a bar set in advance |

<!-- package-card:surfaces:end -->

## See it working

<!-- package-card:journeys:start -->

A worked example that CI runs: [`test/search_test.exs`](test/search_test.exs).

<!-- package-card:journeys:end -->

## What it does not do

<!-- package-card:limits:start -->

- It never decides, stores or approves anything. Proposals, approval and activation are the host's code.
- Its probabilities are not calibrated. `calibrated?` is always `false`.
- You write the `Space`, proposers and scorer for your own kind of candidate. It ships none.
- Organisations need a written licence to use it.

<!-- package-card:limits:end -->

## Guides

- [Usage rules](usage-rules.md): the contract for a `Space`, a `Proposer`, a `Scorer` and a claim.
- [Changelog](https://github.com/lukegalea/ash_induction/blob/main/CHANGELOG.md).

## Development

The suite runs with `mix test`. There are no runtime dependencies. Everything runs inside `devenv`, which pins the toolchain and installs a
`mix format` pre-commit hook:

```bash
devenv shell -- check     # the whole gate: what CI runs
devenv shell -- mix precommit   # the quick loop: compile, format, credo, test
```

`check` is `mix check`: format, compile with warnings as errors, `credo
--strict`, the tests on two cores, dialyzer and the docs build. CI runs the
same alias on the oldest Elixir `mix.exs` allows and on the newest, so a green
`check` locally is the thing CI will say. Run it before pushing.

## Licence

[Individual Use Licence 1.0](https://github.com/lukegalea/ash_induction/blob/main/LICENSES/LicenseRef-Individual-Use-1.0.txt)
(`LicenseRef-Individual-Use-1.0`). It is source-available, not open source. In short:

- Anyone may read, download and copy the source for study.
- An individual, acting only for themselves, may use and change it for personal study, evaluation,
  education or research. Not in production, and not on data about other real people.
- An organisation, or anyone acting for one, may not use it without a separate written licence.
- Depending on it through another package does not take you outside these terms.
- Versions released before 2026-12-03 under MIT remain under MIT.

The licence text decides, not this summary.
