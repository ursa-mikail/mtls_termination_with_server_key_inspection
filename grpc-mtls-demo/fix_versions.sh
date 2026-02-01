#!/bin/bash
# Fix gRPC version compatibility issues

set -e

echo "======================================"
echo "Fixing gRPC Version Compatibility"
echo "======================================"
echo ""

# Setup PATH
GOPATH=$(go env GOPATH)
export PATH="$GOPATH/bin:$PATH"

echo "Step 1: Cleaning up old generated files..."
rm -f proto/*.pb.go
echo "✓ Removed old generated files"
echo ""

echo "Step 2: Installing compatible protoc plugin versions..."
echo "  - protoc-gen-go v1.35.2"
echo "  - protoc-gen-go-grpc v1.5.1"
go install google.golang.org/protobuf/cmd/protoc-gen-go@v1.35.2
go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@v1.5.1
echo "✓ Plugins installed"
echo ""

echo "Step 3: Updating Go dependencies..."
go mod tidy
echo "✓ Dependencies updated"
echo ""

echo "Step 4: Generating protobuf code with correct versions..."
protoc --go_out=. --go_opt=paths=source_relative \
       --go-grpc_out=. --go-grpc_opt=paths=source_relative \
       proto/demo.proto
echo "✓ Protobuf code generated"
echo ""

echo "Step 5: Verifying generated files..."
if [ -f "proto/demo.pb.go" ] && [ -f "proto/demo_grpc.pb.go" ]; then
    echo "✓ Generated files verified:"
    ls -lh proto/*.pb.go
else
    echo "❌ Error: Generated files not found"
    exit 1
fi

echo ""
echo "======================================"
echo "Version Compatibility Fixed!"
echo "======================================"
echo ""
echo "You can now build the project:"
echo "  cd server && go build && cd .."
echo "  cd proxy && go build && cd .."
echo "  cd client && go build && cd .."
echo ""
echo "Or run the full demo:"
echo "  ./run_demo_mac.sh"
echo ""
