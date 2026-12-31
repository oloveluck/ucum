#lang racket/base

;;; main.rkt — `(require ucum)`: UCUM, the Unified Code for Units of Measure, for programs.
;;;
;;; A unit is given as its text (`mg/dL`), the way data holds it. The parts:
;;;   tables.rkt        UCUM's published table, read when this package is built
;;;   parser/           the text as a tree (`parse-ucum`: the Unit, or the Diagnostic at the mistake)
;;;   engine.rkt        what a tree means: the canonical form, the name in words
;;;   suggestion.rkt    what to write for a unit that is not UCUM's
;;; The functions here take any text and never raise: a text that is no unit is #f (`ucum-valid?`
;;; says so); `parse-ucum` says why.

(require racket/contract
         "parser/ast.rkt"
         (only-in fhir/diagnostic diagnostic?)
         (only-in (submod "parser/parse.rkt" unchecked) parse-ucum parse-ucum/no-why)
         (only-in "engine.rkt" text-canonical unit-display amount-of value-in text-dimension)
         (only-in "suggestion.rkt" ucum-suggestion))

(provide
 (contract-out #:unprotected-submodule unchecked
  ;; the unit as a tree (ucum/parser/ast), or what is wrong with the text and where
  [parse-ucum        (-> string? (or/c unit-expression? diagnostic?))]
  ;; a unit of UCUM's?
  [ucum-valid?       (-> string? boolean?)]
  ;; the unit as an exact magnitude and a Dimension (tables.rkt): the exponents of m s g rad K C cd,
  ;; then the arbitrary units it holds with theirs. #f for a unit that is no multiple of anything: a
  ;; special one (Cel, [degF], [pH]), which `ucum-amount` reads
  [ucum-canonical    (-> string? (or/c (cons/c rational? vector?) #f))]
  ;; a value in a unit as (cons amount Dimension), a special unit's too: 37 Cel is 310.15 of K. Exact
  ;; but for a logarithm's or a tangent's (a float)
  [ucum-amount       (-> rational? string? (or/c (cons/c rational? vector?) #f))]
  ;; do they measure the same thing? (Cel and [degF] do; [IU] and mol do not)
  [ucum-commensurable? (-> string? string? boolean?)]
  ;; value first-unit second-unit -> the value in the second unit, exact as `ucum-amount` is; #f when
  ;; they measure different things, one is no unit, or there is no such value (the pH of 0 mol/L)
  [ucum-convert      (-> rational? string? string? (or/c rational? #f))]
  ;; the unit in words, as UCUM's functional tests write it: "(meter ^ 3) * (kilogram ^ -1)"
  [ucum-display      (-> string? (or/c string? #f))]
  ;; for a text that is no unit, what to write instead, as the end of a message:
  ;; " (did you mean `ms`?)", " (mercury is written mm[Hg])"
  [ucum-suggestion   (-> string? string?)]))
;; The family's own engines (FHIRPath's quantities) require (submod ucum unchecked): the same names
;; without their contracts.

(define (ucum-valid? unit) (and (parse-ucum/no-why unit) #t))
(define (ucum-canonical unit) (text-canonical unit))
(define (ucum-commensurable? a b)
  (define da (text-dimension a))
  (and da (equal? da (text-dimension b))))
(define (ucum-amount value unit) (amount-of value unit))
(define (ucum-convert value from to)
  (define amount (amount-of value from))
  (and amount (value-in amount to)))
(define (ucum-display unit)
  (define u (parse-ucum/no-why unit))
  (and u (unit-display u)))

(module+ test
  (require rackunit)
  (check-true  (ucum-commensurable? "g" "mg"))
  (check-true  (ucum-commensurable? "wk" "d"))
  (check-false (ucum-commensurable? "g" "s"))
  (check-equal? (ucum-convert 4 "g" "mg") 4000)
  (check-equal? (ucum-convert 1 "wk" "d") 7)
  (check-equal? (ucum-convert 1 "min" "s") 60)
  (check-equal? (ucum-convert 1 "km" "m") 1000)
  (check-equal? (ucum-convert 20 "kPa" "mm[Hg]") (/ 20000000 133322))
  ;; an arbitrary unit converts to itself alone, prefixes and volumes as ever
  (check-equal? (ucum-convert 5 "[IU]/mL" "k[iU]/L") 5)
  (check-false  (ucum-convert 1 "[IU]" "mol"))
  (check-false  (ucum-convert 1 "[IU]" "1"))
  (check-false  (ucum-convert 1 "[CFU]/mL" "[PFU]/mL"))
  (check-false  (ucum-valid? "k[in_i]"))
  (check-equal? (ucum-convert 24 "mg/(kg.d)" "mg/kg/h") 1)
 ;; special units, through their functions: temperatures exactly
  (check-equal? (ucum-convert 37 "Cel" "[degF]") 493/5)
  (check-equal? (ucum-convert 493/5 "[degF]" "Cel") 37)
  (check-equal? (ucum-convert 0 "K" "Cel") -5463/20)
  (check-equal? (ucum-convert 80 "[degRe]" "Cel") 100)
  (check-equal? (ucum-convert 37000 "mCel" "Cel{oral}") 37)
  (check-equal? (ucum-convert 5 "2.Cel" "Cel") 10)
  (check-equal? (ucum-convert 7 "[pH]" "nmol/L") 100)
  (check-= (ucum-convert 74/10 "[pH]" "umol/L") 0.0398 1e-4)     ; the specification: "0.04 umol/l"
  (check-equal? (ucum-convert 60 "dB[mV]" "V") 1)
  (check-equal? (ucum-convert 1 "V" "dB[uV]") 120)
  (check-= (ucum-convert 100 "[p'diop]" "deg") 45.0 1e-9)
  (check-false  (ucum-convert 0 "mol/L" "[pH]"))
  (check-false  (ucum-convert 1 "J/Cel" "J/K"))
  (check-true   (ucum-commensurable? "Cel" "[degF]"))
  (check-false  (ucum-commensurable? "Cel" "s"))
  (check-false  (ucum-canonical "Cel"))
  (check-true   (ucum-valid? "Cel"))
  (check-false  (ucum-valid? "mmHg")))
