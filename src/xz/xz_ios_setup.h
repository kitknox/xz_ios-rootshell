// xz_ios_setup.h — Central iOS adaptation header for xz tool
// Included from private.h on iOS, AFTER tuklib_exit.h so the macro overrides it.

#ifndef XZ_IOS_SETUP_H
#define XZ_IOS_SETUP_H

#include <setjmp.h>
#include "ios_error.h"

// Tool options belong to the invoking shell, not the host process.
extern char *ios_getenv(const char *name);
#define getenv ios_getenv

// Thread-local longjmp buffer for intercepting exit() calls
extern __thread jmp_buf xz_ios_exit_jmpbuf;
extern __thread int xz_ios_exit_status;

// Override tuklib_exit with longjmp back to xz_main()
#undef tuklib_exit
#define tuklib_exit(status, err_status, show_error) \
    do { xz_ios_exit_status = (status); longjmp(xz_ios_exit_jmpbuf, 1); } while(0)

// Redirect stdio to ios_system's per-thread streams
#undef stdin
#define stdin thread_stdin
#undef stdout
#define stdout thread_stdout
#undef stderr
#define stderr thread_stderr

// Redirect STDIN_FILENO/STDOUT_FILENO/STDERR_FILENO to the fds behind
// the thread-local FILE* streams.  ios_system sets up per-thread pipes
// whose fds differ from the process-wide 0/1/2.
#undef STDIN_FILENO
#define STDIN_FILENO  (fileno(thread_stdin))
#undef STDOUT_FILENO
#define STDOUT_FILENO (fileno(thread_stdout))
#undef STDERR_FILENO
#define STDERR_FILENO (fileno(thread_stderr))

// iOS reset function declarations (defined in each patched .c file)
extern void coder_ios_reset(void);
extern void args_ios_reset(void);
extern void signals_ios_reset(void);
extern void suffix_ios_reset(void);
extern void util_ios_reset(void);
extern void list_ios_reset(void);

// Closes the per-run abort pipe; a pthread cleanup handler
extern void io_ios_cleanup(void *arg);

#endif // XZ_IOS_SETUP_H
