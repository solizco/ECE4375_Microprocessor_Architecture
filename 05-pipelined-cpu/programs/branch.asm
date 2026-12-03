; /*
;
; Name: Nicholas Soliz
; Assignment: Final Project
;
; */
;
; branch.asm - test program, assemble with: crASM branch.asm branch.coe
; Control hazards: instructions behind a taken branch must not change
; registers, RAM or flags; a branch must not change the flags; and a store
; or branch in WB (no register write) must not be forwarded.
	ld	r0, #7			; r0 = 7 (r0 is a normal register)
	st	r2, $10			; a store writes no register (its dst field is r0)
	add	r14, r0, #0		; r14 = 7: when this ADD is in EX the store is in
					; WB with rd = r0, and must not be forwarded
	ld	r1, #1			; r1 = 1
	sub	r2, r1, #1		; r2 = 0, Z = 1
	bz	#t1			; taken
	add	r3, r1, #5		; flushed in ID: r3 stays 0 and Z stays 1
	st	r1, $30			; flushed in IF: RAM[0x30] must keep its old value
t1:
	bz	#t2			; taken only if the flushed ADD did not clear Z
	ld	r4, #$BAD
t2:
	ld	r5, #$22		; r5 = 0x22
	bnz	#bad			; not taken (Z = 1)
	bz	#t2b			; taken only if the BNZ left Z = 1
	ld	r15, #$BAD		; skipped (flushed)
t2b:
	add	r6, r5, #0		; r6 = 0x22, Z = 0
	bnz	#t3			; taken
	ld	r7, #$BAD
t3:
	ld	r8, #t4			; r8 = address of t4
	bra	r8			; register-mode branch, r8 written 1 back
	ld	r9, #$BAD
	ld	r9, #$BAD
t4:
	ld	r10, #$600D		; r10 = 0x600D
	ld	r11, $30		; r11 = RAM[0x30] (unchanged initial value)
	bra	#t5			; branch right after a branch target
	bra	#bad
t5:
	bra	#t6			; two taken branches back to back
t6:
	ld	r12, #$C0DE		; r12 = 0xC0DE
end:
	bra	#end
bad:
	ld	r13, #$BAD
	bra	#bad
