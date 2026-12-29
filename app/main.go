package main

import (
	"encoding/json"
	"log"
	"net/http"
	"os"
)

// version can be overridden at build time with -ldflags "-X main.version=<tag>".
var version = "dev"

type info struct {
	Message string `json:"message"`
	Version string `json:"version"`
	Host    string `json:"host"`
}

func newMux() *http.ServeMux {
	mux := http.NewServeMux()
	mux.HandleFunc("/", handleInfo)
	mux.HandleFunc("/healthz", handleHealth)
	mux.HandleFunc("/readyz", handleHealth)
	return mux
}

func handleInfo(w http.ResponseWriter, _ *http.Request) {
	host, _ := os.Hostname()
	writeJSON(w, http.StatusOK, info{
		Message: getenv("APP_MESSAGE", "Hello from GitOps"),
		Version: getenv("APP_VERSION", version),
		Host:    host,
	})
}

func handleHealth(w http.ResponseWriter, _ *http.Request) {
	w.WriteHeader(http.StatusOK)
	_, _ = w.Write([]byte("ok"))
}

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func getenv(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}

func main() {
	port := getenv("PORT", "8080")
	log.Printf("starting gitops-demo on :%s (version=%s)", port, version)
	log.Fatal(http.ListenAndServe(":"+port, newMux()))
}
