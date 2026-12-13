# SPDX-FileCopyrightText: 2026 ash_induction contributors <https://github.com/lukegalea/ash_induction>
#
# SPDX-License-Identifier: LicenseRef-Individual-Use-1.0

defmodule AshInduction.MixProject do
  @moduledoc """
  Deterministic symbolic induction for Ash applications: bounded search over a
  closed target IR that proposes candidate declarations from recorded evidence,
  ranked with an explicit out-of-model share.

  A sparse package of the ash_enterprise repository: it has no dependency on
  the ash_enterprise application and no runtime dependencies at all, so any
  application can take it as a `sparse: "ash_induction"` git dependency. Run
  its own suite from this directory.

  The kernel proposes; it never decides. Persisted proposals, approval and
  activation belong to the host (ADR 0079); probabilities are advisory until
  calibrated on a disjoint held-out split (ADR 0041).
  """

  use Mix.Project

  def project do
    [
      app: :ash_induction,
      version: "0.1.0",
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      dialyzer: [plt_local_path: "_build/plts", plt_core_path: "_build/plts"],
      docs: [main: "readme", extras: ["README.md", "usage-rules.md"]]
    ]
  end

  def cli, do: [preferred_envs: [precommit: :test, check: :test]]

  def application do
    [extra_applications: [:logger]]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Tooling only: nothing here reaches a consumer (`runtime: false`, dev/test).
  defp deps do
    [
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.34", only: [:dev, :test], runtime: false}
    ]
  end

  # `check` is the whole gate and is what CI runs, so a green `check` locally
  # is a green CI. `precommit` is the quick loop (no dialyzer, no docs) and
  # rewrites rather than only checks, like the host repository's.
  defp aliases do
    [
      credo: "credo --strict",
      precommit: [
        "compile --warnings-as-errors",
        "deps.unlock --unused",
        "format",
        "credo --strict",
        "test"
      ],
      check: [
        "format --check-formatted",
        "compile --force --warnings-as-errors",
        "credo --strict",
        "test --max-cases 2",
        # Dev, not test: test/support holds deliberately ill-typed fixtures
        # (a proposer that returns a non-list) that dialyzer rightly flags.
        "cmd --shell 'MIX_ENV=dev mix dialyzer'",
        "cmd --shell 'MIX_ENV=dev mix docs --warnings-as-errors'"
      ]
    ]
  end
end
