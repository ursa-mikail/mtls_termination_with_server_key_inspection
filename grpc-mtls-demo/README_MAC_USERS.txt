================================================================================
                    MAC USERS - READ THIS FIRST
================================================================================

The issue you're experiencing is that protoc-gen-go is not in your PATH.
Here are THREE ways to fix it (pick one):

================================================================================
EASIEST METHOD - Use the Mac Launcher
================================================================================

Just run this instead of run_demo.sh:

    ./run_demo_mac.sh

This script sets up PATH correctly before running the demo.

================================================================================
METHOD 2 - Manual PATH Fix (Recommended for Learning)
================================================================================

Run these commands ONE BY ONE:

    # 1. Add Go binaries to PATH
    export PATH="$(go env GOPATH)/bin:$PATH"
    
    # 2. Install protoc plugins
    go install google.golang.org/protobuf/cmd/protoc-gen-go@latest
    go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@latest
    
    # 3. Verify they're installed
    which protoc-gen-go
    which protoc-gen-go-grpc
    
    # 4. Generate certificates
    ./generate_certs.sh
    
    # 5. Install Go dependencies
    go mod tidy
    
    # 6. Generate protobuf code
    ./generate_proto.sh
    
    # 7. Build everything
    cd server && go build && cd ..
    cd proxy && go build && cd ..
    cd client && go build && cd ..
    
    # 8. Run (in separate terminals)
    # Terminal 1:
    cd server && ./server
    
    # Terminal 2:
    cd proxy && ./proxy
    
    # Terminal 3:
    cd client && ./client

================================================================================
METHOD 3 - Just Generate Proto First, Then Use Script
================================================================================

If run_demo.sh keeps failing at the proto generation step:

    # 1. Set PATH and generate proto files
    export PATH="$(go env GOPATH)/bin:$PATH"
    ./generate_proto.sh
    
    # 2. Now run the demo
    ./run_demo.sh

This pre-generates the .pb.go files so run_demo.sh doesn't need to.

================================================================================
PERMANENT FIX - Add to Your Shell Profile
================================================================================

To never have this issue again, add Go's bin to your PATH permanently:

For ZSH (default on modern Macs):
    echo 'export PATH="$(go env GOPATH)/bin:$PATH"' >> ~/.zshrc
    source ~/.zshrc

For BASH:
    echo 'export PATH="$(go env GOPATH)/bin:$PATH"' >> ~/.bash_profile
    source ~/.bash_profile

Then you can run ./run_demo.sh directly anytime.

================================================================================
WHY THIS HAPPENS
================================================================================

When you run "go install", Go puts binaries in:
    $(go env GOPATH)/bin

Usually this is:
    $HOME/go/bin

On Mac, this directory is NOT in your PATH by default, so when protoc tries
to run protoc-gen-go, it can't find it.

The solution is simple: add that directory to your PATH.

================================================================================
VERIFY YOUR SETUP
================================================================================

Run this to check everything:

    echo "GOPATH: $(go env GOPATH)"
    echo "Checking for protoc-gen-go:"
    ls -l $(go env GOPATH)/bin/protoc-gen-go
    echo "Checking for protoc-gen-go-grpc:"
    ls -l $(go env GOPATH)/bin/protoc-gen-go-grpc

If those files exist, you just need to add them to PATH.

================================================================================
RECOMMENDED APPROACH
================================================================================

1. Use run_demo_mac.sh (it does everything for you)
2. OR manually run the Method 2 steps above
3. Apply the permanent fix so you never see this error again

================================================================================
SCRIPTS PROVIDED FOR MAC USERS
================================================================================

run_demo_mac.sh       - Mac-friendly launcher (USE THIS!)
generate_proto.sh     - Just generate protobuf files
setup_mac.sh          - Interactive setup and diagnostics
MAC_TROUBLESHOOTING.md - Detailed troubleshooting guide

================================================================================

Questions? Check MAC_TROUBLESHOOTING.md for more details.
