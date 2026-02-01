#!/bin/bash
# Cleanup script - kills any running demo processes and frees up ports

echo "Cleaning up demo processes..."

# Kill any running server, proxy, or client processes
pkill -f "server/server" 2>/dev/null
pkill -f "proxy/proxy" 2>/dev/null
pkill -f "client/client" 2>/dev/null

# Also try killing by port (macOS)
lsof -ti:50051 | xargs kill -9 2>/dev/null
lsof -ti:50052 | xargs kill -9 2>/dev/null

sleep 1

# Verify ports are free
echo ""
echo "Checking ports..."
if lsof -i:50051 >/dev/null 2>&1; then
    echo "⚠️  Port 50051 still in use:"
    lsof -i:50051
else
    echo "✓ Port 50051 is free"
fi

if lsof -i:50052 >/dev/null 2>&1; then
    echo "⚠️  Port 50052 still in use:"
    lsof -i:50052
else
    echo "✓ Port 50052 is free"
fi

echo ""
echo "Cleanup complete!"