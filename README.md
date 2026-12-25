# Independent CI rebuilds of published Lean proofs for Erdős problems

**None of the mathematics or Lean proofs here is ours.** This repository only re-runs
proofs that other people published, and records the result in public CI. Each proof
belongs to the authors credited below. Plasma AI's Erdős wiki
([plasma-ai/erdos](https://github.com/plasma-ai/erdos)) had already replayed each of
them. We do it again so that anyone can inspect the run log.

| Problem | Result | Authors (credit them) | Source rebuilt (pinned) | Toolchain |
|---|---|---|---|---|
| [#640](https://www.erdosproblems.com/640) | disproved (a threshold exists only for k = 3) | **Shubham Milind Phal and Gemini (Google DeepMind)** | [shubhamphal/erdos-640@cb98b40](https://github.com/shubhamphal/erdos-640/tree/cb98b4011e3d76cce6ede393d3b137763625fe15), `Erdos640.not_erdos_640` | Lean 4.35.0-rc2 |
| [#642](https://www.erdosproblems.com/642) | disproved (f(n)/n → ∞) | **Shubham Milind Phal and Gemini (Google DeepMind)** | [shubhamphal/erdos-642@c5de51e](https://github.com/shubhamphal/erdos-642/tree/c5de51e822b34a7128a7620ee8d7655c32449dd3), `Erdos642.not_erdos_642` | Lean 4.35.0-rc2 |
| [#996](https://www.erdosproblems.com/996) | disproved (no exponent C > 0 works) | **Mira Leung** (project metadata credits Gemini via Jetski with proof drafting); earlier constructions by Boon Suan Ho and Ethan Yang | [miraleung/formal-conjectures-proofs@e9d5fe0](https://github.com/miraleung/formal-conjectures-proofs/tree/e9d5fe02a609187db84fd7e2d27c0199b09d4fd0/erdos-996), `Erdos996.erdos_996` | Lean 4.35.0-rc2 |
| [#104](https://www.erdosproblems.com/104) | proved (o(n²) unit circles through three points) | **Erdős 104 research project**, posted by the GitHub account ThVerg (crediting Codex with GPT-6.3 Astra, and Claude) | [ThVerg/erdos-98-101-102-104-588-655-lean@00f1879](https://github.com/ThVerg/erdos-98-101-102-104-588-655-lean/tree/00f18792b3c6700af903d51ef5d4102b4d655fd7), `OMA.solution` | Lean 4.33.1 |
| [#145](https://www.erdosproblems.com/145) | proved (squarefree-gap moments converge for every α ≥ 0) | **Lean development posted by dumbjack** (maintainer Hong Haomiao, crediting AI systems), formalizing **Andrew Granville**'s abc implication with **OpenAI**'s Lean abc result | [dumbjack/erdos-145-lean@65ad828](https://github.com/dumbjack/erdos-145-lean/tree/65ad828feba8a608a4b52246bbf9522f1d7b827f), `Erdos145Registry.moments_converge` | Lean 4.36.0 |
| [#324](https://www.erdosproblems.com/324) | proved (some f ∈ ℤ[x] has all f(a)+f(b), a < b, distinct) | **Max Guillabert** (height argument credited to Cornelissen and Poonen; uses **OpenAI**'s Vojta development) | [max-otc/crx-erdos-324@a148f3f](https://github.com/max-otc/crx-erdos-324/tree/a148f3fc5e2266efb9165090f3c212a829d59a43), `Erdos324.erdos_324` | Lean 4.35.0-rc2 |
| [#885](https://www.erdosproblems.com/885) | disproved (some k admits no such integers) | **Max Guillabert** (uses **OpenAI**'s integer Jacobian bound) | [max-otc/crx-erdos-885@ca54c7e](https://github.com/max-otc/crx-erdos-885/tree/ca54c7ea50fbadb27f6ada2d808367d736ee0b03), `Erdos885.not_erdos_885` | Lean 4.35.0-rc2 |
| [#886](https://www.erdosproblems.com/886) | proved (Ruzsa's conjecture: O_ε(1) divisors in (√n, √n + n^{1/2−ε})) | **Max Guillabert** (uses **OpenAI**'s joint radical bound) | [max-otc/crx-erdos-886@31d5dd9](https://github.com/max-otc/crx-erdos-886/tree/31d5dd97c997752523aa71c154dc4436db5a9fa8), `Erdos886.erdos_886` | Lean 4.35.0-rc2 |

## What each CI job does

The job for problem N is `bash ci/replay.sh pN`. Its settings are in `pN/pin.env`.

1. **Source.** Fetches the cited repository by its full commit SHA and checks that `HEAD` is that SHA.
2. **Toolchain.** Installs the official Lean release named in the source's `lean-toolchain`, after a SHA-256 check (`ci/install-lean.sh`).
3. **Scan.** Fails if the cited proof files contain `sorry`, `admit` or an `axiom` declaration.
4. **Dependencies.**
   - Lake checks out the revisions in the source's own `lake-manifest.json`, and `ci/pins.py` confirms each one.
   - Release tags of packages that set `preferReleaseBuild` are deleted, as in our earlier replays.
   - The only prebuilt files downloaded come from Mathlib's cache (`lake exe cache get`).
   - None of the cited repository's own scripts is run.
5. **Build.** `lake build` of the proof modules.
6. **Statement adapter.**
   - Each file `pN/FCAdapter.lean` imports the cited proof and copies the definitions and statement of `erdos_N` from [google-deepmind/formal-conjectures](https://github.com/google-deepmind/formal-conjectures) at commit `dcd11450e40921211de3b5ab06618ec95a5e7dc1`.
   - It then proves that statement, or its negation, directly from the cited theorem. The proof is a single term, so the copied definitions must agree with the cited ones definitionally.
   - `#print axioms` must report only `propext`, `Classical.choice` and `Quot.sound` (`ci/axioms.py`).
7. **Kernel replay.** `leanchecker` replays the proof modules into the kernel.
8. **Copied text.**
   - CI downloads the formal-conjectures files by that commit and checks that the copied blocks are verbatim, up to whitespace (`ci/fc_text.py`).
   - For #104, the cited project builds against formal-conjectures `9097e2f` itself, so `OMA.solution` has the catalogue type by construction. CI also checks that its `104.lean` is byte-identical to the one at `dcd11450`.

Logs from every step are uploaded as the run's artifacts.

## Scope and limits

- A Lean check establishes only the formal statement it is given. Here that is the formal-conjectures statement of each problem.
- We claim no priority and no new mathematics, and we have not peer-reviewed the proofs.
- `leanchecker` runs without `--fresh`: it replays the proof modules, but not Mathlib or the formal-conjectures library.
- For #145, `leanchecker` on `Solution` (which imports all of Mathlib) crashed with a segmentation fault in one run. `p145/pin.env` therefore sets `LEANCHECKER_CRASH_OK=1`: a crash of the tool is logged as a NOTE, while a kernel rejection would still fail the job. The log lists the modules actually replayed.
- For #145, #324, #885 and #886, the directory `OAI/` in the cited repository is its authors' copy of OpenAI's Lean release (openai/math). It is built from source and covered by the axiom reports. `leanchecker` replays only the authors' own modules and `Solution`. OpenAI's results there are kernel-checked but unrefereed.

## Licence

- The scripts and adapters are released under the Apache License 2.0 (`LICENSE`).
- The text copied from formal-conjectures is Copyright 2025 The Formal Conjectures Authors, also under Apache-2.0.
- The cited proofs are not vendored here. CI fetches them from their authors' repositories, and they remain under their authors' licences.
