#!/bin/bash

set -e

CERTS_DIR="certs"
DAYS_VALID=365

echo "Generating certificates for gRPC mTLS demo..."

# Create certs directory
mkdir -p $CERTS_DIR
cd $CERTS_DIR

# 1. Generate CA (Certificate Authority)
echo "1. Generating CA..."
openssl genrsa -out ca.key 2048
openssl req -new -x509 -days $DAYS_VALID -key ca.key -out ca.crt \
  -subj "/C=US/ST=CA/L=SF/O=Demo/CN=Demo CA"

# 2. Generate Server certificate with SAN
echo "2. Generating Server certificate..."
openssl genrsa -out server.key 2048
openssl req -new -key server.key -out server.csr \
  -subj "/C=US/ST=CA/L=SF/O=Demo/CN=localhost"

# Create server extensions file with SAN
cat > server_ext.cnf << EOF
subjectAltName = DNS:localhost,DNS:*.localhost,IP:127.0.0.1
EOF

openssl x509 -req -days $DAYS_VALID -in server.csr \
  -CA ca.crt -CAkey ca.key -CAcreateserial -out server.crt \
  -extfile server_ext.cnf

# 3. Generate Proxy certificate with SAN
echo "3. Generating Proxy certificate..."
openssl genrsa -out proxy.key 2048
openssl req -new -key proxy.key -out proxy.csr \
  -subj "/C=US/ST=CA/L=SF/O=Demo/CN=proxy.local"

# Create proxy extensions file with SAN
cat > proxy_ext.cnf << EOF
subjectAltName = DNS:proxy.local,DNS:localhost,IP:127.0.0.1
EOF

openssl x509 -req -days $DAYS_VALID -in proxy.csr \
  -CA ca.crt -CAkey ca.key -CAcreateserial -out proxy.crt \
  -extfile proxy_ext.cnf

# 4. Generate Client certificate with SAN
echo "4. Generating Client certificate..."
openssl genrsa -out client.key 2048
openssl req -new -key client.key -out client.csr \
  -subj "/C=US/ST=CA/L=SF/O=Demo/CN=client.demo/emailAddress=client@example.com"

# Create client extensions file with SAN
cat > client_ext.cnf << EOF
subjectAltName = DNS:client.demo,email:client@example.com
EOF

openssl x509 -req -days $DAYS_VALID -in client.csr \
  -CA ca.crt -CAkey ca.key -CAcreateserial -out client.crt \
  -extfile client_ext.cnf

# Clean up CSR and extension files
rm -f *.csr *.cnf

cd ..

echo "Certificates generated successfully in $CERTS_DIR/"
ls -lh $CERTS_DIR/

echo ""
echo "Certificate details:"
echo "===================="
echo "CA Certificate:"
openssl x509 -in $CERTS_DIR/ca.crt -noout -subject -issuer
echo ""
echo "Server Certificate:"
openssl x509 -in $CERTS_DIR/server.crt -noout -subject -issuer -serial -ext subjectAltName
echo ""
echo "Proxy Certificate:"
openssl x509 -in $CERTS_DIR/proxy.crt -noout -subject -issuer -serial -ext subjectAltName
echo ""
echo "Client Certificate:"
openssl x509 -in $CERTS_DIR/client.crt -noout -subject -issuer -serial -ext subjectAltName
