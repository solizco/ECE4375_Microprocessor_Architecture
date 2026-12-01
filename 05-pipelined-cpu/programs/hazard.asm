; /*
;
; Name: Nicholas Soliz
; Assignment: Final Project
;
; */
;
; hazard.asm - test program, assemble with: crASM hazard.asm hazard.coe
; Data hazards: every distance between a write and a later read.
	ld	r1, #5			; r1 = 5
	add	r2, r1, #1		; r2 = 6     r1 written 1 instruction back
	add	r3, r1, r2		; r3 = 11    r1 2 back, r2 1 back
	add	r4, r1, r3		; r4 = 16    r1 3 back, r3 1 back
	st	r4, $20			; RAM[0x20] = 16   store data 1 back
	ld	r5, $20			; r5 = 16    load right after the store
	add	r6, r5, r5		; r6 = 32    load result used 1 back
	sub	r7, r6, r5		; r7 = 16    r6 1 back, r5 2 back
	ld	r8, $20			; r8 = 16
	st	r8, $21			; RAM[0x21] = 16   store a load result 1 back
	ld	r9, $21			; r9 = 16
	add	r9, r9, r9		; r9 = 32    same register read and written
	add	r9, r9, r9		; r9 = 64
	add	r9, r9, r9		; r9 = 128
	ld	r10, r9			; r10 = 128  LD register 1 back
	sl	r11, r10, r1		; r11 = 4096 shift amount from a register
	add	r12, r1, #1		; r12 = 6
	add	r12, r1, #2		; r12 = 7    two writes to r12 in a row
	add	r13, r12, #0		; r13 = 7    must get the NEWER r12
	not	r14, r13		; r14 = 0xFFFFFFF8
	xor	r15, r14, r14		; r15 = 0, Z = 1
	bz	#ok			; taken
	ld	r16, #$BAD
ok:
	ld	r16, #1			; r16 = 1
	st	r6, $50			; RAM[0x50] = 32   address above 63 (7-bit RAM address)
	ld	r17, $10		; r17 = RAM[0x10], must NOT be 32
	ld	r18, $50		; r18 = 32
	ld	r19, $C5		; address 0xC5 wraps to 0xC5 % 128 = 0x45
end:
	bra	#end
