package main

import (
	"context"
	"crypto/sha256"
	"crypto/tls"
	"crypto/x509"
	"encoding/base64"
	"encoding/pem"
	"fmt"
	"log"
	"net"
	"os"

	pb "grpc-mtls-demo/proto"

	"google.golang.org/grpc"
	"google.golang.org/grpc/credentials"
	"google.golang.org/grpc/metadata"
	"google.golang.org/grpc/peer"
)

const (
	proxyPort  = ":50051"
	serverAddr = "localhost:50052"
	certFile   = "../certs/proxy.crt"
	keyFile    = "../certs/proxy.key"
	caFile     = "../certs/ca.crt"
)

type proxyServer struct {
	pb.UnimplementedDemoServiceServer
	backendClient pb.DemoServiceClient
}

// extractClientCertFromPeer extracts the client certificate from the peer connection
func extractClientCertFromPeer(ctx context.Context) (*x509.Certificate, error) {
	p, ok := peer.FromContext(ctx)
	if !ok {
		return nil, fmt.Errorf("no peer info")
	}

	tlsInfo, ok := p.AuthInfo.(credentials.TLSInfo)
	if !ok {
		return nil, fmt.Errorf("no TLS info")
	}

	if len(tlsInfo.State.PeerCertificates) == 0 {
		return nil, fmt.Errorf("no peer certificates")
	}

	return tlsInfo.State.PeerCertificates[0], nil
}

// createMetadataFromCert creates gRPC metadata containing certificate information
func createMetadataFromCert(cert *x509.Certificate) metadata.MD {
	// Encode certificate as PEM
	pemData := pem.EncodeToMemory(&pem.Block{
		Type:  "CERTIFICATE",
		Bytes: cert.Raw,
	})

	// Calculate public key hash
	pubKeyBytes, _ := x509.MarshalPKIXPublicKey(cert.PublicKey)
	pubKeyHash := sha256.Sum256(pubKeyBytes)

	md := metadata.Pairs(
		"x-client-cert", base64.StdEncoding.EncodeToString(pemData),
		"x-client-cert-sn", cert.SerialNumber.String(),
		"x-client-pubkey", fmt.Sprintf("%x", pubKeyHash),
		"x-client-subject", cert.Subject.String(),
		"x-forwarded-by", "grpc-proxy",
	)

	log.Printf("Created metadata from certificate:")
	log.Printf("  Subject: %s", cert.Subject.String())
	log.Printf("  Serial: %s", cert.SerialNumber.String())
	log.Printf("  PubKey Hash: %x", pubKeyHash)

	return md
}

func (p *proxyServer) GetClientInfo(ctx context.Context, req *pb.ClientInfoRequest) (*pb.ClientInfoResponse, error) {
	log.Printf("Proxy received GetClientInfo request")

	// Extract client certificate from the mTLS connection
	cert, err := extractClientCertFromPeer(ctx)
	if err != nil {
		log.Printf("Failed to extract client certificate: %v", err)
		return nil, fmt.Errorf("client certificate required: %v", err)
	}

	log.Printf("Extracted client certificate: CN=%s", cert.Subject.CommonName)

	// Create metadata with certificate information
	md := createMetadataFromCert(cert)

	// Create new context with metadata
	forwardCtx := metadata.NewOutgoingContext(ctx, md)

	// Forward to backend server with enriched metadata
	log.Printf("Forwarding request to backend with certificate metadata")
	return p.backendClient.GetClientInfo(forwardCtx, req)
}

func (p *proxyServer) StreamMessages(stream pb.DemoService_StreamMessagesServer) error {
	ctx := stream.Context()
	
	// Extract client certificate
	cert, err := extractClientCertFromPeer(ctx)
	if err != nil {
		log.Printf("Failed to extract client certificate for stream: %v", err)
		return fmt.Errorf("client certificate required: %v", err)
	}

	log.Printf("Stream started with client: CN=%s", cert.Subject.CommonName)

	// Create metadata with certificate information
	md := createMetadataFromCert(cert)
	forwardCtx := metadata.NewOutgoingContext(ctx, md)

	// Create backend stream
	backendStream, err := p.backendClient.StreamMessages(forwardCtx)
	if err != nil {
		return err
	}

	// Forward messages bidirectionally
	errChan := make(chan error, 2)

	// Client -> Backend
	go func() {
		for {
			req, err := stream.Recv()
			if err != nil {
				errChan <- err
				return
			}
			if err := backendStream.Send(req); err != nil {
				errChan <- err
				return
			}
		}
	}()

	// Backend -> Client
	go func() {
		for {
			resp, err := backendStream.Recv()
			if err != nil {
				errChan <- err
				return
			}
			if err := stream.Send(resp); err != nil {
				errChan <- err
				return
			}
		}
	}()

	return <-errChan
}

func main() {
	// Load CA certificate for verifying client certificates
	caCertPEM, err := os.ReadFile(caFile)
	if err != nil {
		log.Fatalf("Failed to read CA certificate: %v", err)
	}

	certPool := x509.NewCertPool()
	if !certPool.AppendCertsFromPEM(caCertPEM) {
		log.Fatalf("Failed to add CA certificate to pool")
	}

	// Load proxy certificate and key
	cert, err := tls.LoadX509KeyPair(certFile, keyFile)
	if err != nil {
		log.Fatalf("Failed to load proxy certificate: %v", err)
	}

	// TLS config for proxy server (mTLS - requires client cert)
	tlsConfig := &tls.Config{
		Certificates: []tls.Certificate{cert},
		ClientAuth:   tls.RequireAndVerifyClientCert,
		ClientCAs:    certPool,
	}

	// Create listener with mTLS
	listener, err := net.Listen("tcp", proxyPort)
	if err != nil {
		log.Fatalf("Failed to listen: %v", err)
	}

	// Setup connection to backend server (regular TLS, no mTLS)
	caCertPEMBackend, err := os.ReadFile(caFile)
	if err != nil {
		log.Fatalf("Failed to read CA certificate for backend: %v", err)
	}

	certPoolBackend := x509.NewCertPool()
	if !certPoolBackend.AppendCertsFromPEM(caCertPEMBackend) {
		log.Fatalf("Failed to add CA certificate to backend pool")
	}

	backendTLSConfig := &tls.Config{
		RootCAs:    certPoolBackend,
		ServerName: "localhost",
	}

	backendCreds := credentials.NewTLS(backendTLSConfig)

	backendConn, err := grpc.Dial(serverAddr, grpc.WithTransportCredentials(backendCreds))
	if err != nil {
		log.Fatalf("Failed to connect to backend: %v", err)
	}
	defer backendConn.Close()

	backendClient := pb.NewDemoServiceClient(backendConn)

	// Create gRPC server with mTLS
	grpcServer := grpc.NewServer(
		grpc.Creds(credentials.NewTLS(tlsConfig)),
	)
	pb.RegisterDemoServiceServer(grpcServer, &proxyServer{
		backendClient: backendClient,
	})

	log.Printf("Proxy listening on %s (mTLS enabled)")
	log.Printf("Forwarding to backend at %s (TLS only, with metadata)", serverAddr)
	log.Printf("Proxy will terminate mTLS and forward certificate info as gRPC metadata")

	if err := grpcServer.Serve(listener); err != nil {
		log.Fatalf("Failed to serve: %v", err)
	}
}
