#include "COpenSSLProbe.h"

const char *cprobe_openssl_version(void) {
    return OPENSSL_VERSION_TEXT;
}
