/* Arty port: UART printf (%d %c %s) and the SoC cycle counter. */
#include "dhry.h"
#include <stdarg.h>
#define REG(a) (*(volatile uint32_t *)(a))
static void put(char c){ while (REG(0x10000004) & 1) {} REG(0x10000000) = (uint8_t)c; }
static void putu(uint32_t v){ char b[12]; int n=0; do { b[n++]='0'+v%10; v/=10; } while (v); while (n) put(b[--n]); }
int dhr_printf(const char *f, ...){
    va_list a; va_start(a, f);
    for (; *f; f++) {
        if (*f != '%') { if (*f == '\n') put('\r'); put(*f); continue; }
        switch (*++f) {
        case 'd': { int v = va_arg(a, int); if (v < 0) { put('-'); v = -v; } putu(v); } break;
        case 'c': put((char)va_arg(a, int)); break;
        case 's': { const char *s = va_arg(a, const char *); while (*s) put(*s++); } break;
        }
    }
    va_end(a); return 0;
}
uint32_t read_mtime(void){ return REG(0x20000008); }
