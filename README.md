# ucum — units of measure

[![CI](https://img.shields.io/github/actions/workflow/status/oloveluck/ucum/docs.yml?branch=main&label=CI)](https://github.com/oloveluck/ucum/actions/workflows/docs.yml)
[![raco pkg install ucum](https://img.shields.io/badge/raco_pkg_install-ucum-aa00ff)](https://pkgs.racket-lang.org/package/ucum)
[![Documentation](https://img.shields.io/badge/read-documentation-blue)](https://oloveluck.github.io/ucum/)
[![MIT License](https://img.shields.io/badge/license-MIT-green)](https://github.com/oloveluck/ucum/blob/main/LICENSE)

> One of the [FHIR languages](https://github.com/oloveluck/fhir), a set of small languages for health
> data, built for people and AI agents: read, check and convert the units the other languages measure in.

A measurement is a number and a unit, and units are written every way there is: `mmHg`, `mm Hg`,
`mm[Hg]`. [UCUM](https://ucum.org/ucum), the Unified Code for Units of Measure, gives each unit one
spelling and a definition, so that a program can compare and convert. This package reads UCUM
expressions, converts between them exactly, names them in words, and says what to write for a unit
that is not UCUM's.

```
$ ucum 'mg/(kg.d)'
name       (milligram) / ((kilogram) * (day))
canonical  0.0000000000115740740740741 s-1
$ ucum 20 kPa 'mm[Hg]'
150.012751083842 mm[Hg]
$ ucum 37 Cel '[degF]'
98.6 [degF]
$ ucum mg/msec
<unit>:1:4: ucum compile error: `msec` is not a unit of UCUM (did you mean `ms`?)
 1 | mg/msec
   |    ^^^^
```

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/oloveluck/fhir/main/install.sh | sh
```

This installs `ucum` and the [rest of the FHIR tools](https://github.com/oloveluck/fhir) as native
binaries, for Linux (x86-64) and macOS. For Racket,
`raco pkg install --auto ucum` installs it as a package, and the command is `raco ucum`.

## Documentation

**[oloveluck.github.io/ucum](https://oloveluck.github.io/ucum/)**: a first example, how to write a
unit, the limits, and the reference.

- For agents: [guide.md](guide.md), each example tested; and the
  [ucum skill](.claude/skills/ucum/SKILL.md).
- How well it works (all 573 of UCUM's functional tests): [TESTING.md](TESTING.md).
- How it is built: [CLAUDE.md](CLAUDE.md).

License: MIT. UCUM's table (`ucum-essence.xml`) is copyright Regenstrief Institute, Inc., and used
under the [UCUM license](https://ucum.org/license).
