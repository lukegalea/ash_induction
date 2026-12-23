# SPDX-FileCopyrightText: 2026 ash_induction contributors <https://github.com/lukegalea/ash_induction>
#
# SPDX-License-Identifier: LicenseRef-Individual-Use-1.0

defmodule AshInduction.MixProject do
  @moduledoc """
  Project definition for ash_induction.

  The kernel proposes; it never decides. Persisted proposals, approval and
  activation belong to the host; probabilities are advisory until calibrated on
  a disjoint held-out split.
  """

  use Mix.Project

  def project do
    [
      app: :ash_induction,
      version: "0.1.0",
      description:
        "Searches for candidate rules or tables that fit recorded cases, for a person to review. " <>
          "Seeded and budgeted, with no runtime dependencies.",
      package: [
        licenses: ["LicenseRef-Individual-Use-1.0"],
        links: %{"GitHub" => "https://github.com/lukegalea/ash_induction"}
      ],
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
        "cmd env MIX_ENV=dev mix dialyzer",
        "cmd env MIX_ENV=dev mix docs --warnings-as-errors"
      ]
    ]
  end
end
