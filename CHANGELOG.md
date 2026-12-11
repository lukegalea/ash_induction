# Changelog

## [Unreleased]

- `Search.run/5` gains `:on_generation` (an arity-1 fun called with the
  resumable snapshot after every generation) and `:resume_state` (continue
  a walk from such a snapshot; `:max_generations` becomes the total stop
  generation). Results carry `:state`. Resume is bit-for-bit deterministic:
  proposer seeds derive from `(seed, generation, proposer)`, and the
  restored frontier, seen keys and budgets make a resumed walk identical to
  an uninterrupted one. The snapshot is plain data — a host may encode it
  with any JSON codec — and a malformed snapshot is refused, never guessed.

- Extracted from the `ash_enterprise` sparse package (in-repo since ADR 0096,
  merged as lukegalea/ash_enterprise#326) into its own repository. No API
  changes: the kernel, its behaviours and the Bongard separator are as shipped.
