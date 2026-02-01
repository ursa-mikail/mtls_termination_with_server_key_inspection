#!/bin/bash
# Generate protobuf code with proper PATH setup for Mac

set -e

echo "Generating protobuf code for Mac..."
echo ""

# Setup PATH
GOPATH=$(go env GOPATH)
export PATH="$GOPATH/bin:$PATH"

echo "GOPATH: $GOPATH"
echo "PATH includes: $GOPATH/bin"
echo ""

# Install plugins if needed
if [ ! -f "$GOPATH/bin/protoc-gen-go" ]; then
    echo "Installing protoc-gen-go v1.35.2..."
    go install google.golang.org/protobuf/cmd/protoc-gen-go@v1.35.2
fi

if [ ! -f "$GOPATH/bin/protoc-gen-go-grpc" ]; then
    echo "Installing protoc-gen-go-grpc v1.5.1..."
    go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@v1.5.1
fi

# Verify
echo "Using:"
echo "  protoc: $(which protoc)"
echo "  protoc-gen-go: $GOPATH/bin/protoc-gen-go"
echo "  protoc-gen-go-grpc: $GOPATH/bin/protoc-gen-go-grpc"
echo ""

# Generate
echo "Generating protobuf code..."
mkdir -p proto

protoc --go_out=. --go_opt=paths=source_relative \
       --go-grpc_out=. --go-grpc_opt=paths=source_relative \
       proto/demo.proto

echo ""
echo "✓ Protobuf code generated successfully!"
echo ""
echo "Generated files:"
ls -lh proto/*.pb.go 2>/dev/null || echo "  (checking...)"
ls -lh proto/ | grep ".pb.go" || echo "Files generated in proto/"
echo ""
echo "Now you can build and run the demo."
