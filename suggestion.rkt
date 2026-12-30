#lang racket/base

;;; suggestion.rkt — for a text that is no UCUM unit, what to write instead.
;;;
;;; Clinical data is full of units people write their own way: `mmHg`, `msec`, `mEq/L`, `bpm`. UCUM
;;; says what the units are and not how they are misspelt, so the spellings are a table of this
;;; package's; that every unit it suggests is a unit is a test.

(require (only-in fhir/suggest did-you-mean)
         (only-in (submod "parser/parse.rkt" unchecked) parse-ucum/no-why))

(provide ucum-suggestion known-spelling)

;; common-units : clinical units, the names a misspelt one is matched against
(define common-units
  '("mm[Hg]" "kg" "g" "mg" "ug" "mg/dL" "g/dL" "g/L" "mmol/L" "umol/L" "mmol/mol" "%" "/min" "cm" "m" "mm"
    "kg/m2" "[in_i]" "[lb_av]" "Cel" "[degF]" "mL" "L" "h" "min" "s" "ms" "d" "wk" "mo" "a" "10*3/uL" "10*9/L"
    "U/L" "[IU]/L" "mL/min/{1.73_m2}" "mL/min" "/[HPF]" "{beats}/min" "{breaths}/min" "kPa" "mosm/kg" "ng/mL" "pg/mL"))
;; ucum-spellings : common clinical spellings that are not UCUM, with the UCUM code each means
(define ucum-spellings
  '(("msec" . "ms") ("millisec" . "ms") ("millisecond" . "ms") ("milliseconds" . "ms")
    ("sec" . "s") ("secs" . "s") ("second" . "s") ("seconds" . "s")
    ("mins" . "min") ("minute" . "min") ("minutes" . "min") ("hr" . "h") ("hrs" . "h") ("hour" . "h") ("hours" . "h")
    ("day" . "d") ("days" . "d") ("week" . "wk") ("weeks" . "wk") ("year" . "a") ("years" . "a") ("yr" . "a") ("yrs" . "a")
    ("bpm" . "/min") ("beats/min" . "/min") ("breaths/min" . "/min") ("/minute" . "/min")
    ("kgs" . "kg") ("lbs" . "[lb_av]") ("lb" . "[lb_av]") ("in" . "[in_i]") ("inch" . "[in_i]")
    ("degc" . "Cel") ("°c" . "Cel") ("c" . "Cel") ("degf" . "[degF]") ("°f" . "[degF]")
    ("mmol/mol" . "mmol/mol") ("percent" . "%") ("cc" . "mL") ("ml" . "mL")
    ("ml/min/1.73m2" . "mL/min/{1.73_m2}") ("ml/min/1.73 m2" . "mL/min/{1.73_m2}") ("ml/min/1.73m^2" . "mL/min/{1.73_m2}")
    ;; milliequivalents and international units, as labs write them (potassium, sodium: mEq/L = mmol/L
    ;; for a monovalent ion; UCUM's atoms are lower-case eq and bracketed [IU])
    ("meq/l" . "meq/L") ("meq" . "meq") ("eq/l" . "eq/L") ("iu" . "[IU]") ("iu/l" . "[IU]/L")
    ("iu/ml" . "[IU]/mL") ("miu/l" . "m[IU]/L") ("miu/ml" . "m[IU]/mL") ("uiu/ml" . "u[IU]/mL")))
;; known-spelling : string -> string | #f   the UCUM unit a common spelling means
(define (known-spelling code)
  (define known (assoc (string-downcase code) ucum-spellings))
  (and known (cdr known)))

;; ucum-suggestion : string -> string   the end of a message: " (did you mean `ms`?)", or where the
;; syntax is explained when nothing is near
(define (ucum-suggestion code)
  (define known (known-spelling code))
  (define near (if known (format " (did you mean `~a`?)" known) (did-you-mean code common-units)))
  (cond [(not (equal? near "")) near]
        [(regexp-match? #rx"(?i:hg)" code) " (mercury is written mm[Hg])"]
        [else " (see https://ucum.org/ucum for its syntax)"]))

(module+ test
  (require rackunit)
  (for ([unit (in-list (append common-units (map cdr ucum-spellings)))])
    (check-true (and (parse-ucum/no-why unit) #t) unit))
  (check-equal? (ucum-suggestion "msec") " (did you mean `ms`?)")
  (check-equal? (ucum-suggestion "mEq/L") " (did you mean `meq/L`?)")
  (check-equal? (ucum-suggestion "mmHg") " (mercury is written mm[Hg])")
  (check-regexp-match #rx"ucum.org" (ucum-suggestion "zzzzzzzz")))
