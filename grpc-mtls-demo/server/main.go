package main

import (
	"context"
	"crypto/x509"
	"encoding/base64"
	"encoding/pem"
	"fmt"
	"io"
	"log"
	"net"
	"time"

	pb "grpc-mtls-demo/proto"

	"google.golang.org/grpc"
	"google.golang.org/grpc/credentials"
	"google.golang.org/grpc/metadata"
)

const (
	serverPort = ":50052"
	certFile   = "../certs/server.crt"
	keyFile    = "../certs/server.key"
	caFile     = "../certs/ca.crt"
)

type demoServer struct {
	pb.UnimplementedDemoServiceServer
}

// extractClientCertFromMetadata extracts client certificate info from gRPC metadata
func extractClientCertFromMetadata(ctx context.Context) (subject, serial, pubkeyHash string, cert *x509.Certificate, err error) {
	md, ok := metadata.FromIncomingContext(ctx)
	if !ok {
		return "", "", "", nil, fmt.Errorf("no metadata found")
	}

	// Extract certificate from metadata (sent by proxy)
	certData := md.Get("x-client-cert")
	if len(certData) == 0 {
		return "", "", "", nil, fmt.Errorf("no client certificate in metadata")
	}

	// Decode base64 PEM
	pemData, err := base64.StdEncoding.DecodeString(certData[0])
	if err != nil {
		return "", "", "", nil, fmt.Errorf("failed to decode certificate: %v", err)
	}

	// Parse PEM block
	block, _ := pem.Decode(pemData)
	if block == nil {
		return "", "", "", nil, fmt.Errorf("failed to parse PEM block")
	}

	// Parse certificate
	cert, err = x509.ParseCertificate(block.Bytes)
	if err != nil {
		return "", "", "", nil, fmt.Errorf("failed to parse certificate: %v", err)
	}

	subject = cert.Subject.String()
	serial = cert.SerialNumber.String()

	// Get other metadata fields
	if sn := md.Get("x-client-cert-sn"); len(sn) > 0 {
		serial = sn[0]
	}
	if pk := md.Get("x-client-pubkey"); len(pk) > 0 {
		pubkeyHash = pk[0]
	}

	return subject, serial, pubkeyHash, cert, nil
}

func (s *demoServer) GetClientInfo(ctx context.Context, req *pb.ClientInfoRequest) (*pb.ClientInfoResponse, error) {
	log.Printf("Received GetClientInfo request: %s", req.Message)

	// Extract client certificate info from metadata
	subject, serial, pubkeyHash, cert, err := extractClientCertFromMetadata(ctx)
	if err != nil {
		log.Printf("Warning: Could not extract client cert from metadata: %v", err)
		// Continue anyway - might be direct connection without proxy
	}

	response := &pb.ClientInfoResponse{
		ClientSubject:   subject,
		ClientSerial:    serial,
		ClientPubkeyHash: pubkeyHash,
		ServerMessage:   fmt.Sprintf("Server received: %s", req.Message),
	}

	if cert != nil {
		response.AuthenticatedAs = fmt.Sprintf("CN=%s, Valid until: %s", 
			cert.Subject.CommonName, 
			cert.NotAfter.Format(time.RFC3339))
		log.Printf("Client authenticated via proxy: CN=%s, Serial=%s", 
			cert.Subject.CommonName, serial)
	} else {
		response.AuthenticatedAs = "No certificate info available"
		log.Printf("No client certificate info in metadata")
	}

	return response, nil
}

func (s *demoServer) StreamMessages(stream pb.DemoService_StreamMessagesServer) error {
	ctx := stream.Context()
	
	// Extract client info once for the stream
	subject, serial, pubkeyHash, _, err := extractClientCertFromMetadata(ctx)
	if err != nil {
		log.Printf("Stream client cert extraction failed: %v", err)
	} else {
		log.Printf("Stream started for client: %s (Serial: %s, PubKey: %s)", subject, serial, pubkeyHash)
	}

	for {
		req, err := stream.Recv()
		if err == io.EOF {
			log.Printf("Stream ended")
			return nil
		}
		if err != nil {
			return err
		}

		log.Printf("Stream received: %s", req.Content)

		resp := &pb.MessageResponse{
			Content:   fmt.Sprintf("Echo: %s (from client: %s)", req.Content, subject),
			Timestamp: time.Now().Format(time.RFC3339),
		}

		if err := stream.Send(resp); err != nil {
			return err
		}
	}
}

func main() {
	// Load server certificate and key
	creds, err := credentials.NewServerTLSFromFile(certFile, keyFile)
	if err != nil {
		log.Fatalf("Failed to load server credentials: %v", err)
	}

	// Create gRPC server with TLS (no mTLS required - proxy handles that)
	grpcServer := grpc.NewServer(grpc.Creds(creds))
	pb.RegisterDemoServiceServer(grpcServer, &demoServer{})

	listener, err := net.Listen("tcp", serverPort)
	if err != nil {
		log.Fatalf("Failed to listen: %v", err)
	}

	log.Printf("Server listening on %s (TLS enabled, expecting metadata from proxy)", serverPort)
	log.Printf("Server will extract client certificate info from gRPC metadata")
	
	if err := grpcServer.Serve(listener); err != nil {
		log.Fatalf("Failed to serve: %v", err)
	}
}
