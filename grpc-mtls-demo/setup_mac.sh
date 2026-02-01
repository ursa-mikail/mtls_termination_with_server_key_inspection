#!/bin/bash
# Mac Setup Script for gRPC mTLS Demo
# This script fixes PATH issues on macOS

set -e

echo "======================================"
echo "Mac Setup for gRPC mTLS Demo"
echo "======================================"
echo ""

# Get GOPATH
GOPATH=$(go env GOPATH)
if [ -z "$GOPATH" ]; then
    GOPATH="$HOME/go"
fi

echo "Your GOPATH is: $GOPATH"
echo "Go binaries will be installed to: $GOPATH/bin"
echo ""

# Check if GOPATH/bin is in PATH
if [[ ":$PATH:" != *":$GOPATH/bin:"* ]]; then
    echo "⚠️  $GOPATH/bin is NOT in your PATH"
    echo ""
    echo "To fix this, add the following line to your shell profile:"
    echo ""
    
    # Detect shell
    if [[ "$SHELL" == *"zsh"* ]]; then
        echo "  echo 'export PATH=\"\$GOPATH/bin:\$PATH\"' >> ~/.zshrc"
        echo "  source ~/.zshrc"
    elif [[ "$SHELL" == *"bash"* ]]; then
        echo "  echo 'export PATH=\"\$GOPATH/bin:\$PATH\"' >> ~/.bash_profile"
        echo "  source ~/.bash_profile"
    else
        echo "  export PATH=\"\$GOPATH/bin:\$PATH\""
    fi
    
    echo ""
    echo "For this session, I'll add it temporarily..."
    export PATH="$GOPATH/bin:$PATH"
    echo "✓ Temporarily added to PATH"
else
    echo "✓ $GOPATH/bin is already in your PATH"
fi

echo ""

# Check for Homebrew
if ! command -v brew &> /dev/null; then
    echo "⚠️  Homebrew is not installed"
    echo "Install it from: https://brew.sh"
    echo ""
fi

# Check for protoc
if ! command -v protoc &> /dev/null; then
    echo "⚠️  protoc is not installed"
    if command -v brew &> /dev/null; then
        echo "Installing protoc via Homebrew..."
        brew install protobuf
    else
        echo "Please install manually:"
        echo "  brew install protobuf"
        exit 1
    fi
else
    echo "✓ protoc is installed: $(protoc --version)"
fi

# Install Go protoc plugins
echo ""
echo "Installing Go protoc plugins..."
go install google.golang.org/protobuf/cmd/protoc-gen-go@v1.35.2
go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@v1.5.1

# Verify installations
echo ""
echo "Verifying installations..."
echo "  protoc: $(which protoc)"
echo "  protoc-gen-go: $(which protoc-gen-go)"
echo "  protoc-gen-go-grpc: $(which protoc-gen-go-grpc)"

echo ""
echo "======================================"
echo "Setup Complete!"
echo "======================================"
echo ""
echo "Now run the demo with:"
echo "  ./run_demo.sh"
echo ""
