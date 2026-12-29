/* Written for Tahiti in place of the file that LAME's configure script generates. The other files are unchanged. */
#ifndef LAME_CONFIG_H
#define LAME_CONFIG_H

#pragma clang diagnostic ignored "-Weverything"

#define PACKAGE "lame"
#define VERSION "3.100"
#define LAME_LIBRARY_BUILD 1

#define STDC_HEADERS 1
#define HAVE_ERRNO_H 1
#define HAVE_FCNTL_H 1
#define HAVE_INTTYPES_H 1
#define HAVE_LIMITS_H 1
#define HAVE_STDINT_H 1
#define HAVE_STDLIB_H 1
#define HAVE_STRING_H 1
#define HAVE_STRINGS_H 1

#include <stdint.h>

typedef float ieee754_float32_t;
typedef double ieee754_float64_t;
typedef long double ieee854_float80_t;

#define USE_FAST_LOG 1
#define TAKEHIRO_IEEE754_HACK 1

#endif
