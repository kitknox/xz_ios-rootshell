// config.h for xz_ios — iOS/Darwin feature definitions
// This replaces the autotools-generated config.h

#ifndef XZ_IOS_CONFIG_H
#define XZ_IOS_CONFIG_H

// Standard C headers available on iOS/Darwin
#define HAVE_INTTYPES_H 1
#define HAVE_STDINT_H 1
#define HAVE_STDBOOL_H 1
#define HAVE_STRING_H 1
#define HAVE_STRINGS_H 1
#define HAVE_MEMORY_H 1
#define HAVE_STDLIB_H 1
#define HAVE_UNISTD_H 1
#define HAVE_FCNTL_H 1
#define HAVE_SYS_TIME_H 1

// POSIX features available on iOS/Darwin
#define HAVE_CLOCK_GETTIME 1
#define HAVE_CLOCK_MONOTONIC 1
#define HAVE_FUTIMENS 1
#define HAVE_GETRLIMIT 1
#define HAVE_OPTRESET 1
#define HAVE_STRUCT_STAT_ST_ATIMESPEC_TV_NSEC 1

// Threading
#define MYTHREAD_POSIX 1
#define MYTHREAD_ENABLED 1

// xz encoder/decoder support
#define HAVE_ENCODERS 1
#define HAVE_DECODERS 1
#define HAVE_ENCODER_LZMA1 1
#define HAVE_DECODER_LZMA1 1
#define HAVE_ENCODER_LZMA2 1
#define HAVE_DECODER_LZMA2 1
#define HAVE_ENCODER_DELTA 1
#define HAVE_DECODER_DELTA 1
#define HAVE_LZIP_DECODER 1

// Memory
#define ASSUME_RAM 128

// Sizes
#define SIZEOF_SIZE_T 8

// tuklib features
#define TUKLIB_CPUCORES_SYSCTL 1
#define TUKLIB_PHYSMEM_SYSCTL 1

// Symbol visibility
#define TUKLIB_SYMBOL_PREFIX lzma_

#endif // XZ_IOS_CONFIG_H
