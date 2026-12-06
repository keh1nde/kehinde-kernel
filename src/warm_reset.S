// @file warm_reset.S
// @brief Puts the CPU in a known quiet state at the start of boot.
//
// A warm restart (e.g. a debugger reloading the image and jumping to 0x80000
// without a power cycle) leaves the previous run's MMU, caches, TLB entries
// and timer live. `warm_reset_state` clears them so the kernel boots as it
// would from a cold start. It uses no stack and clobbers x0-x13.
//
// On a cold boot it is harmless: the data-cache invalidate runs only if
// SCTLR_EL1.C was already set, so cache lines the firmware may hold are
// never discarded. GIC state is board specific and is not touched here.
//
// References:
//   - Arm Architecture Reference Manual for A-profile, D8 (caches), D5 (TLB)
//   - Arm Cortex-A Series Programmer's Guide for ARMv8-A, cache maintenance
//     by set/way
//
// @author Claude Sonnet 5.5
// @co-author Kehinde Adeoso
// SPDX-License-Identifier: MIT

.section ".text"

.global warm_reset_state

warm_reset_state:
    // Nothing may interrupt the reset sequence. D, A, I, F all masked.
    msr     DAIFSet, #0xf

    // Remember the incoming SCTLR_EL1, then turn the MMU (M, bit 0), the
    // data cache (C, bit 2) and the instruction cache (I, bit 12) off.
    mrs     x12, SCTLR_EL1
    mov     x1, #0x1005
    bic     x1, x12, x1
    msr     SCTLR_EL1, x1
    isb

    // Drop every instruction-cache line and every stage-1 EL1 TLB entry.
    ic      iallu
    dsb     nsh
    tlbi    vmalle1
    dsb     nsh
    isb

    // Invalidate the data cache by set/way, but only if it was enabled when
    // we arrived. Invalidate (not clean) on purpose: the old run's dirty
    // lines must not be written back over the image just loaded.
    tbz     x12, #2, .Lwr_dcache_done

    mrs     x0, CLIDR_EL1
    and     x3, x0, #0x7000000          // LoC field
    lsr     x3, x3, #23                 // x3 = LoC * 2
    cbz     x3, .Lwr_dcache_finish
    mov     x10, #0                     // x10 = cache level * 2

.Lwr_level_loop:
    add     x2, x10, x10, lsr #1        // x2 = level * 3
    lsr     x1, x0, x2
    and     x1, x1, #7                  // cache type for this level
    cmp     x1, #2
    b.lt    .Lwr_next_level             // no data or unified cache here

    msr     CSSELR_EL1, x10             // select this level's data cache
    isb
    mrs     x1, CCSIDR_EL1
    and     x2, x1, #7
    add     x2, x2, #4                  // x2 = log2(line size in bytes)

    // CCSIDR_EL1 has two layouts, chosen by ID_AA64MMFR2_EL1.CCIDX.
    mrs     x13, S3_0_C0_C7_2           // ID_AA64MMFR2_EL1
    ubfx    x13, x13, #20, #4
    cbnz    x13, .Lwr_ccidx

    mov     x4, #0x3ff
    and     x4, x4, x1, lsr #3          // x4 = max way number
    mov     x7, #0x7fff
    and     x7, x7, x1, lsr #13         // x7 = max set number
    b       .Lwr_geometry_done

.Lwr_ccidx:
    ubfx    x4, x1, #3, #21             // x4 = max way number
    ubfx    x7, x1, #32, #24            // x7 = max set number

.Lwr_geometry_done:
    clz     w5, w4                      // way field position in the operand

.Lwr_set_loop:
    mov     x9, x4                      // x9 = way counter

.Lwr_way_loop:
    lsl     x6, x9, x5
    orr     x11, x10, x6                // level | way
    lsl     x6, x7, x2
    orr     x11, x11, x6                // | set
    dc      isw, x11
    subs    x9, x9, #1
    b.ge    .Lwr_way_loop
    subs    x7, x7, #1
    b.ge    .Lwr_set_loop

.Lwr_next_level:
    add     x10, x10, #2
    cmp     x3, x10
    b.gt    .Lwr_level_loop

.Lwr_dcache_finish:
    msr     CSSELR_EL1, xzr
    dsb     sy
    isb

.Lwr_dcache_done:
    // Stop the physical timer so a tick left running by the previous run
    // cannot fire once IRQs are unmasked in el1_entry.
    msr     CNTP_CTL_EL0, xzr
    isb

    ret
