#ifndef IOS_ERROR_H
#define IOS_ERROR_H
#include <stdio.h>
#include <stdbool.h>
#include <sys/signal.h>
int *ios_optind_ptr(void);
int *ios_opterr_ptr(void);
int *ios_optopt_ptr(void);
int *ios_optreset_ptr(void);
char **ios_optarg_ptr(void);
#define optind (*ios_optind_ptr())
#define opterr (*ios_opterr_ptr())
#define optopt (*ios_optopt_ptr())
#define optreset (*ios_optreset_ptr())
#define optarg (*ios_optarg_ptr())
extern __thread FILE* thread_stdin;
extern __thread FILE* thread_stdout;
extern __thread FILE* thread_stderr;
extern bool ios_sessionCancelRequested(void);
extern int ios_sessionCancelFD(void);
extern sig_t ios_signal(int signal, sig_t function);
#endif
