# CLAUDE.md — ucum

Conventions, HTDP design style and the family's map live in the main `fhir` repo's CLAUDE.md; this file
holds only the notes for this package. This repo root IS the `ucum` collection. It depends on `fhir`
alone (diagnostics, suggestions, the editor contract) and `fhirpath` builds on it; it must never
require `fhirpath` or anything above it.

## The parts
- `ucum-essence.xml` is UCUM's published table, vendored. `essence.rkt` reads it and `tables.rkt` keeps
  the result as a literal WHEN IT IS COMPILED (`register-external-file`: an edit recompiles it), so no
  process loads the XML library. No unit, prefix or factor is typed in code.
- `parser/` is the language: `ast.rkt` states what a Unit is, `parse.rkt` reads one by recursive descent
  over the characters. No tokenizer: what makes an atom depends on its surroundings (`10*3`, `[in_i]2`).
  A mistake is a Diagnostic at its character: phase `parse` for syntax, `compile` for a unit the table
  lacks. `parse-ucum/no-why` is the same reading for callers that only want to know.
- `engine.rkt` is what a Unit means, each a `match` over the data definition: the canonical form (an
  exact magnitude and a dimension), the name in words. `text-canonical` keeps the last 512 answers:
  quantities are compared in the same few units again and again (4.6 -> 0.05 µs a question).
- `special.rkt` is the functions of the units that are scales (Cel, [pH], decibels), from the
  specification's prose.
- `suggestion.rkt` is the one hand-written table: common clinical spellings and what each means. The
  validator, FSH, CQL and the command line all say it from here.
- `main.rkt` is the interface (`(submod ucum unchecked)` for the family's engines). `cli.rkt` is
  `raco ucum`, `lang/reader.rkt` + `base.rkt` are `#lang ucum` (fhir/lang/kept's rule), `support.rkt` is
  the editor's.

## One reading (2026-12-30: split out of fhirpath)
The engine was `fhirpath/ucum.rkt` (its history came along). It read a unit's text four times, each its
own way: for validity, for the canonical form, for the display name, and a term at a time. Two of them
did not agree with the first. Now there is one parser and everything reads its tree. Old and new were
asked the same 210,000 texts; no text changed validity, and every difference is one of:
- **A unit in round brackets has a canonical form and a name** (`mg/(kg.d)`, 43 of the functional
  tests' own units). It was valid and had neither, so `5 'mg/(kg.d)' = 5 'mg/kg/d'` compared to nothing.
- **A text that is no unit has neither.** `g/12h` was not valid, yet read as g·h/12 and converted, wrongly.
- `m/0` has no canonical form (it raised); a name leaves out an annotation's operator (`{a}.m` was
  ` * (meter)`) and a factor's leading zeros.

## As the specification says (2026-12-31)
Read rule by rule from https://ucum.org/ucum; the published table decides which units each rule is for.
- **A prefix stands before a metric unit only** (4.1, 11.1; `isMetric`, `tables.rkt` `metric?`): `k[in_i]`
  is no unit, and its message says why. Of 1,416 different UCUM codes in the family's packages,
  guides and measures none changed validity. (No unit of the table also reads as a prefix and a
  metric unit, so which is tried first does not matter.)
- **An arbitrary unit is a dimension of its own** (24.3, 25.1; `isArbitrary`): the eighth part of a
  Dimension. `[IU]` was the number 1, and so was `mol`'s kind of thing. `[IU]` is the table's other
  name of `[iU]`. 25.1 read to the letter says no TERM with one compares to another; here
  `m[IU]/mL` still converts to `[IU]/L`, because the table calls `[iU]` metric and 17.1 makes a unit
  commensurable with itself.
- **A special unit converts through its function** (21 to 23; `special.rkt`), alone, under a prefix or
  a number, and in no other term. The table names the function; what it computes is the prose's, cited
  there. The table's own text (`degf(5 K/9)`) is read, not its `<function>` element, which gives
  `%[slope]` degrees where the text and the specification say radians.
- **A number in a unit is positive** (8.1): `m/0` is refused.

## Where this package is wider than the text, on purpose
- A space inside an annotation (6.1 stops at `!`; 3 says an implementation MAY flag it) and an annotation
  on a number (the grammar has none): published content writes `{clock time}` and `/100{WBC}`, and UCUM's
  functional tests hold `1{c}` valid.
- `J/Cel` parses (the grammar takes it) and has no meaning (22.1).
- `10+3` is refused, as the grammar and the functional tests have it; 9's note reads `2+10` as 1024.

## Not done, named
- The case-insensitive spellings (3.4).
- No workspace support (`ucum/workspace`): a unit defines no resource.
