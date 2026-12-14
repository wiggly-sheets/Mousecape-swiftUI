#import "MCLogger.h"
// Release builds define MCLoggerWrite as a no-op macro; the definition
// below must not be macro-expanded.
#undef MCLoggerWrite
#include <stdarg.h>
#include <stdio.h>

// Variadic C entry point (Swift @_cdecl cannot be variadic). Formats with
// vsnprintf and hands the string to the Swift logger. Truncates at 4096
// bytes, unlike the old vfprintf streaming version; logging only.
extern void MCMousecapeLogCString(const char *message);

void MCLoggerWrite(const char *format, ...) {
    char buffer[4096];
    va_list args;
    va_start(args, format);
    vsnprintf(buffer, sizeof(buffer), format, args);
    va_end(args);
    MCMousecapeLogCString(buffer);
}
