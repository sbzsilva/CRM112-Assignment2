#!/bin/bash

set -e  # Exit on error

# --- Configuration ---
ELASTICSEARCH_CONF="/etc/elasticsearch/elasticsearch.yml"
ELASTICSEARCH_BAK="${ELASTICSEARCH_CONF}.bak"
KIBANA_CONF="/etc/kibana/kibana.yml"
KIBANA_BAK="${KIBANA_CONF}.bak"
KIBANA_HOST="0.0.0.0"  # Make configurable if needed
MAX_WAIT_SECONDS=120

# --- Functions ---
log_info() {
    echo "[INFO] $1"
}

log_warn() {
    echo "[WARN] $1"
}

log_error() {
    echo "[ERROR] $1"
    exit 1
}

validate_file() {
    if [ ! -f "$1" ]; then
        log_error "File not found: $1"
    fi
}

wait_for_elasticsearch() {
    local timeout=$MAX_WAIT_SECONDS
    local start_time=$(date +%s)
    
    log_info "Waiting for Elasticsearch (max ${timeout}s)..."
    
    while [ $(($(date +%s) - start_time)) -lt $timeout ]; do
        if curl -s -o /dev/null -w "%{http_code}" http://localhost:9200 | grep -q "200\|401"; then
            log_info "Elasticsearch is responding"
            return 0
        fi
        echo -n "."
        sleep 5
    done
    
    log_error "Elasticsearch failed to start within ${timeout} seconds"
}

# --- Main Script ---
main() {
    echo "========================================="
    echo "Elastic Stack Configuration Restore"
    echo "========================================="
    
    # --- 1. Validate backup files exist ---
    log_info "Validating backup files..."
    validate_file "$ELASTICSEARCH_BAK"
    validate_file "$KIBANA_BAK"
    
    # --- 2. Backup current configurations ---
    log_info "Backing up current configurations..."
    TIMESTAMP=$(date +%Y%m%d_%H%M%S)
    sudo cp "$ELASTICSEARCH_CONF" "${ELASTICSEARCH_CONF}.${TIMESTAMP}.bak" 2>/dev/null || true
    sudo cp "$KIBANA_CONF" "${KIBANA_CONF}.${TIMESTAMP}.bak" 2>/dev/null || true
    
    # --- 3. Restore configurations ---
    log_info "Restoring original configurations..."
    sudo cp "$ELASTICSEARCH_BAK" "$ELASTICSEARCH_CONF"
    sudo cp "$KIBANA_BAK" "$KIBANA_CONF"
    
    # --- 4. Configure Kibana for external access ---
    log_warn "Setting Kibana to listen on all interfaces (0.0.0.0)"
    log_warn "Ensure proper firewall rules are in place!"
    
    # Remove existing server.host line if present
    sudo sed -i '/^server\.host:/d' "$KIBANA_CONF"
    # Add new server.host configuration
    echo "server.host: \"$KIBANA_HOST\"" | sudo tee -a "$KIBANA_CONF"
    
    # --- 5. Restart Elasticsearch ---
    log_info "Restarting Elasticsearch..."
    sudo systemctl restart elasticsearch
    wait_for_elasticsearch
    
    # --- 6. Generate and display credentials ---
    echo "========================================="
    echo "SAVE THESE CREDENTIALS SECURELY"
    echo "========================================="
    
    # Get elastic user password
    log_info "Generating password for 'elastic' user..."
    ELASTIC_PASSWORD=$(sudo /usr/share/elasticsearch/bin/elasticsearch-reset-password -u elastic --auto -b 2>/dev/null | grep -oP 'New value:\s*\K.*' || echo "ERROR: Could not generate password")
    echo "1. Elastic user password: $ELASTIC_PASSWORD"
    echo ""
    
    # Get Kibana enrollment token
    log_info "Generating Kibana enrollment token..."
    KIBANA_TOKEN=$(sudo /usr/share/elasticsearch/bin/elasticsearch-create-enrollment-token -s kibana 2>/dev/null || echo "ERROR: Could not generate token")
    echo "2. Kibana enrollment token:"
    echo "$KIBANA_TOKEN"
    
    echo "========================================="
    
    # --- 7. Restart Kibana ---
    log_info "Restarting Kibana..."
    sudo systemctl restart kibana
    
    # --- 8. Final instructions ---
    PUBLIC_IP=$(curl -s -m 5 http://checkip.amazonaws.com || echo "YOUR_SERVER_IP")
    
    echo "========================================="
    echo "SETUP COMPLETE"
    echo "========================================="
    echo "Kibana URL: http://${PUBLIC_IP}:5601"
    echo ""
    echo "If prompted for a verification code, run:"
    echo "  sudo /usr/share/kibana/bin/kibana-verification-code"
    echo ""
    echo "Credentials backup saved in:"
    echo "  $ELASTICSEARCH_CONF.${TIMESTAMP}.bak"
    echo "  $KIBANA_CONF.${TIMESTAMP}.bak"
    echo "========================================="
}

# Run main function
main "$@"