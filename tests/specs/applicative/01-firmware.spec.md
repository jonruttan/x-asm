# The Z80 Membership Card's firmware
@weight 4

Josh Bensadon's ZMCV15.ASM, v1.5 of the Z80 Membership Card's monitor
(2017), assembled for the Z80 and compared, record by record, with the
ZMCV15.HEX published beside it.  Its line endings are CR LF; a record is
compared without them.

The firmware is not part of this repository.  ASM_ZMC_V15 names the
directory that holds ZMCV15.ASM, the BASICZ80.ASM it includes and
ZMCV15.HEX, unchanged from their publication.  This spec is in the
applicative lane, which runs only when named: an assembly of its 7,500
lines takes about 40 s.

    ASM_ZMC_V15=DIR sh tests/spec-runner.sh tests/specs/applicative/01-firmware.spec.md

The answer is (RECORDS DIFFERING ERRORS): ZMCV15.HEX's 435 records, none
of ours different, and no error.

## the published pair

### byte for byte

```asm
(import x/sys/file)
(import x/sys/posix)
(import x/sys/gc)
(import x/core/doors char->int str-byte-ref)
(def sp-dir (Sys getenv "ASM_ZMC_V15"))
(when (null? sp-dir) (error "ASM_ZMC_V15 names no directory"))
(def sp-read
  (fn (_ name)
    (let ((path (Str8 append sp-dir "/" name))) (if (File exists? path) (File read-all path) ()))))
(def sp-records
  (fn (_ text)
    (List reject (fn (_ s) (= (Str8 length s) 0))
      (List map (fn (_ s) (if (and (> (Str8 length s) 0) (= (char->int (str-byte-ref s (- (Str8 length s) 1))) 13))
                            (Str8 sub 0 (- (Str8 length s) 1) s) s))
                (Str8 split "\n" text)))))
(def sp-r (asmx-assemble (sp-read "ZMCV15.ASM") "Z80" sp-read))
(Heap collect)
(def sp-ours (sp-records (asm-hex (first sp-r) (sp-r 3))))
(def sp-theirs (sp-records (sp-read "ZMCV15.HEX")))
(def sp-differing
  (fn (self a b n)
    (match ((and (null? a) (null? b)) n)
           ((or (null? a) (null? b)) (+ n (List length a) (List length b)))
           ((str=? (first a) (first b)) (self (rest a) (rest b) n))
           (#t (self (rest a) (rest b) (+ n 1))))))
(write (list (List length sp-theirs) (sp-differing sp-ours sp-theirs 0) (sp-r 2)))
```
---
    (435 0 ())
