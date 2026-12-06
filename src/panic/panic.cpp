/**
 * @file panic.cpp
 * @brief Fatal-error reporting. See panic.h for the output format.
 *
 * @author Claude Sonnet 5.5
 * @co-author Kehinde Adeoso
 * SPDX-License-Identifier: MIT
 */

#include "panic.h"

#include "uart.h"

namespace {

/** Print @p val as `0x` plus exactly 16 uppercase hex digits. */
void put_hex64(uint64_t val) {
	uart_puts("0x");
	for (int shift = 60; shift >= 0; shift -= 4) {
		uart_putc("0123456789ABCDEF"[(val >> shift) & 0xF]);
	}
}

/** Print one `name=0x...` line. */
void put_field(const char* name, uint64_t val) {
	uart_puts(name);
	uart_putc('=');
	put_hex64(val);
	uart_puts("\r\n");
}

/** Print one `name=text` line. */
void put_text(const char* name, const char* text) {
	uart_puts(name);
	uart_putc('=');
	uart_puts(text);
	uart_puts("\r\n");
}

/** Mask all interrupts and start the block on a fresh line. */
void begin_block(const char* kind) {
	asm volatile("msr DAIFSet, #0xf" ::: "memory");
	uart_puts("\r\n");
#ifdef TEST_MODE
	uart_puts("[PANIC BEGIN]\r\n");
#else
	uart_puts("PANIC\r\n");
#endif
	put_text("kind", kind);
}

[[noreturn]] void end_block() {
#ifdef TEST_MODE
	uart_puts("[PANIC END]\r\n");
#endif
	for (;;) asm volatile("wfe");
}

}  // namespace

[[noreturn]] void panic_exception(const char* msg, uint64_t esr, uint64_t far, uint64_t elr) {
	begin_block("exception");
	put_text("msg", msg);
	put_field("ESR", esr);
	put_field("FAR", far);
	put_field("ELR", elr);
	end_block();
}

[[noreturn]] void panic_software(const char* msg, uint64_t caller) {
	begin_block("software");
	put_text("msg", msg);
	put_field("CALLER", caller);
	end_block();
}
