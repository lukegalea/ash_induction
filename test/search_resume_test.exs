defmodule AshInduction.SearchResumeTest do
  @moduledoc """
  The checkpoint/resume contract (the synthesis plan's S4 pass bar): a run
  interrupted mid-walk and resumed from its snapshot reproduces the
  uninterrupted walk's frontier exactly — same candidate keys, same scores,
  same evaluation count — on two seeds. Resume is bit-for-bit because
  proposer seeds derive from `(seed, generation, proposer)` and the
  snapshot restores the frontier, seen keys and budgets whole.
  """

  use ExUnit.Case, async: true

  alias AshInduction.Search
  alias AshInduction.TestFixtures.{ChoiceSpace, Mutator, TargetScorer}

  @full [max_generations: 30, max_evaluations: 2_000, early_stop_rounds: 0]

  defp frontier(result) do
    Enum.map(result.candidates, fn candidate ->
      {candidate.key, candidate.total_score, candidate.error_score}
    end)
  end

  defp run(seed, extra \\ []) do
    opts =
      Keyword.merge(
        [max_generations: 30, max_evaluations: 2_000, early_stop_rounds: 0, seed: seed],
        extra
      )

    {:ok, result} =
      Search.run(
        ChoiceSpace,
        [Mutator],
        TargetScorer,
        [0, 1],
        opts
      )

    result
  end

  test "a resumed walk reproduces the uninterrupted frontier exactly" do
    uninterrupted = run(7)

    {:ok, interrupted} =
      Search.run(
        ChoiceSpace,
        [Mutator],
        TargetScorer,
        [0, 1],
        Keyword.merge(@full, seed: 7, max_generations: 3)
      )

    assert interrupted.generations_run == 3

    resumed =
      run(7, resume_state: interrupted.state, max_generations: 30)

    assert frontier(resumed) == frontier(uninterrupted)
    assert resumed.evaluations == uninterrupted.evaluations
    assert resumed.generations_run == uninterrupted.generations_run
    assert resumed.stop_reason == uninterrupted.stop_reason
  end

  test "resume reproduces exactly on a second seed, and the snapshot round-trips JSON-shaped data" do
    uninterrupted = run(9)

    {:ok, interrupted} =
      Search.run(
        ChoiceSpace,
        [Mutator],
        TargetScorer,
        [0, 1],
        Keyword.merge(@full, seed: 9, max_generations: 5)
      )

    # The snapshot is plain data; encode and decode it the way a host would
    # with a JSON codec before resuming. The kernel stays zero-dep, so the
    # codec here is a minimal atom/string round trip over the fixture's
    # fixed vocabulary.
    encoded = Jsonish.round_trip(interrupted.state)

    resumed =
      run(9, resume_state: encoded, max_generations: 30)

    assert frontier(resumed) == frontier(uninterrupted)
    assert resumed.evaluations == uninterrupted.evaluations
  end

  test "on_generation fires once per generation with a monotonic snapshot" do
    parent = self()

    {:ok, result} =
      Search.run(
        ChoiceSpace,
        [Mutator],
        TargetScorer,
        [0, 1],
        @full ++ [seed: 7, on_generation: fn snapshot -> send(parent, {:gen, snapshot}) end]
      )

    snapshots =
      Enum.map(1..result.generations_run, fn
        _n ->
          assert_receive {:gen, snapshot}, 5_000
          snapshot
      end)

    assert Enum.map(snapshots, & &1.generations_run) == Enum.to_list(1..result.generations_run)
    assert List.last(snapshots).evaluated == result.state.evaluated
    assert List.last(snapshots).seen == result.state.seen
  end

  test "a malformed resume state is refused, never guessed" do
    assert {:error, {:invalid_resume_state, {:missing_keys, _}}} =
             Search.run(
               ChoiceSpace,
               [Mutator],
               TargetScorer,
               [0, 1],
               @full ++ [seed: 7, resume_state: %{evaluated: []}]
             )

    assert {:error, {:invalid_resume_state, :not_a_map}} =
             Search.run(
               ChoiceSpace,
               [Mutator],
               TargetScorer,
               [0, 1],
               @full ++ [seed: 7, resume_state: "nope"]
             )
  end
end

defmodule Jsonish do
  @moduledoc """
  A minimal JSON-shaped round trip over the fixture's fixed vocabulary:
  atoms become strings on encode and existing atoms on decode, maps and
  lists recurse. Proves the snapshot survives a host's codec without the
  kernel growing a JSON dependency.
  """

  def round_trip(snapshot) do
    snapshot |> encode() |> decode()
  end

  defp encode(snapshot) when is_map(snapshot),
    do: Map.new(snapshot, fn {k, v} -> {atom_string(k), encode(v)} end)

  defp encode(v) when is_atom(v) and not is_boolean(v), do: atom_string(v)
  defp encode(v) when is_list(v), do: Enum.map(v, &encode/1)
  defp encode(v), do: v

  defp decode(snapshot) when is_map(snapshot),
    do: Map.new(snapshot, fn {k, v} -> {existing_atom(k), decode(v)} end)

  defp decode(v) when is_list(v), do: Enum.map(v, &decode/1)
  defp decode(v) when is_binary(v), do: existing_atom(v)
  defp decode(v), do: v

  defp atom_string(a) when is_atom(a), do: Atom.to_string(a)
  defp atom_string(v), do: v

  defp existing_atom(s) when is_binary(s) do
    String.to_existing_atom(s)
  rescue
    _ -> s
  end

  defp existing_atom(v), do: v
end
