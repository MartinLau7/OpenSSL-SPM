#ifndef COPENSSL_PROBE_H
#define COPENSSL_PROBE_H

#ifdef __APPLE__
#include <OpenSSL/ssl.h>
#else
#include <openssl/ssl.h>
#endif

const char *cprobe_openssl_version(void);

#endif
