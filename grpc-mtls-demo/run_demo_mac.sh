#!/bin/bash
# Mac-friendly wrapper for run_demo.sh
# This ensures GOPATH/bin is in PATH before running

set -e

echo "======================================"
echo "gRPC mTLS Demo - Mac Launcher"
echo "======================================"
echo ""

# Get and export GOPATH
GOPATH=$(go env GOPATH)
if [ -z "$GOPATH" ]; then
    GOPATH="$HOME/go"
fi

export GOPATH
export PATH="$GOPATH/bin:$PATH"

echo "✓ GOPATH set to: $GOPATH"
echo "✓ Added $GOPATH/bin to PATH"
echo ""

# Verify Go is working
if ! command -v go &> /dev/null; then
    echo "❌ Error: Go is not installed"
    exit 1
fi

echo "✓ Go version: $(go version)"
echo ""

# Check for protoc
if ! command -v protoc &> /dev/null; then
    echo "⚠️  protoc not found. Installing via Homebrew..."
    if command -v brew &> /dev/null; then
        brew install protobuf
    else
        echo "❌ Error: Homebrew not found. Install protoc manually:"
        echo "   brew install protobuf"
        exit 1
    fi
fi

echo "✓ protoc version: $(protoc --version)"
echo ""

# Install Go protoc plugins
echo "Installing/updating Go protoc plugins..."
echo "Using compatible versions for gRPC v1.68.1..."
go install google.golang.org/protobuf/cmd/protoc-gen-go@v1.35.2
go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@v1.5.1

# Verify plugins are installed
if [ -f "$GOPATH/bin/protoc-gen-go" ]; then
    echo "✓ protoc-gen-go installed at: $GOPATH/bin/protoc-gen-go"
else
    echo "❌ Error: protoc-gen-go installation failed"
    exit 1
fi

if [ -f "$GOPATH/bin/protoc-gen-go-grpc" ]; then
    echo "✓ protoc-gen-go-grpc installed at: $GOPATH/bin/protoc-gen-go-grpc"
else
    echo "❌ Error: protoc-gen-go-grpc installation failed"
    exit 1
fi

echo ""
echo "======================================"
echo "All prerequisites checked!"
echo "======================================"
echo ""
echo "Launching demo..."
echo ""

# Now run the actual demo script with PATH properly set
exec bash run_demo.sh
