#lang racket/base

;;; cli.rkt — `raco ucum`: the command line of the UCUM package.
;;;
;;;   raco ucum '<unit>'                 what the unit is: its name in words and its canonical form
;;;   raco ucum <file.ucum>              the same, for the expression in a file
;;;   raco ucum <value> <from> <to>      the value in another unit
;;;   raco ucum --tck [-v]               UCUM's functional tests (floor-ratcheted; needs the source)
;;; `--format json|outcome` prints a problem for a program. An argument is a file only when it ends in
;;; `.ucum`: `m` and `mg/dL` are units, whatever files there are.
;;; Exit codes: 0 ok · 1 not a unit, or not convertible · 2 usage.

(require (only-in fhir/subcommands run-from-source)
         (only-in racket/list first second third)
         (only-in racket/file file->string)
         ucum
         (only-in "engine.rkt" canonical->text text-dimension)
         (only-in "suggestion.rkt" known-spelling)
         "number.rkt" "text.rkt"
         (only-in fhir/diagnostic diagnostic diagnostic? diagnostic-lang diagnostic-phase diagnostic-severity
                  diagnostic-message diagnostic-loc emit-diagnostics format-flag loc loc-line loc-column
                  loc-position loc-span))

(provide unit-lines explained)

;; unit-lines : string -> (listof string)   what is said of a valid unit
(define (unit-lines unit)
  (define canonical (ucum-canonical unit))
  (list (format "name       ~a" (or (ucum-display unit) "(none)"))
        (if canonical
            (format "canonical  ~a ~a" (exact->decimal (car canonical)) (canonical->text canonical))
            "canonical  none: a scale with a function of its own (it converts alone, not in a product)")))

;; explained : diagnostic unit -> diagnostic   an unknown unit's message ends with what to write; the
;; whole text is looked up first (`mL/min/1.73m2`), then the part that is unknown
(define (explained d unit)
  (define l (diagnostic-loc d))
  (define part (substring unit (sub1 (loc-column l)) (min (string-length unit) (+ (sub1 (loc-column l)) (loc-span l)))))
  (define hint (cond [(known-spelling unit) (ucum-suggestion unit)]
                     [(eq? (diagnostic-phase d) 'compile) (ucum-suggestion part)]
                     [else ""]))
  (diagnostic (diagnostic-lang d) (diagnostic-phase d) (diagnostic-severity d)
              (string-append (diagnostic-message d) hint) l))

(define (usage [code 2])                             ; --help: stdout, exit 0
  ((if (zero? code) printf eprintf)
   (string-append "usage: raco ucum '<unit>' | <file.ucum>        what a unit is\n"
                  "       raco ucum <value> '<from>' '<to>'     convert\n"
                  "       raco ucum --tck [-v]                  UCUM's functional tests\n"
                  "options: --format text|json|outcome\n"))
  (exit code))

(module+ main
  (define-values (fmt args) (format-flag (vector->list (current-command-line-arguments))))

  ;; checked : string [text path] -> string   the unit, or its problem reported and exit 1
  (define (checked unit [text #f] [path #f])
    (define read (parse-ucum unit))
    (when (diagnostic? read)
      (define d (explained read unit))
      (define l (diagnostic-loc d))
      (define placed
        (if text
            (in-file d text path)
            (diagnostic (diagnostic-lang d) (diagnostic-phase d) (diagnostic-severity d) (diagnostic-message d)
                        (loc "<unit>" (loc-line l) (loc-column l) (loc-position l) (loc-span l)))))
      (emit-diagnostics (list placed) #:format fmt #:text-of (lambda (_) (or text unit)))
      (exit 1))
    unit)
  (define (describe unit) (for-each displayln (unit-lines unit)))

  (cond
    [(ormap (lambda (a) (member a '("-h" "--help"))) args) (usage 0)]
    [(null? args) (usage)]
    [(equal? (car args) "--tck")
     (parameterize ([current-command-line-arguments (list->vector (cdr args))])
       (run-from-source "ucum --tck" '(submod ucum/tests/run main)))]
    [(and (= (length args) 1) (regexp-match? #rx"^--" (car args))) (usage)]
    [(and (= (length args) 1) (regexp-match? #rx"(?i:[.]ucum)$" (car args)))
     (define text
       (with-handlers ([exn:fail:filesystem? (lambda (_) (eprintf "ucum: cannot read ~a\n" (car args)) (exit 2))])
         (file->string (car args))))
     (describe (checked (file-expression text) text (car args)))]
    [(= (length args) 1) (describe (checked (car args)))]
    [(= (length args) 3)
     (define value (decimal->exact (first args)))
     (unless value (eprintf "ucum: `~a` is not a number\n" (first args)) (exit 2))
     (define from (checked (second args)))
     (define to (checked (third args)))
     (define answer (ucum-convert value from to))
     (cond
       [answer (printf "~a ~a\n" (exact->decimal answer) to)]
       [else
        (define (what u) (define d (text-dimension u)) (and d (canonical->text (cons 1 d))))
        (eprintf "ucum: ~a\n"
                 (cond [(for/first ([u (in-list (list from to))] #:unless (what u)) u)
                        => (lambda (u) (format "`~a` holds a unit with a scale of its own (as Cel is) in a product: UCUM gives that no meaning" u))]
                       [(ucum-commensurable? from to) (format "~a `~a` has no value in `~a`" (first args) from to)]
                       [else (format "`~a` and `~a` measure different things (~a and ~a)" from to (what from) (what to))]))
        (exit 1)])]
    [else (usage)]))

(module+ test
  (require rackunit)
  (check-equal? (unit-lines "mg/dL") '("name       (milligram) / (deciliter)" "canonical  10 m-3.g"))
  (check-regexp-match #rx"none" (cadr (unit-lines "Cel")))
  (define (said u) (diagnostic-message (explained (parse-ucum u) u)))
  (check-equal? (said "mmHg") "`mmHg` is not a unit of UCUM (mercury is written mm[Hg])")
  (check-equal? (said "mL/min/1.73m2") "unexpected `m`: units are joined by `.` or `/` (did you mean `mL/min/{1.73_m2}`?)")
  (check-equal? (said "mg/msec") "`msec` is not a unit of UCUM (did you mean `ms`?)")
  (check-equal? (said "m/") "a unit is missing after `/`"))
