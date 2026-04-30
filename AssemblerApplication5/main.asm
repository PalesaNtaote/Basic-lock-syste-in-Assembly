;**********************************************
; EE3405 CLASS EXAM 2
; Door Access Security System
; Author: Palesa Ntaote
; Date: 30/04/2026
;
; PIN ASSIGNMENTS:
;   PORTD PD0-PD3 = Keypad ROW outputs
;   PORTD PD4-PD7 = Keypad COLUMN inputs
;   PORTB PB2     = Red LED  (pin 10)
;   PORTB PB3     = Green LED (pin 11)
;**********************************************

.include "m328pdef.inc"

.def temp    = r16
.def key     = r17
.def row     = r18
.def digit1  = r19
.def digit2  = r20
.def dlyA    = r21
.def dlyB    = r22
.def dlyC    = r23

.equ PASS_D1 = 2
.equ PASS_D2 = 7

;----------------------------------------------
; RESET VECTOR
;----------------------------------------------
.org 0x0000
    rjmp RESET

;==============================================
; INITIALIZATION
;==============================================
RESET:
    ldi temp, HIGH(RAMEND)
    out SPH, temp
    ldi temp, LOW(RAMEND)
    out SPL, temp

    ; PORTB: PB2 = Red LED, PB3 = Green LED
    ; Bug 2 fixed: DDR and PORT now both use PORTB consistently
    ldi temp, 0b00001100   ; PB2 and PB3 as outputs
    out DDRB, temp

    ; PORTD: PD0-PD3 outputs (rows), PD4-PD7 inputs (columns)
    ldi temp, 0b00001111
    out DDRD, temp

    ; Pull-ups on columns - initial setup
    ; Fixed: all bits HIGH so rows start inactive and pull-ups are ON
    ldi temp, 0b11111111
    out PORTD, temp

    ; Initial state: Red ON, Green OFF
    ; Bug 2 fixed: using PORTB consistently
    sbi PORTB, PB2         ; Red ON
    cbi PORTB, PB3         ; Green OFF

;==============================================
; MAIN LOOP
;==============================================
MAIN:

WAIT_D1:
    rcall SCAN_KEYPAD
    cpi key, 0x10          ; no key pressed?
    breq WAIT_D1
    cpi key, 0xFE          ; is it # ?
    breq WAIT_D1           ; ignore # as first digit

    push key               ; first digit onto stack
    rcall WAIT_RELEASE

WAIT_D2:
    rcall SCAN_KEYPAD
    cpi key, 0x10
    breq WAIT_D2
    cpi key, 0xFE
    breq WAIT_D2           ; ignore # as second digit

    push key               ; second digit onto stack
    rcall WAIT_RELEASE

WAIT_HASH:
    rcall SCAN_KEYPAD
    cpi key, 0x10
    breq WAIT_HASH
    cpi key, 0xFE          ; is it # ?
    brne WAIT_HASH         ; if not # keep waiting

    rcall WAIT_RELEASE

    ; Pop digits from stack (LIFO - last in first out)
    pop digit2             ; second digit entered
    pop digit1             ; first digit entered

    cpi digit1, PASS_D1    ; check first digit == 2
    brne WRONG_PASSWORD

    cpi digit2, PASS_D2    ; check second digit == 7
    brne WRONG_PASSWORD

    rjmp CORRECT_PASSWORD

;==============================================
; CORRECT PASSWORD
;==============================================
CORRECT_PASSWORD:
    ; Bug 2 fixed: all PORTB, no mixing
    cbi PORTB, PB2         ; Red OFF first
    sbi PORTB, PB3         ; Green ON

    rcall DELAY_3SEC       ; wait 3 seconds

    cbi PORTB, PB3         ; Green OFF
    sbi PORTB, PB2         ; Red back ON

    rjmp MAIN

;==============================================
; WRONG PASSWORD
;==============================================
WRONG_PASSWORD:
    ; Red LED already ON, nothing to change
    ; But make sure Green is OFF just in case
    cbi PORTB, PB3         ; make sure green is OFF
    sbi PORTB, PB2         ; make sure red stays ON

    rjmp MAIN

;==============================================
; SCAN_KEYPAD
;==============================================
SCAN_KEYPAD:
    ldi key, 0x10          ; no key default

    ; Bug 3 fixed: bits 4-7 kept HIGH to maintain pull-ups
    ldi row, 0
    ldi temp, 0b11111110   ; PD0 LOW, pull-ups maintained
    out PORTD, temp
    rcall READ_COL
    cpi key, 0x10
    brne SCAN_DONE

    ldi row, 1
    ldi temp, 0b11111101   ; PD1 LOW, pull-ups maintained
    out PORTD, temp
    rcall READ_COL
    cpi key, 0x10
    brne SCAN_DONE

    ldi row, 2
    ldi temp, 0b11111011   ; PD2 LOW, pull-ups maintained
    out PORTD, temp
    rcall READ_COL
    cpi key, 0x10
    brne SCAN_DONE

    ldi row, 3
    ldi temp, 0b11110111   ; PD3 LOW, pull-ups maintained
    out PORTD, temp
    rcall READ_COL

SCAN_DONE:
    ret

;==============================================
; READ_COL
;==============================================
READ_COL:
    in temp, PIND

    sbrs temp, 4
    rjmp C0
    sbrs temp, 5
    rjmp C1
    sbrs temp, 6
    rjmp C2
    sbrs temp, 7
    rjmp C3

    ret

C0:
    cpi row, 0
    breq K1
    cpi row, 1
    breq K4
    cpi row, 2
    breq K7
    cpi row, 3
    breq KSTAR
    ret

C1:
    cpi row, 0
    breq K2
    cpi row, 1
    breq K5
    cpi row, 2
    breq K8
    cpi row, 3
    breq K0
    ret

C2:
    cpi row, 0
    breq K3
    cpi row, 1
    breq K6
    cpi row, 2
    breq K9
    cpi row, 3
    breq KHASH
    ret

C3:
    ldi key, 0x10
    ret

K0: ldi key, 0
    ret
K1: ldi key, 1
    ret
K2: ldi key, 2
    ret
K3: ldi key, 3
    ret
K4: ldi key, 4
    ret
K5: ldi key, 5
    ret
K6: ldi key, 6
    ret
K7: ldi key, 7
    ret
K8: ldi key, 8
    ret
K9: ldi key, 9
    ret

KSTAR:
    ldi key, 0x10
    ret

KHASH:
    ldi key, 0xFE
    ret

;==============================================
; WAIT_RELEASE
; Bug 1 fixed: now compares against 0x10 not 0xFF
;==============================================
WAIT_RELEASE:
    rcall SCAN_KEYPAD
    cpi key, 0x10          ; no key pressed?
    brne WAIT_RELEASE      ; still pressed, keep waiting
    ret

;==============================================
; DELAY_3SEC
; Bug 4 fixed: label starts at column 0, no indent
;==============================================
DELAY_3SEC:
    ldi temp, 2

PASS_LOOP:
    push temp             ; save pass counter on stack
    ldi dlyC, 250         ; outer loop = 250

OUTER_3:
    ldi dlyB, 0           ; middle loop = 256 (counts 0-255)
MIDDLE_3:
    ldi dlyA, 0           ; inner loop = 256 (counts 0-255)
INNER_3:
    dec dlyA
    brne INNER_3          ; inner loop
    dec dlyB
    brne MIDDLE_3         ; middle loop
    dec dlyC
    brne OUTER_3          ; outer loop

    pop temp              ; restore pass counter
    dec temp
    brne PASS_LOOP        ; do it twice total

    ret