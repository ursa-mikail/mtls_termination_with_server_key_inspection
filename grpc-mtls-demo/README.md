# gRPC mTLS Forwarding Demo

This demo showcases **Application-Level Forwarding** where a gRPC proxy terminates mTLS connections, extracts client certificate information, and forwards it to the backend server as gRPC metadata.

## Architecture

```
┌─────────┐   gRPC+mTLS   ┌─────────┐   gRPC+TLS     ┌─────────┐
│ Client  │ ──────────────> │ Proxy   │ ──────────────> │ Server  │
└─────────┘                └─────────┘   (metadata)   └─────────┘
     │                           │                         │
     │ 1. gRPC call with mTLS    │                         │
     │    • TLS handshake with   │                         │
     │      client cert exchange │                         │
     │    • gRPC stream          │                         │
     │      establishment        │                         │
     ├──────────────────────────>│                         │
     │                           │                         │
     │ 2. Proxy intercepts call  │                         │
     │    and extracts:          │                         │
     │    • TLS peer certificate │                         │
     │    • Connection info      │                         │
     │                           │                         │
     │ 3. Create gRPC metadata   │                         │
     │    with cert info:        │                         │
     │    ┌──────────────────┐   │                         │
     │    │ x-client-cert:   │   │                         │
     │    │   <base64 PEM>   │   │                         │
     │    │ x-client-cert-sn:│   │                         │
     │    │   <serial>       │   │                         │
     │    │ x-client-pubkey: │   │                         │
     │    │   <sha256>       │   │                         │
     │    └──────────────────┘   │                         │
     │                           │                         │
     │ 4. Forward gRPC call with │                         │
     │    enriched metadata      │                         │
     │    (no mTLS to backend)   │                         │
     │                           └────────────────────────>│
     │                                                      │
     │                          5. Server inspects          │
     │                             gRPC metadata            │
     │                             for cert info            │
     │                                                      │
     │                          6. Extract public key       │
     │                             from forwarded           │
     │                             certificate              │
     │                             for auth decisions       │
     │                                                      │
     │                          7. gRPC response            │
     │                             flows back through       │
     │                             proxy                    │
     │<──────────────────────────────────────────────────────│
```

## Directory Structure

```
grpc-mtls-demo/
├── client/           # gRPC client with mTLS
│   └── main.go
├── proxy/            # mTLS termination proxy
│   └── main.go
├── server/           # Backend gRPC server
│   └── main.go
├── proto/            # Protocol buffer definitions
│   ├── demo.proto
│   ├── demo.pb.go        (generated)
│   └── demo_grpc.pb.go   (generated)
├── certs/            # TLS certificates (generated)
│   ├── ca.crt
│   ├── ca.key
│   ├── client.crt
│   ├── client.key
│   ├── proxy.crt
│   ├── proxy.key
│   ├── server.crt
│   └── server.key
├── logs/             # Runtime logs (generated)
│   ├── server.log
│   └── proxy.log
├── generate_certs.sh # Certificate generation script
├── run_demo.sh       # Main demo runner
├── go.mod
└── README.md
```

## How It Works

### 1. Client -> Proxy (mTLS)
- Client connects to proxy with **mutual TLS**
- Client presents its certificate during TLS handshake
- Proxy verifies client certificate against CA

### 2. Proxy Processing
- Proxy extracts client certificate from TLS connection
- Creates gRPC metadata containing:
  - Full certificate (base64-encoded PEM)
  - Serial number
  - Public key hash (SHA-256)
  - Subject DN
- Terminates the mTLS connection

### 3. Proxy -> Server (TLS + Metadata)
- Proxy forwards request to backend with regular TLS (no client cert)
- Client certificate information travels as **gRPC metadata headers**:
  ```
  x-client-cert: <base64-encoded PEM>
  x-client-cert-sn: <serial number>
  x-client-pubkey: <sha256 hash>
  x-client-subject: <subject DN>
  x-forwarded-by: grpc-proxy
  ```

### 4. Server Processing
- Server extracts metadata from gRPC context
- Decodes and parses the client certificate
- Performs authentication/authorization based on certificate
- Never needs to handle mTLS directly

## Benefits of This Approach

1. **Separation of Concerns**
   - Proxy handles TLS termination and certificate validation
   - Backend focuses on business logic

2. **Simplified Backend**
   - No mTLS configuration needed on backend
   - Certificate info available as simple metadata

3. **Flexibility**
   - Easy to add/remove certificate-based auth without changing backend
   - Can enrich metadata with additional information (rate limits, etc.)

4. **Scalability**
   - Backend can be scaled without certificate management
   - Centralized certificate handling at proxy layer

5. **Security**
   - Backend still gets full certificate for verification
   - Can implement custom validation logic
   - Backend-to-proxy connection still encrypted (TLS)

## Running the Demo

### Quick Start

```bash
chmod +x run_demo.sh
./run_demo.sh
```

This will:
1. Generate all required certificates
2. Install Go dependencies
3. Generate protobuf code
4. Build all components
5. Start server and proxy
6. Run the client demo
7. Display detailed logs

### Manual Steps

If you prefer to run components manually:

```bash
# Generate certificates
chmod +x generate_certs.sh
./generate_certs.sh

# Install dependencies
go mod tidy
go install google.golang.org/protobuf/cmd/protoc-gen-go@latest
go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@latest

# Generate protobuf code
protoc --go_out=. --go_opt=paths=source_relative \
       --go-grpc_out=. --go-grpc_opt=paths=source_relative \
       proto/demo.proto

# Build components
cd server && go build -o server main.go && cd ..
cd proxy && go build -o proxy main.go && cd ..
cd client && go build -o client main.go && cd ..

# Run components (in separate terminals)
cd server && ./server
cd proxy && ./proxy
cd client && ./client
```

## What You'll See

### Client Output
```
=== gRPC mTLS Forwarding Demo ===
Client -> Proxy (mTLS) -> Server (TLS + metadata)

--- Test 1: Unary RPC Call ---
Sending request: Hello from client with mTLS!
Response received:
  Client Subject: CN=client.demo,O=Demo,L=SF,ST=CA,C=US
  Client Serial: 123456789
  Client PubKey Hash: a1b2c3d4...
  Authenticated As: CN=client.demo, Valid until: 2026-01-31T...
  Server Message: Server received: Hello from client with mTLS!

--- Test 2: Bidirectional Stream ---
Stream sending: First message
Stream received: Echo: First message (from client: CN=client.demo...)
...
```

### Proxy Logs
```
Proxy listening on :50051 (mTLS enabled)
Forwarding to backend at localhost:50052 (TLS only, with metadata)
Proxy will terminate mTLS and forward certificate info as gRPC metadata

Proxy received GetClientInfo request
Extracted client certificate: CN=client.demo
Created metadata from certificate:
  Subject: CN=client.demo,O=Demo,L=SF,ST=CA,C=US
  Serial: 123456789
  PubKey Hash: a1b2c3d4...
Forwarding request to backend with certificate metadata
```

### Server Logs
```
Server listening on :50052 (TLS enabled, expecting metadata from proxy)
Server will extract client certificate info from gRPC metadata

Received GetClientInfo request: Hello from client with mTLS!
Client authenticated via proxy: CN=client.demo, Serial=123456789
```

## Key Code Sections

### Proxy: Extract Certificate from TLS Connection
```go
func extractClientCertFromPeer(ctx context.Context) (*x509.Certificate, error) {
    p, ok := peer.FromContext(ctx)
    if !ok {
        return nil, fmt.Errorf("no peer info")
    }
    
    tlsInfo, ok := p.AuthInfo.(credentials.TLSInfo)
    if !ok {
        return nil, fmt.Errorf("no TLS info")
    }
    
    if len(tlsInfo.State.PeerCertificates) == 0 {
        return nil, fmt.Errorf("no peer certificates")
    }
    
    return tlsInfo.State.PeerCertificates[0], nil
}
```

### Proxy: Create Metadata from Certificate
```go
func createMetadataFromCert(cert *x509.Certificate) metadata.MD {
    pemData := pem.EncodeToMemory(&pem.Block{
        Type:  "CERTIFICATE",
        Bytes: cert.Raw,
    })
    
    pubKeyBytes, _ := x509.MarshalPKIXPublicKey(cert.PublicKey)
    pubKeyHash := sha256.Sum256(pubKeyBytes)
    
    return metadata.Pairs(
        "x-client-cert", base64.StdEncoding.EncodeToString(pemData),
        "x-client-cert-sn", cert.SerialNumber.String(),
        "x-client-pubkey", fmt.Sprintf("%x", pubKeyHash),
    )
}
```

### Server: Extract Certificate from Metadata
```go
func extractClientCertFromMetadata(ctx context.Context) (*x509.Certificate, error) {
    md, ok := metadata.FromIncomingContext(ctx)
    if !ok {
        return nil, fmt.Errorf("no metadata found")
    }
    
    certData := md.Get("x-client-cert")
    if len(certData) == 0 {
        return nil, fmt.Errorf("no client certificate in metadata")
    }
    
    pemData, _ := base64.StdEncoding.DecodeString(certData[0])
    block, _ := pem.Decode(pemData)
    cert, _ := x509.ParseCertificate(block.Bytes)
    
    return cert, nil
}
```

## Security Considerations

### Production Deployment

1. **Certificate Validation**
   - Proxy should verify client certificates against trusted CA
   - Implement certificate revocation checking (CRL/OCSP)
   - Check certificate expiration

2. **Metadata Security**
   - Use authenticated encryption between proxy and backend
   - Implement metadata signing to prevent tampering
   - Consider using JWT tokens instead of raw certificates

3. **Network Security**
   - Deploy proxy and backend in trusted network
   - Use network policies to restrict backend access
   - Enable mutual TLS between proxy and backend

4. **Logging and Monitoring**
   - Log all certificate validations
   - Monitor for suspicious certificate usage
   - Alert on validation failures

## Use Cases

This pattern is ideal for:

1. **Microservices Architecture**
   - Edge proxy handles mTLS
   - Internal services use simpler auth

2. **Certificate-Based Authentication**
   - Client certificates for API authentication
   - Smart cards or hardware tokens

3. **Zero Trust Architecture**
   - Strong client authentication at edge
   - Additional authorization at backend

4. **Legacy System Integration**
   - Add mTLS to systems that don't support it
   - Gradual migration to certificate-based auth

## Requirements

- Go 1.21 or later
- protoc (Protocol Buffer Compiler)
- OpenSSL (for certificate generation)

## License

This is a demonstration project for educational purposes.
