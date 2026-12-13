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

  describe "paired_interval/3" do
    test "a consistent advantage excludes zero, and is the same every run" do
      cases = for i <- 1..60, do: {0.30 + rem(i, 5) * 0.01, 0.20 + rem(i, 5) * 0.01}

      assert {:ok, a} = Contest.paired_interval(cases, & &1, seed: 7, resamples: 2_000)
      assert {:ok, b} = Contest.paired_interval(cases, & &1, seed: 7, resamples: 2_000)
      assert a == b
      assert a.favours_challenger?
      assert_in_delta a.mean, 0.10, 1.0e-9
      assert a.low > 0
    end

    test "a gain smaller than the noise includes zero" do
      # half the cases favour the challenger a lot, half favour the comparator
      # a lot, with a tiny net edge: the point estimate is positive, the interval is not.
      cases =
        for i <- 1..80, do: if(rem(i, 2) == 0, do: {0.40, 0.00}, else: {0.00, 0.39})

      assert {:ok, result} = Contest.paired_interval(cases, & &1, seed: 1, resamples: 4_000)
      assert result.mean > 0
      assert result.low < 0 and result.high > 0
      refute result.favours_challenger?
    end

    test "cases a contender abstained on drop out, and none paired is refused" do
      cases = [{0.3, 0.1}, :abstained, {0.3, 0.1}, :abstained]
      assert {:ok, %{cases: 2}} = Contest.paired_interval(cases, &answered/1, resamples: 200)
      assert {:error, :no_paired_cases} = Contest.paired_interval([], &answered/1)
      assert {:error, :no_paired_cases} = Contest.paired_interval([:abstained], &answered/1)
    end
  end

  defp answered(:abstained), do: :abstained
  defp answered(pair), do: pair
end
