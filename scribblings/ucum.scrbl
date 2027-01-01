#lang scribble/manual
@; Text in @tt is shown exactly as written: no curly quotes, and "--" stays two hyphens.
@(require (only-in scribble/core [element literal-element]))
@(define (tt . text) (literal-element (quote tt) text))
@(require (for-label racket/base racket/contract ucum ucum/parser/ast (only-in fhir/diagnostic diagnostic?)))

@title{ucum: units of measure}

A lab result says 90, and the number means nothing until you know its unit. People write units many
ways (@tt{mmHg}, @tt{mm Hg}, @tt{mm[Hg]}), so a program that reads data from several places cannot
tell whether two of them are the same.

@hyperlink["https://ucum.org/ucum"]{UCUM}, the Unified Code for Units of Measure, settles that. It
gives each unit one spelling, and defines each by others, down to the metre, the second and the gram.
Health data uses it everywhere: the unit of every measurement in FHIR is meant to be a UCUM one.

This package reads UCUM units, converts between them exactly, says what they are in words, and tells
you what to write when a unit is not one of UCUM's.

Part of the @hyperlink["https://oloveluck.github.io/fhir/"]{fhir} family of FHIR languages and tools.

@table-of-contents[]

@section{What you can do with it}

@itemlist[
@item{@bold{Check a unit}, and learn what to write instead: @secref["first"].}
@item{@bold{Convert a value} to another unit: @secref["convert"].}
@item{@bold{Keep a unit in a file} that a program can use: @secref["module"].}]

@section[#:tag "first"]{A first example}

@bold{1. Install} the tools as the @hyperlink["https://oloveluck.github.io/fhir/"]{family's front
page} describes. The command is then @tt{ucum}. (With the
packages installed from source, @tt{raco ucum} is the same command.)

@bold{2. Ask about a unit.} Milligrams per decilitre, the unit of many blood tests:

@verbatim|{
$ ucum mg/dL
name       (milligram) / (deciliter)
canonical  10 m-3.g
}|

The first line is the unit in words. The second is the same unit in UCUM's base units: one milligram
per decilitre is 10 grams per cubic metre. Two units measure the same thing when that last part is the
same.

@bold{3. Make a mistake.}

@verbatim|{
$ ucum mg/msec
<unit>:1:4: ucum compile error: `msec` is not a unit of UCUM (did you mean `ms`?)
 1 | mg/msec
   |    ^^^^
}|

The message gives the place, and what you most likely meant.

@section[#:tag "convert"]{Converting}

Give a number, the unit it is in and the unit you want:

@verbatim|{
$ ucum 20 kPa 'mm[Hg]'
150.012751083842 mm[Hg]
$ ucum 5 kg s
ucum: `kg` and `s` measure different things (g and s)
}|

Quote a unit that has brackets or a star, so that the shell leaves it alone. The arithmetic is exact;
the answer is printed to 15 significant digits. Temperatures convert too: @tt{ucum 37 Cel '[degF]'} is @tt{98.6 [degF]}.

The command exits with 0 when all is well, 1 when a text is no unit or two units do not convert, and 2
when it was called wrongly. @tt{--format json} writes an error for a program to read.

@section{Writing a unit}

@itemlist[
@item{@tt{.} multiplies and @tt{/} divides, from left to right: @tt{mg/kg.d} is milligrams per
kilogram, times days. For "per kilogram and day" write @tt{mg/(kg.d)} or @tt{mg/kg/d}.}
@item{A slash at the start is "one over": @tt{/min} is per minute.}
@item{An exponent follows its unit: @tt{m2}, @tt{s-2}. A thousand is @tt{10*3}.}
@item{A prefix goes before the unit: @tt{mg}, @tt{kPa}, and @tt{u} for micro, @tt{umol}.}
@item{Customary units are in square brackets: @tt{[in_i]} the inch, @tt{[lb_av]} the pound,
@tt{[degF]}.}
@item{Text in braces is a note and means nothing: @tt|{{beats}/min}| is @tt{/min}.}
@item{Capitals matter, and there are no spaces.}]

@section[#:tag "module"]{A unit in a file}

A file can hold one unit. Save this as @tt{dose.ucum}:

@verbatim|{
#lang ucum
mg/(kg.d)
}|

@verbatim|{
$ ucum dose.ucum
name       (milligram) / ((kilogram) * (day))
canonical  0.0000000000115740740740741 s-1
}|

With the first line the file is also a Racket module (this needs
@hyperlink["https://oloveluck.github.io/fhir/#(part._source)"]{the source install}). It provides @tt{source} (the text), @tt{unit} (the tree), @tt{canonical} and @tt{name}. A text that is
no unit is an error when the file is built, at its line and column.

@section{Words used here}

@itemlist[
@item{@bold{Atom}: a unit UCUM's table names, such as @tt{g} or @tt{[in_i]}.}
@item{@bold{Annotation}: a note in braces.}
@item{@bold{Base units}: the seven the others are defined by: @tt{m s g rad K C cd}.}
@item{@bold{Canonical form}: a unit as a number times base units.}
@item{@bold{Commensurable}: measuring the same thing, so that one converts to the other.}
@item{@bold{Special unit}: a scale with a function of its own and not a multiple of a unit, such as
degrees Celsius, pH or the decibel.}
@item{@bold{Arbitrary unit}: one whose size depends on the assay, such as @tt{[IU]}. It converts to itself
alone.}
@item{@bold{Metric unit}: one that takes a prefix. @tt{g} does, @tt{[in_i]} does not.}]

@section{Limits}

@itemlist[
@item{A special unit inside a product (@tt{J/Cel}) is accepted and not converted: UCUM gives it no meaning.}
@item{A logarithm's or a tangent's value is a floating-point number; every other one is exact.}
@item{Only UCUM's case-sensitive spellings are read: @tt{ML} is a megalitre, not a millilitre.}
@item{Mass and amount of substance do not convert: @tt{mg/dL} to @tt{mmol/L} needs the substance.}]

@section{How it is tested}

All 573 of UCUM's functional tests pass, and every definition of its table is checked against the
engine. @hyperlink["https://github.com/oloveluck/ucum/blob/main/TESTING.md"]{TESTING.md} has the rest.

@section{Reference}

@defmodule[ucum]

Every function takes a unit as text. A text that is no unit gives @racket[#f], never an exception.

@defproc[(ucum-valid? [unit string?]) boolean?]{Whether the text is a UCUM unit. Special units are.}
@defproc[(ucum-convert [value rational?] [from string?] [to string?]) (or/c rational? #f)]{The value in
the other unit, exact: @racket[(ucum-convert 4 "g" "mg")] is @racket[4000]. @racket[#f] when the units
are not commensurable, or there is no such value (the pH of 0 mol/L). Special units convert too:
@racket[(ucum-convert 37 "Cel" "[degF]")] is @racket[493/5].}
@defproc[(ucum-amount [value rational?] [unit string?]) (or/c (cons/c rational? vector?) #f)]{A value in
a unit as so much of the base units: 37 @tt{Cel} is 310.15 of @tt{K}. For comparing two measurements
whatever units they are in.}
@defproc[(ucum-commensurable? [a string?] [b string?]) boolean?]
@defproc[(ucum-canonical [unit string?]) (or/c (cons/c rational? vector?) #f)]{The magnitude and the
exponents of @tt{m s g rad K C cd}, in that order, then a list of the arbitrary units it holds, each with
its exponent. @racket[#f] for a special unit, which is a multiple of nothing.}
@defproc[(ucum-display [unit string?]) (or/c string? #f)]{The unit in words, as UCUM's functional tests
write it: @racket["m3.kg-1"] gives @racket["(meter ^ 3) * (kilogram ^ -1)"].}
@defproc[(ucum-suggestion [unit string?]) string?]{For a text that is no unit, what to write instead, as
the end of a message: @racket[(ucum-suggestion "msec")] is @racket[" (did you mean `ms`?)"].}
@defproc[(parse-ucum [unit string?]) (or/c unit-expression? diagnostic?)]{The unit as a tree, or what is
wrong and where.}

@subsection{The tree}
@defmodule[ucum/parser/ast]

@defproc[(unit-expression? [v any/c]) boolean?]
@deftogether[(
@defstruct*[unit-one ()]
@defstruct*[unit-factor ([n exact-positive-integer?])]
@defstruct*[unit-atom ([prefix (or/c string? #f)] [code string?])]
@defstruct*[unit-power ([unit unit-expression?] [n exact-integer?])]
@defstruct*[unit-annotated ([unit unit-expression?] [text string?])]
@defstruct*[unit-group ([unit unit-expression?])]
@defstruct*[unit-product ([a unit-expression?] [b unit-expression?])]
@defstruct*[unit-quotient ([a unit-expression?] [b unit-expression?])]
@defstruct*[unit-per ([unit unit-expression?])])]{
Unity (the empty text), a whole number, a unit of the table with its prefix, a unit and its exponent, a
unit and its note, a bracket, a product, a quotient, and a leading slash. All are prefab structs.}
