; /*
;
; Name: Nicholas Soliz
; Assignment: Final Project
;
; */
;
; main.asm - test program, assemble with: crASM main.asm main.coe
; Default ROM program: every instruction and addressing mode,
; back-to-back dependencies, a loop and all three branches.
start:
	ld	r1, #$0000000A		; r1 = 10            LD immediate
	ld	r2, #3			; r2 = 3
	add	r3, r1, r2		; r3 = 13            r2 1 back, r1 2 back
	add	r4, r3, #$FF		; r4 = 0x10C         ADD immediate
	sub	r5, r4, r1		; r5 = 0x102         SUB register
	sub	r6, r5, #2		; r6 = 0x100         SUB immediate
	and	r7, r6, r4		; r7 = 0x100         AND register
	and	r8, r4, #$0F		; r8 = 0xC           AND immediate
	or	r9, r8, r1		; r9 = 0xE           OR register
	or	r10, r9, #$F0		; r10 = 0xFE         OR immediate
	xor	r11, r10, r9		; r11 = 0xF0         XOR register
	xor	r12, r11, #$FF		; r12 = 0x0F         XOR immediate
	not	r13, r12		; r13 = 0xFFFFFFF0   NOT register
	sl	r14, r1, #4		; r14 = 0xA0         SL immediate
	sl	r15, r1, r2		; r15 = 0x50         SL register
	sr	r16, r14, #2		; r16 = 0x28         SR immediate
	sr	r17, r14, r2		; r17 = 0x14         SR register
	st	r16, $10		; RAM[0x10] = 0x28   ST direct
	ld	r18, $10		; r18 = 0x28         LD direct (right after ST)
	add	r19, r18, r18		; r19 = 0x50         uses load result 1 back
	ld	r20, r19		; r20 = 0x50         LD register
	ld	r21, #5			; loop counter
	ld	r22, #0			; sum
loop:
	add	r22, r22, r21		; sum = 5+4+3+2+1
	sub	r21, r21, #1		; Z = 1 when the counter reaches 0
	bnz	#loop			; taken 4 times, then falls through
	st	r22, $11		; RAM[0x11] = 15
	sub	r23, r22, #15		; r23 = 0, Z = 1
	ld	r24, #$1234		; LD does not change Z
	bz	#skip1			; taken (Z = 1)
	ld	r25, #$BAD		; skipped (flushed)
skip1:
	ld	r25, #$600D		; r25 = 0x600D
	add	r26, r1, #0		; r26 = 10, Z = 0
	bz	#bad			; not taken
	bra	#skip2			; always taken
	ld	r27, #$BAD		; skipped (flushed)
	ld	r27, #$BAD		; skipped (flushed)
skip2:
	ld	r28, #done		; r28 = address of done
	bra	r28			; register-mode branch
	ld	r29, #$BAD		; skipped (flushed)
done:
	ld	r29, #$D0E		; r29 = 0xD0E
	add	r0, r29, #1		; r0 is a normal register: r0 = 0xD0F
end:
	bra	#end			; stay here
bad:
	ld	r30, #$BAD		; only reached if a branch is wrong
	bra	#bad
