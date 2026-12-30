# UCUM, the Unified Code for Units of Measure

UCUM gives every unit one spelling and an exact definition. FHIR's Quantity, FHIRPath's `5 'mg'`,
CQL's quantities and FSH's `5 'mg'` all hold a UCUM expression. This package reads one, converts it,
names it, and says what is wrong with one that is not.

## Official reference
- The specification: https://ucum.org/ucum

## Cheat sheet
Each line is an expression of its own:
```ucum
mg/dL
```
```ucum
mm[Hg]
```
```ucum
kg/m2
```
```ucum
/min
```
```ucum
{beats}/min
```
```ucum
10*3/uL
```
```ucum
mg/(kg.d)
```
```ucum
mL/min/{1.73_m2}
```
```ucum
%
```

- `.` multiplies and `/` divides, with one precedence, from the left: `mg/kg.d` is (mg/kg)·d. Use
  brackets for the rest: `mg/(kg.d)`, or divide twice: `mg/kg/d`.
- A leading `/` is one over: `/min` is per minute.
- An exponent follows its unit, signed or not: `m2`, `s-2`. `10*3` and `10^3` are a thousand.
- A prefix stands before a unit with no space: `mg`, `umol`, `kPa` (`u` is micro).
- Units that are not metric are in square brackets: `[in_i]`, `[lb_av]`, `[degF]`, `[IU]`.
- A note in braces means nothing: `mL{total}` is mL. ASCII only.
- Case matters: `m` is metre, `M` is the prefix mega; `mo` is a month, `a` a year.
- No spaces.

## What people write, and what UCUM writes

| written | UCUM | written | UCUM |
|---|---|---|---|
| `msec` | `ms` | `bpm` | `/min` |
| `mEq/L` | `meq/L` | `lbs` | `[lb_av]` |
| `IU/L` | `[IU]/L` | `°C` | `Cel` |
| `hr` | `h` | `°F` | `[degF]` |
| `mL/min/1.73m2` | `mL/min/{1.73_m2}` | `year` | `a` |

`mmHg` is written `mm[Hg]`.

## Running it
**Command line.** `ucum` (or `raco ucum`):
```
ucum 'mg/dL'                 # its name in words and its canonical form
ucum 90 mg/dL g/L            # 0.9 g/L
ucum dose.ucum               # the unit in a file
```
Quote a unit with brackets or `*`. A problem is reported at its character (`--format json` or
`outcome` for a program), exit status 1. Only an argument ending in `.ucum` is a file.

**From Racket.** `(require ucum)`: `ucum-valid?`, `ucum-convert`, `ucum-commensurable?`,
`ucum-canonical`, `ucum-display`, `ucum-suggestion`, `parse-ucum`.

**As a module.** A file that starts with `#lang ucum` holds one expression and provides `source`,
`unit` (the tree), `canonical` and `name`; a text that is no unit fails the build at its character.

## Common problems
- `is not a unit of UCUM`: usually a spelling of the table above, or a case (`mg/dl` is right too:
  UCUM has both `l` and `L`).
- `units are joined by . or /`: two units side by side, `g/12h`. Write `g/(12.h)`.
- A temperature does not convert: `Cel`, `[degF]`, `[pH]` and the decibels are defined by a function
  and not a factor. They are valid units; this package does not convert them.
- Two units do not convert though both are right: they measure different things. `mg/dL` and
  `mmol/L` differ by the substance's molar mass, which no unit holds.
- `[IU]` and other arbitrary units have no size in UCUM; here they count as the number 1, so check
  the unit's name before trusting a conversion that involves one.
