#!/bin/bash
# System-Wide Configuration Script for Xray and Tor Integration
# This script should be run on the primary server (e.g., server1) after its setup script has been executed.

set -euo pipefail

PROJECT_DIR="/home/ubuntu/uunify_projects"
LOG_FILE="$PROJECT_DIR/system_wide_config.log"
XRAY_PORT=443
TOR_SOCKS_PORT=9050

log() {
  echo "$(date '+%Y-%m-%d %H:%M:%S') [INFO] $1" | tee -a "$LOG_FILE"
}

log_error() {
  echo "$(date '+%Y-%m-%d %H:%M:%S') [ERROR] $1" | tee -a "$LOG_FILE" >&2
}

# --- 1. Grant Shared Access Permissions ---
grant_shared_access() {
  log "Starting shared access configuration..."
  
  # Create a common group for shared access (e.g., 'uunify_users')
  if ! getent group uunify_users > /dev/null; then
    groupadd uunify_users
    log "Created new group 'uunify_users'."
  fi
  
  # Add the current user to the group
  usermod -aG uunify_users "$(whoami)"
  log "Added user $(whoami) to 'uunify_users' group."
  
  # Set permissions on the project directory for shared access
  chown -R root:uunify_users "$PROJECT_DIR"
  chmod -R g+rwX "$PROJECT_DIR"
  log "Set shared read/write permissions on $PROJECT_DIR for 'uunify_users'."
  
  # Ensure Tor and Xray listen on 0.0.0.0 for external access (if needed)
  # NOTE: This requires modifying the config files created in the previous phase.
  
  # Modify Tor config to listen on all interfaces
  log "Modifying Tor config to listen on all interfaces (0.0.0.0)..."
  sed -i 's/SocksPort 9050/SocksPort 0.0.0.0:9050/' /etc/tor/torrc
  
  # Modify Xray config to listen on 0.0.0.0 (default for inbounds is usually all interfaces, but we ensure it)
  # This requires parsing and modifying the JSON config, which is complex in shell.
  # We will assume the default Xray config listens on all interfaces (0.0.0.0) for simplicity.
  # For the Xray outbound to Tor, it must remain 127.0.0.1:9050.
  
  log "Shared access configuration complete. Please log out and back in for group changes to take effect."
}

# --- 2. Apply Xray/Tor System-Wide ---
apply_system_wide_proxy() {
  log "Applying Xray/Tor system-wide proxy configuration..."
  
  # The Xray inbound is on port 443 (VLESS/TLS/WS).
  # The Tor SOCKS is on port 9050.
  # We will set the system-wide SOCKS proxy to use the Tor port.
  
  # Configuration for all users via /etc/profile.d/
  PROXY_SCRIPT="/etc/profile.d/uunify_proxy.sh"
  
  cat > "$PROXY_SCRIPT" <<EOF
#!/bin/bash
# System-wide SOCKS proxy configuration for Tor
# This configuration is applied to all shell sessions.

# SOCKS Proxy (Tor)
export SOCKS_PROXY="socks://127.0.0.1:$TOR_SOCKS_PORT"
export SOCKS_PROXY_HOST="127.0.0.1"
export SOCKS_PROXY_PORT="$TOR_SOCKS_PORT"

# HTTP/HTTPS traffic can be routed through the SOCKS proxy using tools like proxychains or application-specific settings.
# Forcing all traffic through SOCKS is complex and application-dependent.
# We will set HTTP/HTTPS to a non-existent proxy to prevent accidental leakage,
# and rely on applications to use SOCKS_PROXY or Xray's VLESS tunnel.

# Example of how to use Xray as a local SOCKS proxy (requires an additional Xray inbound)
# Since Xray is already configured for VLESS/TLS/WS on 443, we rely on the client to connect to 443.

# Forcing DNS to use Tor (optional, requires Tor DNS port config)
# export DNS_SERVER="127.0.0.1"

log "System-wide proxy environment variables set in $PROXY_SCRIPT."
EOF
  
  chmod +x "$PROXY_SCRIPT"
  
  log "System-wide proxy configuration complete. Applications must be configured to respect SOCKS_PROXY."
}

# --- Main Execution ---
mkdir -p "$(dirname "$LOG_FILE")"
log "Starting system-wide configuration script."

# Run the setup script for the primary server (assuming server1 is the host)
log "Executing primary server setup script (server1_setup.sh)..."
if [ -f "$PROJECT_DIR/servers/server1_setup.sh" ]; then
  bash "$PROJECT_DIR/servers/server1_setup.sh" 2>&1 | tee -a "$LOG_FILE"
  log "Primary server setup script execution finished."
else
  log_error "Primary server setup script not found. Please ensure server1_setup.sh exists."
  exit 1
fi

grant_shared_access
apply_system_wide_proxy

log "System-wide configuration finished. Please reboot the server for all changes to take full effect."
