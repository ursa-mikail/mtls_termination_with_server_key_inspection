package main

import (
	"context"
	"crypto/tls"
	"crypto/x509"
	"io"
	"log"
	"os"
	"time"

	pb "grpc-mtls-demo/proto"

	"google.golang.org/grpc"
	"google.golang.org/grpc/credentials"
)

const (
	proxyAddr = "localhost:50051"
	certFile  = "../certs/client.crt"
	keyFile   = "../certs/client.key"
	caFile    = "../certs/ca.crt"
)

func main() {
	// Load client certificate for mTLS
	cert, err := tls.LoadX509KeyPair(certFile, keyFile)
	if err != nil {
		log.Fatalf("Failed to load client certificate: %v", err)
	}

	// Load CA certificate for verifying server
	caCertPEM, err := os.ReadFile(caFile)
	if err != nil {
		log.Fatalf("Failed to read CA certificate: %v", err)
	}

	certPool := x509.NewCertPool()
	if !certPool.AppendCertsFromPEM(caCertPEM) {
		log.Fatalf("Failed to add CA certificate to pool")
	}

	// Create TLS credentials with client certificate
	tlsConfig := &tls.Config{
		Certificates: []tls.Certificate{cert},
		RootCAs:      certPool,
		ServerName:   "localhost", // Must match server certificate SAN
	}

	creds := credentials.NewTLS(tlsConfig)

	// Connect to proxy with mTLS
	conn, err := grpc.Dial(proxyAddr, grpc.WithTransportCredentials(creds))
	if err != nil {
		log.Fatalf("Failed to connect: %v", err)
	}
	defer conn.Close()

	client := pb.NewDemoServiceClient(conn)

	log.Println("=== gRPC mTLS Forwarding Demo ===")
	log.Println("Client -> Proxy (mTLS) -> Server (TLS + metadata)")
	log.Println()

	// Test 1: Simple unary call
	log.Println("--- Test 1: Unary RPC Call ---")
	testUnaryCall(client)

	log.Println()
	time.Sleep(1 * time.Second)

	// Test 2: Streaming call
	log.Println("--- Test 2: Bidirectional Stream ---")
	testStreamCall(client)

	log.Println()
	log.Println("Demo completed successfully!")
}

func testUnaryCall(client pb.DemoServiceClient) {
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()

	req := &pb.ClientInfoRequest{
		Message: "Hello from client with mTLS!",
	}

	log.Printf("Sending request: %s", req.Message)
	resp, err := client.GetClientInfo(ctx, req)
	if err != nil {
		log.Fatalf("GetClientInfo failed: %v", err)
	}

	log.Println("Response received:")
	log.Printf("  Client Subject: %s", resp.ClientSubject)
	log.Printf("  Client Serial: %s", resp.ClientSerial)
	log.Printf("  Client PubKey Hash: %s", resp.ClientPubkeyHash)
	log.Printf("  Authenticated As: %s", resp.AuthenticatedAs)
	log.Printf("  Server Message: %s", resp.ServerMessage)
}

func testStreamCall(client pb.DemoServiceClient) {
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()

	stream, err := client.StreamMessages(ctx)
	if err != nil {
		log.Fatalf("StreamMessages failed: %v", err)
	}

	// Send messages
	messages := []string{
		"First message",
		"Second message",
		"Third message",
	}

	errChan := make(chan error, 1)

	// Receive goroutine
	go func() {
		for {
			resp, err := stream.Recv()
			if err == io.EOF {
				errChan <- nil
				return
			}
			if err != nil {
				errChan <- err
				return
			}
			log.Printf("Stream received: %s (timestamp: %s)", resp.Content, resp.Timestamp)
		}
	}()

	// Send messages
	for _, msg := range messages {
		log.Printf("Stream sending: %s", msg)
		if err := stream.Send(&pb.MessageRequest{Content: msg}); err != nil {
			log.Fatalf("Failed to send: %v", err)
		}
		time.Sleep(500 * time.Millisecond)
	}

	// Close send direction
	if err := stream.CloseSend(); err != nil {
		log.Fatalf("Failed to close send: %v", err)
	}

	// Wait for receive to complete
	if err := <-errChan; err != nil {
		log.Fatalf("Stream error: %v", err)
	}
}
