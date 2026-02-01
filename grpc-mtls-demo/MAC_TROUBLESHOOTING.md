# Mac Troubleshooting Guide

## Issue: "protoc-gen-go: program not found or is not executable"

This happens because the Go-installed binaries are not in your PATH on Mac.

### Quick Fix (One-time, for current session):

```bash
export PATH="$(go env GOPATH)/bin:$PATH"
./run_demo.sh
```

### Permanent Fix:

Add Go binaries to your PATH permanently:

**For Zsh (default on modern macOS):**
```bash
echo 'export PATH="$GOPATH/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

**For Bash:**
```bash
echo 'export PATH="$GOPATH/bin:$PATH"' >> ~/.bash_profile
source ~/.bash_profile
```

### Alternative: Use the Mac Setup Script

We've included a script that does this for you:

```bash
./setup_mac.sh
./run_demo.sh
```

## Issue: "protoc: command not found"

Install protobuf compiler via Homebrew:

```bash
brew install protobuf
```

If you don't have Homebrew:
```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

## Manual Setup (if scripts don't work)

1. **Add Go bin to PATH:**
   ```bash
   export PATH="$(go env GOPATH)/bin:$PATH"
   ```

2. **Install protoc:**
   ```bash
   brew install protobuf
   ```

3. **Install Go plugins:**
   ```bash
   go install google.golang.org/protobuf/cmd/protoc-gen-go@latest
   go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@latest
   ```

4. **Verify:**
   ```bash
   which protoc
   which protoc-gen-go
   which protoc-gen-go-grpc
   ```

5. **Run demo:**
   ```bash
   ./run_demo.sh
   ```

## Step-by-Step Manual Execution

If `run_demo.sh` still has issues, run manually:

```bash
# 1. Setup PATH
export PATH="$(go env GOPATH)/bin:$PATH"

# 2. Generate certificates
./generate_certs.sh

# 3. Install dependencies
go mod tidy

# 4. Install protoc plugins
go install google.golang.org/protobuf/cmd/protoc-gen-go@latest
go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@latest

# 5. Generate protobuf code
protoc --go_out=. --go_opt=paths=source_relative \
       --go-grpc_out=. --go-grpc_opt=paths=source_relative \
       proto/demo.proto

# 6. Build
(cd server && go build)
(cd proxy && go build)
(cd client && go build)

# 7. Run (in separate terminals)
# Terminal 1:
cd server && ./server

# Terminal 2:
cd proxy && ./proxy

# Terminal 3:
cd client && ./client
```

## Verify Your Environment

Check everything is properly installed:

```bash
echo "Go version:"
go version

echo -e "\nGOPATH:"
go env GOPATH

echo -e "\nCurrent PATH:"
echo $PATH | tr ':' '\n' | grep -E 'go|bin'

echo -e "\nProtoc:"
which protoc && protoc --version

echo -e "\nProtoc plugins:"
which protoc-gen-go
which protoc-gen-go-grpc

echo -e "\nGo installed binaries:"
ls -la $(go env GOPATH)/bin/
```

## Common Mac-Specific Issues

### 1. M1/M2 Mac Architecture Issues
The demo should work fine on Apple Silicon, but if you encounter issues:
```bash
arch -arm64 go build
```

### 2. Homebrew Installation Path
On M1/M2 Macs, Homebrew installs to `/opt/homebrew`:
```bash
export PATH="/opt/homebrew/bin:$PATH"
```

### 3. Multiple Go Installations
Check which Go you're using:
```bash
which go
go version
```

Ensure you're using the correct Go (1.21+).

## Still Having Issues?

1. Check the logs:
   ```bash
   cat logs/server.log
   cat logs/proxy.log
   ```

2. Verify certificates were generated:
   ```bash
   ls -la certs/
   ```

3. Test protoc directly:
   ```bash
   protoc --version
   protoc-gen-go --version
   ```

4. Check port availability:
   ```bash
   lsof -i :50051
   lsof -i :50052
   ```

## Contact

If you're still stuck, the issue is likely:
- PATH not including Go binaries
- protoc not installed
- Go version too old (need 1.21+)

Run the setup_mac.sh script which diagnoses and fixes most issues automatically.
