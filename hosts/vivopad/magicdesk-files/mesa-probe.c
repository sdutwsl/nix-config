#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
/* Resolve only stable C symbols from the target runtime. Linking the probe
 * against the host libc would reject glibc runtimes when built on musl. */
__attribute__((constructor)) static void probe(void) {
    char *paths = getenv("MD_MESA_PROBE_LIBRARIES");
    if (!paths || !*paths) _exit(2);
    while (*paths) {
        char *end = strchr(paths, '\n');
        if (end) *end = 0;
        void *library = dlopen(paths, RTLD_NOW | RTLD_LOCAL);
        if (!library) { dprintf(2, "%s: %s\n", paths, dlerror()); _exit(1); }
        dlclose(library);
        if (!end) break;
        paths = end + 1;
    }
    static const char ok[] = "MD_MESA_PROBE_OK\n";
    if (write(1, ok, sizeof(ok) - 1) != sizeof(ok) - 1) _exit(2);
    _exit(0);
}
