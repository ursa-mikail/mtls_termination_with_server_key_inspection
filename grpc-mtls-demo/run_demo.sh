#!/bin/bash

set -e

echo "======================================"
echo "gRPC mTLS Forwarding Demo"
echo "======================================"
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Check if running from correct directory
if [ ! -f "run_demo.sh" ]; then
    echo -e "${RED}Error: Please run this script from the grpc-mtls-demo directory${NC}"
    exit 1
fi

# Step 1: Generate certificates
echo -e "${YELLOW}Step 1: Generating certificates...${NC}"
chmod +x generate_certs.sh
./generate_certs.sh
echo ""

# Step 2: Install dependencies
echo -e "${YELLOW}Step 2: Installing Go dependencies...${NC}"
go mod tidy
echo ""

# Step 3: Install protoc plugins and add to PATH
echo -e "${YELLOW}Step 3: Installing protoc plugins...${NC}"

# Get GOPATH
GOPATH=$(go env GOPATH)
if [ -z "$GOPATH" ]; then
    GOPATH="$HOME/go"
fi

echo "GOPATH is: $GOPATH"

# Install the plugins
go install google.golang.org/protobuf/cmd/protoc-gen-go@v1.35.2
go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@v1.5.1

# Add GOPATH/bin to PATH for this session
export PATH="$GOPATH/bin:$PATH"

echo "Added $GOPATH/bin to PATH"
echo ""

# Step 4: Check protoc installation
echo -e "${YELLOW}Step 4: Checking protoc installation...${NC}"
if ! command -v protoc &> /dev/null; then
    echo -e "${YELLOW}protoc is not installed. Attempting to install...${NC}"
    
    # Detect OS
    if [[ "$OSTYPE" == "darwin"* ]]; then
        # macOS
        if command -v brew &> /dev/null; then
            echo "Installing protoc via Homebrew..."
            brew install protobuf
        else
            echo -e "${RED}Homebrew not found. Please install protoc manually:${NC}"
            echo "  brew install protobuf"
            echo "Or download from: https://github.com/protocolbuffers/protobuf/releases"
            exit 1
        fi
    elif command -v apt-get &> /dev/null; then
        # Debian/Ubuntu
        sudo apt-get update && sudo apt-get install -y protobuf-compiler
    else
        echo -e "${RED}Cannot automatically install protoc. Please install manually:${NC}"
        echo "https://grpc.io/docs/protoc-installation/"
        exit 1
    fi
fi

echo "protoc version: $(protoc --version)"
echo ""

# Step 5: Generate protobuf code
echo -e "${YELLOW}Step 5: Generating protobuf code...${NC}"

# Explicitly set PATH again (ensure it's available)
GOPATH=$(go env GOPATH)
export PATH="$GOPATH/bin:$PATH"

echo "Current PATH includes: $GOPATH/bin"
echo "Checking for protoc-gen-go..."

# Verify the binaries exist
if [ ! -f "$GOPATH/bin/protoc-gen-go" ]; then
    echo -e "${RED}Error: protoc-gen-go not found at $GOPATH/bin/protoc-gen-go${NC}"
    echo "Reinstalling..."
    go install google.golang.org/protobuf/cmd/protoc-gen-go@latest
fi

if [ ! -f "$GOPATH/bin/protoc-gen-go-grpc" ]; then
    echo -e "${RED}Error: protoc-gen-go-grpc not found at $GOPATH/bin/protoc-gen-go-grpc${NC}"
    echo "Reinstalling..."
    go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@latest
fi

echo "Using protoc at: $(which protoc)"
echo "Using protoc-gen-go at: $GOPATH/bin/protoc-gen-go"
echo "Using protoc-gen-go-grpc at: $GOPATH/bin/protoc-gen-go-grpc"
echo ""

mkdir -p proto

# Use absolute paths to avoid PATH issues
export PATH="$GOPATH/bin:$PATH"
protoc --go_out=. --go_opt=paths=source_relative \
       --go-grpc_out=. --go-grpc_opt=paths=source_relative \
       proto/demo.proto

echo "Protobuf code generated successfully"
echo ""

# Step 6: Build all components
echo -e "${YELLOW}Step 6: Building components...${NC}"
echo "Building server..."
(cd server && go build -o server main.go)
echo "Building proxy..."
(cd proxy && go build -o proxy main.go)
echo "Building client..."
(cd client && go build -o client main.go)
echo ""

# Step 7: Run the demo
echo -e "${GREEN}======================================"
echo "Starting Demo Components"
echo "======================================${NC}"
echo ""
echo "Architecture:"
echo "  Client (mTLS) -> Proxy (mTLS termination) -> Server (TLS + metadata)"
echo ""

# Create log directory
mkdir -p logs

# Start server
echo -e "${BLUE}Starting Server on :50052...${NC}"
(cd server && ./server > ../logs/server.log 2>&1) &
SERVER_PID=$!
sleep 2

# Start proxy
echo -e "${BLUE}Starting Proxy on :50051...${NC}"
(cd proxy && ./proxy > ../logs/proxy.log 2>&1) &
PROXY_PID=$!
sleep 2

# Function to cleanup on exit
cleanup() {
    echo ""
    echo -e "${YELLOW}Shutting down...${NC}"
    kill $SERVER_PID $PROXY_PID 2>/dev/null || true
    wait $SERVER_PID $PROXY_PID 2>/dev/null || true
    echo -e "${GREEN}Demo stopped.${NC}"
}

trap cleanup EXIT INT TERM

# Check if server and proxy started successfully
if ! ps -p $SERVER_PID > /dev/null; then
    echo -e "${RED}Server failed to start. Check logs/server.log${NC}"
    cat logs/server.log
    exit 1
fi

if ! ps -p $PROXY_PID > /dev/null; then
    echo -e "${RED}Proxy failed to start. Check logs/proxy.log${NC}"
    cat logs/proxy.log
    exit 1
fi

echo -e "${GREEN}All components started successfully!${NC}"
echo ""
sleep 1

# Run client
echo -e "${BLUE}======================================"
echo "Running Client Demo"
echo "======================================${NC}"
echo ""
(cd client && ./client)

echo ""
echo -e "${GREEN}======================================"
echo "Demo Completed!"
echo "======================================${NC}"
echo ""
echo "Logs are available in:"
echo "  - logs/server.log (Backend Server)"
echo "  - logs/proxy.log (mTLS Proxy)"
echo ""
echo "What happened:"
echo "1. Client connected to Proxy with mTLS (client cert required)"
echo "2. Proxy terminated mTLS and extracted client certificate"
echo "3. Proxy forwarded request to Server with cert info in gRPC metadata"
echo "4. Server read certificate details from metadata (not from TLS)"
echo ""
echo "Press Enter to view detailed logs or Ctrl+C to exit..."
read

echo -e "${YELLOW}=== Server Logs ===${NC}"
cat logs/server.log
echo ""
echo -e "${YELLOW}=== Proxy Logs ===${NC}"
cat logs/proxy.log
