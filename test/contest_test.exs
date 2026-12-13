defmodule AshInduction.ContestTest do
  use ExUnit.Case, async: true

  alias AshInduction.Contest

  @bar [comparators: ["constant", "persistence"], min_relative: 0.05, min_cases: 4]

  defp label(%{y: y}), do: y

  describe "split/2" do
    test "cuts chronologically and keeps both sides non-empty" do
      assert {[1, 2, 3], [4, 5]} = Contest.split([1, 2, 3, 4, 5], 0.65)
      assert {[1], [2]} = Contest.split([1, 2], 0.01)
      assert {[1], [2]} = Contest.split([1, 2], 0.99)
    end

    test "a single case leaves nothing held out" do
      assert {[1], []} = Contest.split([1], 0.5)
    end
  end

  describe "score/4" do
    test "is exact on a perfect and on a coin-flip forecast" do
      cases = for y <- [1.0, 0.0, 1.0, 0.0], do: %{y: y}

      perfect = Contest.score("perfect", cases, &label/1, &label/1)
      assert perfect.brier == 0.0
      assert perfect.abstentions == 0

      flip = Contest.score("flip", cases, fn _ -> 0.5 end, &label/1)
      assert flip.brier == 0.25
      assert_in_delta flip.log_loss, :math.log(2), 1.0e-9
    end

    test "an abstention is counted, never averaged in" do
      cases = for y <- [1.0, 0.0, 1.0, 0.0], do: %{y: y}

      scored =
        Contest.score(
          "abstainer",
          cases,
          fn
            %{y: 1.0} -> {1.0, false}
            _ -> {0.5, true}
          end,
          &label/1
        )

      assert scored.abstentions == 2
      assert scored.brier == 0.0

      none = Contest.score("none", cases, fn _ -> {0.5, true} end, &label/1)
      assert none.brier == nil
      assert none.abstentions == 4
    end
  end

  describe "verdict/3" do
    defp row(name, brier, cases \\ 10, abstentions \\ 0),
      do: %{contender: name, cases: cases, brier: brier, log_loss: nil, abstentions: abstentions}

    test "claims only when every condition holds" do
      verdict =
        Contest.verdict(
          [row("constant", 0.25), row("persistence", 0.3), row("induced", 0.2)],
          "induced",
          @bar
        )

      assert verdict.claim?
      assert verdict.failures == []
      assert_in_delta verdict.relative_improvement, 0.2, 1.0e-9
    end

    test "beating the weak comparator is not enough - the best one sets the floor" do
      verdict =
        Contest.verdict(
          [row("constant", 0.25), row("persistence", 0.8), row("induced", 0.26)],
          "induced",
          @bar
        )

      refute verdict.claim?
      assert :loses_to_a_comparator in verdict.failures
      assert :relative_gain_below_minimum in verdict.failures
    end

    test "a small gain over every comparator still fails the relative bar" do
      verdict =
        Contest.verdict(
          [row("constant", 0.25), row("persistence", 0.3), row("induced", 0.245)],
          "induced",
          @bar
        )

      assert verdict.beat_all?
      assert verdict.failures == [:relative_gain_below_minimum]
    end

    test "too few answered cases fails regardless of the score" do
      verdict =
        Contest.verdict(
          [row("constant", 0.25), row("persistence", 0.3), row("induced", 0.0, 10, 8)],
          "induced",
          @bar
        )

      refute verdict.claim?
      assert verdict.failures == [:too_few_cases]
      assert verdict.answered == 2
    end

    test "a challenger that abstained on everything beats nothing" do
      verdict =
        Contest.verdict(
          [row("constant", 0.25), row("persistence", 0.3), row("induced", nil, 10, 10)],
          "induced",
          @bar
        )

      refute verdict.claim?
      assert :loses_to_a_comparator in verdict.failures
    end

    test "the bar is stated, not defaulted" do
      assert_raise KeyError, fn ->
        Contest.verdict([row("constant", 0.25), row("induced", 0.1)], "induced",
          comparators: ["constant"]
        )
      end
    end
  end
end
