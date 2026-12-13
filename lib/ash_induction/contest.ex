defmodule AshInduction.Contest do
  @moduledoc """
  The honest comparison an induced model has to survive: score every
  contender on the same held-out cases, then test the challenger against a
  pre-registered bar.

  Pure. It takes cases, a `predict` function and a `label` function, and
  returns plain maps - no clock, no database, no printing of a percentage.

  Three pieces, each used by more than one host:

    * `split/2` - the chronological discovery / held-out cut. Held-out cases
      are always the later ones, so nothing a case's label depends on leaks
      backwards.
    * `score/4` - one contender's Brier score and log loss over the held-out
      cases, counting the cases it abstained on. An abstention is not an
      error and is not free: it is reported, never averaged in.
    * `verdict/3` - whether the challenger may claim anything. It must beat
      **every** named comparator (the trivial ones: a constant rate, the
      previous outcome, a recent-history baseline) by a minimum relative
      Brier gain, on at least a minimum number of held-out cases. Short of
      that the verdict names each failed condition; it is a report, not a
      claim.

  The bar is an argument, not a default - a caller states it before it
  looks, which is what makes it pre-registered.
  """

  @type case_item :: term()
  @type contender :: %{
          required(:contender) => String.t(),
          required(:cases) => non_neg_integer(),
          required(:brier) => float() | nil,
          required(:log_loss) => float() | nil,
          required(:abstentions) => non_neg_integer()
        }

  @doc """
  Splits `cases` (already in time order) at `fraction` of the way through.

  Both sides are non-empty whenever there are at least two cases; fewer
  returns `{cases, []}` with the discovery side possibly empty - the caller
  refuses an empty side by name.
  """
  @spec split([case_item()], float()) :: {[case_item()], [case_item()]}
  def split(cases, fraction) when is_list(cases) and fraction > 0 and fraction < 1 do
    count = length(cases)

    index =
      if count <= 1, do: count, else: min(count - 1, max(1, floor(count * fraction)))

    Enum.split(cases, index)
  end

  @doc """
  Scores one contender.

  `predict` returns a probability, or `{probability, abstained?}`. An
  abstained case contributes nothing to Brier or log loss and is counted in
  `:abstentions`; a contender that abstains on everything has `nil` scores.
  `label` maps a case to `1.0` or `0.0`.
  """
  @spec score(String.t(), [case_item()], (case_item() -> term()), (case_item() -> number())) ::
          contender()
  def score(name, cases, predict, label) when is_function(predict, 1) and is_function(label, 1) do
    answered =
      for case_item <- cases,
          {probability, false} <- [normalise(predict.(case_item))],
          do: {probability, label.(case_item)}

    %{
      contender: name,
      cases: length(cases),
      brier: mean(Enum.map(answered, fn {p, y} -> :math.pow(p - y, 2) end)),
      log_loss: mean(Enum.map(answered, fn {p, y} -> neg_log_loss(p, y) end)),
      abstentions: length(cases) - length(answered)
    }
  end

  @doc """
  Tests `challenger` against the named `comparators` in `contenders`.

  Options (all required - the bar is stated, not defaulted):

    * `:comparators` - names the challenger must beat, each strictly.
    * `:min_relative` - the minimum relative Brier gain over the *best*
      comparator, e.g. `0.05`.
    * `:min_cases` - the minimum held-out cases the challenger answered.

  Returns `%{claim?, beat_all?, relative_improvement, answered, failures}`.
  `failures` lists `:loses_to_a_comparator`, `:relative_gain_below_minimum`
  and `:too_few_cases`; `claim?` is true only when it is empty.
  """
  @spec verdict([contender()], String.t(), keyword()) :: map()
  def verdict(contenders, challenger, opts) when is_list(contenders) do
    comparators = Keyword.fetch!(opts, :comparators)
    min_relative = Keyword.fetch!(opts, :min_relative)
    min_cases = Keyword.fetch!(opts, :min_cases)

    by_name = Map.new(contenders, &{&1.contender, &1})
    own = Map.fetch!(by_name, challenger)
    rivals = Enum.map(comparators, &Map.fetch!(by_name, &1))

    floor = rivals |> Enum.map(& &1.brier) |> Enum.reject(&is_nil/1) |> Enum.min(fn -> nil end)
    answered = own.cases - own.abstentions

    relative =
      if is_number(own.brier) and is_number(floor) and floor > 0, do: 1.0 - own.brier / floor

    beat_all? =
      is_number(own.brier) and
        Enum.all?(rivals, &(is_number(&1.brier) and own.brier < &1.brier))

    failures =
      Enum.reject(
        [
          if(beat_all?, do: nil, else: :loses_to_a_comparator),
          if(is_number(relative) and relative >= min_relative,
            do: nil,
            else: :relative_gain_below_minimum
          ),
          if(answered >= min_cases, do: nil, else: :too_few_cases)
        ],
        &is_nil/1
      )

    %{
      claim?: failures == [],
      beat_all?: beat_all?,
      relative_improvement: relative,
      answered: answered,
      failures: failures
    }
  end

  defp normalise({probability, abstained?}) when is_boolean(abstained?),
    do: {probability, abstained?}

  defp normalise(probability) when is_number(probability), do: {probability, false}

  defp neg_log_loss(probability, y) do
    p = probability |> max(1.0e-6) |> min(1.0 - 1.0e-6)
    -(:math.log(p) * y + :math.log(1 - p) * (1 - y))
  end

  defp mean([]), do: nil
  defp mean(values), do: Enum.sum(values) / length(values)
end
