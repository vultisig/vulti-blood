/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o162b65caef62bd381822c8d79f6d5e7ccae2a9ca3c6133d4c89ed03989ddf215.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(oc014d94c5693be26d0af7dc8aac74eefd328099fcec4806418478d2bcbbfd87d.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o3d8945322a3e2c9316448a5bf749b400b9e39adf07069a79c3533ddf5b447c35.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(ocd7c58db6677ee0722b76fcec6548a9441e61400cd50841814bb1348a41aa911.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o619a2b173aff2000828ed03ca0d5a0b96b5a100eef1866b68b1bee5310da059e.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o45ac3d54d897e2bb8d921062470be46d4459c0671e11ddcd88e264617694e726.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o115373d05254246b4f17e5a0659ce736d19e0923e2aa291de9c35de5317bf732.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(occ5b1d53016c626ec2c7ac8ee39587a9f4d7acdde580976d740991f0a57de9f7.o):	file format elf64-littleaarch64
Disassembly of section .text.blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30:
0000000000000000 <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30>:
       0:      	str	x29, [sp, #-0x10]!
       4:      	sub	sp, sp, #0x200
       8:      	movi	v0.2d, #0000000000000000
       c:      	add	x12, x2, x3, lsl #3
      10:      	mov	x10, xzr
      14:      	mov	x8, xzr
      18:      	mov	x13, sp
      1c:      	stp	q0, q0, [sp]
      20:      	stp	q0, q0, [sp, #0x20]
      24:      	stp	q0, q0, [sp, #0x40]
      28:      	stp	q0, q0, [sp, #0x60]
      2c:      	stp	q0, q0, [sp, #0x80]
      30:      	stp	q0, q0, [sp, #0xa0]
      34:      	stp	q0, q0, [sp, #0xc0]
      38:      	stp	q0, q0, [sp, #0xe0]
      3c:      	stp	q0, q0, [sp, #0x100]
      40:      	stp	q0, q0, [sp, #0x120]
      44:      	stp	q0, q0, [sp, #0x140]
      48:      	stp	q0, q0, [sp, #0x160]
      4c:      	stp	q0, q0, [sp, #0x180]
      50:      	stp	q0, q0, [sp, #0x1a0]
      54:      	stp	q0, q0, [sp, #0x1c0]
      58:      	stp	q0, q0, [sp, #0x1e0]
      5c:      	ldr	x11, [x12, x10]
      60:      	mov	x9, x8
      64:      	add	x10, x10, #0x20
      68:      	and	x16, x8, #0x1ff
      6c:      	cmp	x10, #0x220
      70:      	and	x14, x11, #0xf
      74:      	ubfx	x15, x11, #4, #4
      78:      	ubfx	x2, x11, #8, #4
      7c:      	sub	x8, x14, #0x9
      80:      	strb	w14, [x13, x16]
      84:      	add	x8, x9, x8, lsr #63
      88:      	sub	x17, x15, #0x9
      8c:      	sub	x16, x2, #0x9
      90:      	add	x14, x8, x17, lsr #63
      94:      	and	x8, x8, #0x1ff
      98:      	ubfx	x17, x11, #12, #4
      9c:      	strb	w15, [x13, x8]
      a0:      	add	x8, x14, x16, lsr #63
      a4:      	and	x14, x14, #0x1ff
      a8:      	sub	x15, x17, #0x9
      ac:      	ubfx	x16, x11, #16, #4
      b0:      	strb	w2, [x13, x14]
      b4:      	ubfx	x2, x11, #20, #4
      b8:      	add	x14, x8, x15, lsr #63
      bc:      	and	x8, x8, #0x1ff
      c0:      	sub	x15, x16, #0x9
      c4:      	strb	w17, [x13, x8]
      c8:      	ubfx	x17, x11, #24, #4
      cc:      	add	x8, x14, x15, lsr #63
      d0:      	and	x14, x14, #0x1ff
      d4:      	sub	x15, x2, #0x9
      d8:      	strb	w16, [x13, x14]
      dc:      	lsr	w16, w11, #28
      e0:      	add	x14, x8, x15, lsr #63
      e4:      	and	x8, x8, #0x1ff
      e8:      	sub	x15, x17, #0x9
      ec:      	strb	w2, [x13, x8]
      f0:      	ubfx	x2, x11, #32, #4
      f4:      	add	x8, x14, x15, lsr #63
      f8:      	and	x14, x14, #0x1ff
      fc:      	sub	x15, x16, #0x9
     100:      	strb	w17, [x13, x14]
     104:      	ubfx	x17, x11, #36, #4
     108:      	add	x14, x8, x15, lsr #63
     10c:      	and	x8, x8, #0x1ff
     110:      	sub	x15, x2, #0x9
     114:      	strb	w16, [x13, x8]
     118:      	ubfx	x16, x11, #40, #4
     11c:      	add	x8, x14, x15, lsr #63
     120:      	and	x14, x14, #0x1ff
     124:      	sub	x15, x17, #0x9
     128:      	strb	w2, [x13, x14]
     12c:      	ubfx	x2, x11, #44, #4
     130:      	add	x14, x8, x15, lsr #63
     134:      	and	x8, x8, #0x1ff
     138:      	sub	x15, x16, #0x9
     13c:      	strb	w17, [x13, x8]
     140:      	ubfx	x17, x11, #48, #4
     144:      	add	x8, x14, x15, lsr #63
     148:      	and	x14, x14, #0x1ff
     14c:      	sub	x15, x2, #0x9
     150:      	strb	w16, [x13, x14]
     154:      	ubfx	x16, x11, #52, #4
     158:      	add	x14, x8, x15, lsr #63
     15c:      	and	x8, x8, #0x1ff
     160:      	sub	x15, x17, #0x9
     164:      	strb	w2, [x13, x8]
     168:      	ubfx	x2, x11, #56, #4
     16c:      	add	x8, x14, x15, lsr #63
     170:      	and	x14, x14, #0x1ff
     174:      	sub	x15, x16, #0x9
     178:      	strb	w17, [x13, x14]
     17c:      	lsr	x17, x11, #60
     180:      	add	x14, x8, x15, lsr #63
     184:      	and	x8, x8, #0x1ff
     188:      	sub	x15, x2, #0x9
     18c:      	strb	w16, [x13, x8]
     190:      	add	x15, x14, x15, lsr #63
     194:      	and	x8, x14, #0x1ff
     198:      	strb	w2, [x13, x8]
     19c:      	sub	x8, x17, #0x9
     1a0:      	add	x8, x15, x8, lsr #63
     1a4:      	and	x14, x15, #0x1ff
     1a8:      	strb	w17, [x13, x14]
     1ac:      	b.ne	0x5c <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30+0x5c>
     1b0:      	cbz	x8, 0x34c <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30+0x34c>
     1b4:      	adrp	x10, 0x0 <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30>
     1b8:      	dup	v0.2d, x11
     1bc:      	fmov	d16, x11
     1c0:      	ldr	q1, [x10]
     1c4:      	adrp	x10, 0x0 <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30>
     1c8:      	adrp	x12, 0x0 <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30>
     1cc:      	ldr	q3, [x10]
     1d0:      	mov	w10, #0xf               // =15
     1d4:      	ldr	q2, [x12]
     1d8:      	dup	v5.2d, x10
     1dc:      	adrp	x10, 0x0 <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30>
     1e0:      	ushr	v16.2d, v16.2d, #0x3c
     1e4:      	ldr	q6, [x10]
     1e8:      	adrp	x10, 0x0 <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30>
     1ec:      	adrp	x12, 0x0 <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30>
     1f0:      	ushl	v1.2d, v0.2d, v1.2d
     1f4:      	ushl	v2.2d, v0.2d, v2.2d
     1f8:      	ldr	q7, [x10]
     1fc:      	and	v18.16b, v0.16b, v5.16b
     200:      	adrp	x10, 0x0 <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30>
     204:      	ushl	v3.2d, v0.2d, v3.2d
     208:      	ldr	q4, [x12]
     20c:      	ldr	q17, [x10]
     210:      	mov	x10, #-0x9              // =-9
     214:      	ushl	v6.2d, v0.2d, v6.2d
     218:      	ushl	v7.2d, v0.2d, v7.2d
     21c:      	and	v2.16b, v2.16b, v5.16b
     220:      	mov	v16.d[1], v18.d[1]
     224:      	ushl	v4.2d, v0.2d, v4.2d
     228:      	ushl	v0.2d, v0.2d, v17.2d
     22c:      	dup	v17.2d, x10
     230:      	and	v3.16b, v3.16b, v5.16b
     234:      	and	v1.16b, v1.16b, v5.16b
     238:      	and	v6.16b, v6.16b, v5.16b
     23c:      	and	v4.16b, v4.16b, v5.16b
     240:      	and	v0.16b, v0.16b, v5.16b
     244:      	and	v5.16b, v7.16b, v5.16b
     248:      	add	v2.2d, v2.2d, v17.2d
     24c:      	add	v7.2d, v16.2d, v17.2d
     250:      	add	v1.2d, v1.2d, v17.2d
     254:      	add	v3.2d, v3.2d, v17.2d
     258:      	add	v6.2d, v6.2d, v17.2d
     25c:      	add	v4.2d, v4.2d, v17.2d
     260:      	add	v5.2d, v5.2d, v17.2d
     264:      	add	v0.2d, v0.2d, v17.2d
     268:      	ushr	v2.2d, v2.2d, #0x3f
     26c:      	ushr	v7.2d, v7.2d, #0x3f
     270:      	ushr	v1.2d, v1.2d, #0x3f
     274:      	ushr	v3.2d, v3.2d, #0x3f
     278:      	usra	v2.2d, v0.2d, #0x3f
     27c:      	usra	v1.2d, v5.2d, #0x3f
     280:      	usra	v7.2d, v4.2d, #0x3f
     284:      	usra	v3.2d, v6.2d, #0x3f
     288:      	add	v0.2d, v1.2d, v2.2d
     28c:      	add	v1.2d, v7.2d, v3.2d
     290:      	add	v0.2d, v1.2d, v0.2d
     294:      	addp	d0, v0.2d
     298:      	fmov	x10, d0
     29c:      	add	x9, x10, x9
     2a0:      	eor	x10, x1, #0xff
     2a4:      	sub	x9, x9, #0x1
     2a8:      	cmp	x9, x10
     2ac:      	csel	x9, x9, x10, lo
     2b0:      	cmp	x9, #0xf
     2b4:      	b.hs	0x2c0 <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30+0x2c0>
     2b8:      	mov	x9, xzr
     2bc:      	b	0x310 <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30+0x310>
     2c0:      	movi	v0.4s, #0x4
     2c4:      	add	x10, x9, #0x1
     2c8:      	add	x11, x0, x1, lsl #2
     2cc:      	and	x9, x10, #0x1f0
     2d0:      	mov	x12, sp
     2d4:      	add	x1, x1, x9
     2d8:      	mov	x13, x9
     2dc:      	ldr	q1, [x12], #0x10
     2e0:      	subs	x13, x13, #0x10
     2e4:      	ushll2	v2.8h, v1.16b, #0x0
     2e8:      	ushll	v1.8h, v1.8b, #0x0
     2ec:      	usubw2	v3.4s, v0.4s, v2.8h
     2f0:      	usubw	v2.4s, v0.4s, v2.4h
     2f4:      	usubw2	v4.4s, v0.4s, v1.8h
     2f8:      	usubw	v1.4s, v0.4s, v1.4h
     2fc:      	stp	q2, q3, [x11, #0x20]
     300:      	stp	q1, q4, [x11], #0x40
     304:      	b.ne	0x2dc <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30+0x2dc>
     308:      	cmp	x10, x9
     30c:      	b.eq	0x34c <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30+0x34c>
     310:      	mov	x10, sp
     314:      	mov	w11, #0x4               // =4
     318:      	mov	x12, x1
     31c:      	add	x10, x10, x9
     320:      	add	x9, x9, #0x1
     324:      	ldrb	w13, [x10], #0x1
     328:      	cmp	x9, x8
     32c:      	add	x1, x12, #0x1
     330:      	sub	w13, w11, w13
     334:      	str	w13, [x0, x12, lsl #2]
     338:      	b.hs	0x34c <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30+0x34c>
     33c:      	cmp	x12, #0xff
     340:      	add	x9, x9, #0x1
     344:      	mov	x12, x1
     348:      	b.lo	0x324 <blood$mldsa_mldsa.eta_block$f41b4c56b093fe9ff5fb329db1ad5a30+0x324>
     34c:      	movi	v0.2d, #0000000000000000
     350:      	mov	x8, sp
     354:      	mov	x0, x1
     358:      	str	q0, [sp, #0x1f0]
     35c:      	str	q0, [sp, #0x1e0]
     360:      	str	q0, [sp, #0x1d0]
     364:      	str	q0, [sp, #0x1c0]
     368:      	str	q0, [sp, #0x1b0]
     36c:      	str	q0, [sp, #0x1a0]
     370:      	str	q0, [sp, #0x190]
     374:      	str	q0, [sp, #0x180]
     378:      	str	q0, [sp, #0x170]
     37c:      	str	q0, [sp, #0x160]
     380:      	str	q0, [sp, #0x150]
     384:      	str	q0, [sp, #0x140]
     388:      	str	q0, [sp, #0x130]
     38c:      	str	q0, [sp, #0x120]
     390:      	str	q0, [sp, #0x110]
     394:      	str	q0, [sp, #0x100]
     398:      	str	q0, [sp, #0xf0]
     39c:      	str	q0, [sp, #0xe0]
     3a0:      	str	q0, [sp, #0xd0]
     3a4:      	str	q0, [sp, #0xc0]
     3a8:      	str	q0, [sp, #0xb0]
     3ac:      	str	q0, [sp, #0xa0]
     3b0:      	str	q0, [sp, #0x90]
     3b4:      	str	q0, [sp, #0x80]
     3b8:      	str	q0, [sp, #0x70]
     3bc:      	str	q0, [sp, #0x60]
     3c0:      	str	q0, [sp, #0x50]
     3c4:      	str	q0, [sp, #0x40]
     3c8:      	str	q0, [sp, #0x30]
     3cc:      	str	q0, [sp, #0x20]
     3d0:      	str	q0, [sp, #0x10]
     3d4:      	str	q0, [sp]
     3d8:      	add	sp, sp, #0x200
     3dc:      	ldr	x29, [sp], #0x10
     3e0:      	ret
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o884ed2299da6482de831bc45ece7e5ba5c7da80ea04badee1bb9291bc2fd66b5.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(oa984f0c26a0ab15a96bfb38f49511ec9e59a726ac0d0d1572355c0ba592e9451.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o8683b471130a5576d6a9ea5c0fe09bc77a2b8ff7f9666e435c61109218714b13.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(ob67a4efdc93024d680d664029d6b3b809c3bf3592d3c77f8444ba7aaa794413b.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o42ae0f7b6fc25892bb42fd50e4d354a10db51c4c360b1b54f7a1aa0b246a5c4f.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o120b95108d5a39e6f9d1529ec0e52bd5c7c17b2d82d0c98ad5834aab043bf026.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(oc27aef9c188d6cd6a2e83cb55d931a108272624e00b99424478ea1ff9ecb9de3.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(of4ccfbe94671e8a773525141731d6d333b90ea0c0a4dd1f2f0c4e28e04d088fa.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o765cb16c557b8c50db4a440fd6dcb5d343fddc19c52876691857e41436c342f0.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o3935ff8e2392860f56f91d4581abb8f75af276b3068b2d814c048443e76a7a2d.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(oa09b62abc1cf0cb0db81b0a1108348dfc541a122d5f4b0c6811c47c227659829.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o42cc2a427ca03757950d65c3db9deadc99b0b099cef0ad736df8b5e75c85e3d6.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o3ce954eae38d53d014aaa9220b6843ed4a527552b661a0bc23b5cf45d8ad853c.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(oe55637cf2eea1b3ed3b453232fdb6abc0d402da89781ec6b2c86c36a5a5d69e9.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(oad2edf5bef623457f89d89c5944a4f9fa5c77af6acaf497650d956853802a91c.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o6aac1b757d80e6c4891f0429c624a21b84e5fe4a6d360e9ef39623c294892610.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(oe09eb2e110f4c3c04fd8a212632ac2ff4b44ddc7c0e70a380845b1ad2b3c9bfc.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(oe33338f4fa46302d7d3030ee71eae64c9d4fcb6d5cd80aad993cbdc3b83f2eb1.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o5443de53268170125e8f120aa907c2a64906c2542f5e52105827f05bf95fa284.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(oe86e65083c6a60ccb5375aba731d3279a694a1d44727190d14fb5bedb9fa0e38.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(oea2ce12f1ca406fc56ce867aee571269d0201552efeb8a8ad87c46518b693de4.o):	file format elf64-littleaarch64
/tmp/claude-0/s/534659993729/scratchpad/nt/mldsa/ndk/l.a(o3082788f02c47f7f50619e2929d7b44221b4f72fcf77cc4a6111eb8f084b32de.o):	file format elf64-littleaarch64
