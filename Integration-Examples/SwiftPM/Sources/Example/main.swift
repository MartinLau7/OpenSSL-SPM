import OpenSSL

print(OPENSSL_VERSION_TEXT)
print("SSL_CTX_new available:", SSL_CTX_new(TLS_method()) != nil)
