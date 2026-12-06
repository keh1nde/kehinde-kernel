/**
 * @file panic.h
 * @brief Fatal-error reporting in a fixed, machine-parsable format.
 *
 * Part of kehinde-kernel: a bare-metal AArch64 operating system for the
 * Raspberry Pi 3 Model B (Cortex-A53) and Pi 5 (Cortex-A76).
 *
 * Every fatal path prints `key=value` lines over UART with registers as
 * fixed-width 16-digit hex, then halts. Built with `TEST_MODE=1`, the block
 * is wrapped in `[PANIC BEGIN]` / `[PANIC END]` so a test harness can find it.
 *
 *     [PANIC BEGIN]
 *     kind=exception
 *     msg=Data Abort from the same EL
 *     ESR=0x0000000096000004
 *     FAR=0x0A00000100000000
 *     ELR=0x0000000000080F10
 *     [PANIC END]
 *
 * References:
 *   - Arm Architecture Reference Manual for A-profile, ESR_EL1, FAR_EL1 and
 *     ELR_EL1 register descriptions
 *
 * @author Kehinde Adeoso
 * SPDX-License-Identifier: MIT
 */

#pragma once

#include <stdint.h>

/**
 * @brief Report a synchronous exception (`kind=exception`) and halt.
 *
 * Masks interrupts, prints @p msg and the three registers, then spins in a
 * `wfe` loop. Does not return.
 *
 * @param msg Short description of the exception class.
 * @param esr ESR_EL1, snapshotted by the caller before any other work.
 * @param far FAR_EL1, snapshotted by the caller.
 * @param elr ELR_EL1, the address of the faulting instruction.
 */
[[noreturn]] void panic_exception(const char* msg, uint64_t esr, uint64_t far, uint64_t elr);

/**
 * @brief Report a software-detected fatal error (`kind=software`) and halt.
 *
 * There is no exception syndrome, so the block carries `CALLER` (the address
 * the failing function will return to) in place of ESR, FAR and ELR.
 *
 * @param msg    Description of the failure.
 * @param caller Return address of the function that called `panic`.
 */
[[noreturn]] void panic_software(const char* msg, uint64_t caller);
