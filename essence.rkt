#lang racket/base

;;; essence.rkt — UCUM's essence file (ucum-essence.xml) read into plain data.
;;;
;;; tables.rkt reads it when it is COMPILED and keeps the answer as a literal, so a process builds its
;;; unit tables from a datum instead of parsing 200 KB of XML the first time a unit is checked (90 ms
;;; with the XML library's load, in every validation that meets a Quantity).
;;;
;;; Data definition
;;;   An Essence is (list Prefixes PrefixNames BaseUnits UnitNames Units NonMetric), each an association
;;;   list sorted by code (NonMetric a sorted list of codes):
;;;     Prefixes     (code . exact factor)            "m" -> 1/1000
;;;     PrefixNames  (code . name)                    "m" -> "milli"
;;;     BaseUnits    (code . dimension letter)        "m" -> "L"
;;;     UnitNames    (code . name), units and base units both
;;;     Units        (code . (cons factor unit-text)), (code . arbitrary) or (code . Special): a unit whose
;;;                  value the essence states as a factor of another unit; one it calls arbitrary
;;;                  (isArbitrary) and states over nothing but 1; one it defines by a function (special.rkt)
;;;     NonMetric    the units that take no prefix (isMetric="no")

(require racket/string racket/list xml (only-in "special.rkt" special))
(provide essence-of)

;; essence-of : path -> Essence
(define (essence-of file)
  (define doc (call-with-input-file file read-xml))
  (define prefixes '()) (define prefix-names '()) (define base-units '()) (define unit-names '()) (define units '()) (define non-metric '())
  (define-syntax-rule (push! l x) (set! l (cons x l)))
  (let walk ([x (document-element doc)])
    (when (element? x)
      (case (element-name x)
        [(prefix) (let ([code (attr x 'Code)] [v (child x 'value)] [n (child x 'name)])
                    (when (and code v) (push! prefixes (cons code (parse-ucum-num (attr v 'value)))))
                    (when (and code n) (push! prefix-names (cons code (element-text n)))))]
        [(base-unit) (let ([code (attr x 'Code)] [d (attr x 'dim)] [n (child x 'name)])
                       (when (and code d) (push! base-units (cons code d)))
                       (when (and code n) (push! unit-names (cons code (element-text n)))))]
        [(unit) (let ([code (attr x 'Code)] [v (child x 'value)] [n (child x 'name)])
                  (when (and code n) (push! unit-names (cons code (element-text n))))
                  (when code
                    (when (equal? (attr x 'isMetric) "no") (push! non-metric code))
                    (define unit-ref (and v (attr v 'Unit)))
                    (define num (let ([val (and v (attr v 'value))]) (and val (parse-ucum-num val))))
                    (push! units (cons code (cond [(not (and unit-ref num)) (special-of code unit-ref)]
                                                  ;; (`[IU]` is arbitrary and 1 `[iU]`: another name of it)
                                                  [(and (equal? (attr x 'isArbitrary) "yes") (equal? unit-ref "1")) 'arbitrary]
                                                  [else (cons num unit-ref)])))))]
        [else (void)])
      (for ([c (element-content x)]) (walk c))))
  ;; a code stated twice keeps its LAST statement, as setting a table in document order did (the
  ;; lists are newest first, and remove-duplicates keeps the first it meets)
  (define (table l) (sort (remove-duplicates l #:key car) string<? #:key car))
  (list (table prefixes) (table prefix-names) (table base-units) (table unit-names) (table units) (sort (remove-duplicates non-metric) string<?)))

(define (attr e name) (for/or ([a (element-attributes e)]) (and (eq? (attribute-name a) name) (attribute-value a))))
(define (child e tag)
  (for/or ([c (element-content e)] #:when (and (element? c) (eq? (element-name c) tag))) c))

;; element-text : element -> string   the character data directly inside it, entities resolved
;; (`&#232;` in "ampère")
(define (element-text e)
  (apply string-append
         (for/list ([c (in-list (element-content e))] #:when (or (pcdata? c) (entity? c)))
           (cond [(pcdata? c) (pcdata-string c)]
                 [else (let ([t (entity-text c)])
                         (if (exact-integer? t) (string (integer->char t)) (format "&~a;" t)))]))))

;; special-of : string string -> Special   a special unit's definition, `degf(5 K/9)`: the function,
;; a number, the unit it multiplies (the specification's 23.1). One that does not read stops the build
(define (special-of code text)
  (define m (regexp-match #px"^([^(]+)[(]([^ ]+) (.+)[)]$" (or text "")))
  (unless m (error 'ucum-essence "`~a` has no definition this package reads: ~s" code text))
  (special (string-downcase (cadr m)) (parse-ucum-num (caddr m)) (cadddr m)))

;; parse-ucum-num : string -> exact rational | #f   "6.0221367e23", "1e-3", "0.01"
(define (parse-ucum-num s)
  (define m (regexp-match #px"^([+-]?[0-9]*[.]?[0-9]+)(?:[eE]([+-]?[0-9]+))?$" (string-trim s)))
  (and m (let* ([mant (list-ref m 1)] [ex (let ([e (list-ref m 2)]) (if e (string->number e) 0))]
                [dm (regexp-match #px"^([+-]?)([0-9]*)(?:[.]([0-9]+))?$" mant)])
           (and dm
                (let* ([sign (if (equal? (list-ref dm 1) "-") -1 1)]
                       [ip (list-ref dm 2)] [fp (or (list-ref dm 3) "")]
                       [digits (string->number (string-append (if (equal? ip "") "0" ip) fp))]
                       [scale (string-length fp)])
                  (* sign digits (expt 10 (- ex scale))))))))

(module+ test
  (require rackunit racket/runtime-path)
  (define-runtime-path file "ucum-essence.xml")
  (define e (essence-of file))
  (check-equal? (cdr (assoc "m" (car e))) 1/1000)
  (check-equal? (cdr (assoc "m" (cadr e))) "milli")
  (check-equal? (cdr (assoc "m" (caddr e))) "L")
  (check-equal? (cdr (assoc "A" (cadddr e))) "ampère")
  (check-equal? (cdr (assoc "Cel" (list-ref e 4))) (special "cel" 1 "K"))
  (check-equal? (cdr (assoc "B[SPL]" (list-ref e 4))) (special "2lg" 2 "10*-5.Pa"))
  (check-equal? (cdr (assoc "[m/s2/Hz^(1/2)]" (list-ref e 4))) (special "sqrt" 1 "m2/s4/Hz"))
  (check-equal? (cdr (assoc "[iU]" (list-ref e 4))) 'arbitrary)
  (check-equal? (cdr (assoc "[IU]" (list-ref e 4))) '(1 . "[iU]"))
  (check-true (and (member "[in_i]" (list-ref e 5)) #t))
  (check-false (member "[iU]" (list-ref e 5)))
  (check-equal? (parse-ucum-num "6.0221367e23") 602213670000000000000000)
  (check-equal? (parse-ucum-num "1e-3") 1/1000))
