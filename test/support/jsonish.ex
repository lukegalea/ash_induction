# SPDX-FileCopyrightText: 2026 ash_induction contributors <https://github.com/lukegalea/ash_induction>
#
# SPDX-License-Identifier: LicenseRef-Individual-Use-1.0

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
