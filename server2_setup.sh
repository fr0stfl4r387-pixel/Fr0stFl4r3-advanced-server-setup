#!/bin/bash
set -euo pipefail

echo "Starting advanced server hardening for $NAME..."

# --- 1. Server Hardening (Firewall, SSH) ---
echo "Installing and configuring UFW (Uncomplicated Firewall)..."
apt install -y ufw
ufw default deny incoming
ufw default allow outgoing
ufw allow 2222/tcp  # SSH Port
ufw allow 443/tcp   # Xray/TLS Port
ufw allow 444/tcp   # Xray/VMess Port
ufw allow 445/tcp   # Xray/Trojan Port
ufw allow 446/tcp   # Xray/Shadowsocks Port
ufw allow 9050/tcp  # Tor SOCKS Port
ufw enable -y
echo "UFW configured and enabled."

echo "Hardening SSH configuration..."
sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin no/' /etc/ssh/sshd_config
sed -i 's/#PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config
sed -i 's/#MaxAuthTries 6/MaxAuthTries 3/' /etc/ssh/sshd_config
sed -i 's/#LoginGraceTime 2m/LoginGraceTime 30s/' /etc/ssh/sshd_config
echo "SSH hardening complete. (Requires key-based login to be set up separately)."

# --- 2. Maximize Tor Configuration Detail ---
echo "Maximizing Tor configuration detail..."
# Overwrite the existing Tor configuration section with a more detailed one
TORRC_CONFIG="
# Tor Configuration for $NAME (Maximized Detail)
SocksPort 0.0.0.0:9050 # Listen on all interfaces for shared access
RunAsDaemon 1
ClientTransportPlugin obfs4 exec /usr/bin/obfs4proxy
UseBridges 1
Bridge obfs4 176.142.208.220:25575 05B7B068D5524DE0B8C2E627F890AEF3DA7B5156 cert=nzEOzG3Kh1cBEP/1VQc65EIMRuq8pJpanSFrkxolggvJmu8gLdHdqOjziTu/JWILiHciQw iat-mode=0
Bridge obfs4 73.194.107.120:19486 0D514EF3B62814623278745D7DA4CD0AA9A2E223 cert=Rag5KatZtAudDUGkawJsrmXZgx0CG9EWFoi+90tNwRqohte5cUH/ByL/S0rjr6Eg7GHnSA iat-mode=0
# Performance and Security Enhancements
NumCPUs 2
MaxAdvertisedBandwidth 500 KBytes
AvoidDiskWrites 1
Log notice file /var/log/tor/notices.log
"
echo "$TORRC_CONFIG" > /etc/tor/torrc
echo "Tor configuration maximized."

# --- 3. Maximize Xray Configuration Detail ---
echo "Maximizing Xray configuration detail..."
# The Xray configuration is complex and needs to be regenerated with more features.
# I will use a marker to replace the old Xray section in the existing content.
echo "Installing Xray..."
# Xray installation script (using a common method like official script or manual download)
apt install -y unzip openssl
wget -q -O /tmp/xray.zip "https://github.com/XTLS/Xray-core/releases/download/v1.8.10/Xray-linux-64.zip"
unzip -q /tmp/xray.zip -d /usr/local/bin/
rm /tmp/xray.zip
mkdir -p /etc/xray /var/log/xray

echo "Generating self-signed TLS certificates for Xray..."
# Generate self-signed certs (for demonstration/testing)
openssl req -x509 -nodes -days 3650 -newkey rsa:2048     -keyout /etc/xray/xray.key -out /etc/xray/xray.crt     -subj "/C=US/ST=CA/L=SF/O=Uunify/OU=IT/CN=server2.uunify.local"

echo "Configuring Xray with maximized detail and Tor routing..."
cat > /etc/xray/config.json <<'XRAY_CONFIG_EOF'
{
  "log": {
    "loglevel": "info",
    "access": "/var/log/xray/access.log",
    "error": "/var/log/xray/error.log"
  },
  "stats": {},
  "policy": {
    "levels": {
      "0": {
        "handshake": 4,
        "connIdle": 120,
        "uplinkOnly": 2,
        "downlinkOnly": 5,
        "bufferSize": 1024
      }
    },
    "system": {
      "statsInboundUplink": true,
      "statsInboundDownlink": true
    }
  },
  "inbounds": [
    {
      "port": 443,
      "protocol": "vless",
      "tag": "vless-in",
      "settings": {
        "clients": [
          {
            "id": "36bfac8b-a9b4-47aa-b305-96f722bc4ae6",
            "level": 0,
            "email": "vless@uunify.local"
          }
        ],
        "decryption": "none",
        "fallbacks": [
          {
            "dest": 80,
            "xver": 1
          }
        ]
      },
      "streamSettings": {
        "network": "ws",
        "security": "tls",
        "tlsSettings": {
          "serverName": "server2.uunify.local",
          "certificates": [
            {
              "certificateFile": "/etc/xray/xray.crt",
              "keyFile": "/etc/xray/xray.key"
            }
          ]
        },
        "wsSettings": {
          "path": "/vless-ws-path",
          "headers": {
            "Host": "server2.uunify.local"
          }
        }
      }
    },
    {
      "port": 444,
      "protocol": "vmess",
      "tag": "vmess-in",
      "settings": {
        "clients": [
          {
            "id": "36bfac8b-a9b4-47aa-b305-96f722bc4ae6",
            "level": 0,
            "email": "vmess@uunify.local"
          }
        ]
      },
      "streamSettings": {
        "network": "ws",
        "security": "tls",
        "tlsSettings": {
          "serverName": "server2.uunify.local",
          "certificates": [
            {
              "certificateFile": "/etc/xray/xray.crt",
              "keyFile": "/etc/xray/xray.key"
            }
          ]
        },
        "wsSettings": {
          "path": "/vmess-ws-path"
        }
      }
    },
    {
      "port": 445,
      "protocol": "trojan",
      "tag": "trojan-in",
      "settings": {
        "clients": [
          {
            "password": "zqFFbp7bJzt5brrI",
            "level": 0,
            "email": "trojan@uunify.local"
          }
        ]
      },
      "streamSettings": {
        "network": "tcp",
        "security": "tls",
        "tlsSettings": {
          "serverName": "server2.uunify.local",
          "certificates": [
            {
              "certificateFile": "/etc/xray/xray.crt",
              "keyFile": "/etc/xray/xray.key"
            }
          ]
        }
      }
    },
    {
      "port": 446,
      "protocol": "shadowsocks",
      "tag": "ss-in",
      "settings": {
        "clients": [
          {
            "method": "aes-256-gcm",
            "password": "yVBy64wx4fRUrmN2"
          }
        ],
        "network": "tcp,udp"
      }
    }
  ],
  "outbounds": [
    {
      "protocol": "socks",
      "settings": {
        "servers": [
          {
            "address": "127.0.0.1",
            "port": 9050
          }
        ]
      },
      "tag": "tor_out"
    },
    {
      "protocol": "freedom",
      "tag": "direct"
    }
  ],
  "routing": {
    "domainStrategy": "IPIfNonMatch",
    "rules": [
      {
        "type": "field",
        "inboundTag": ["vless-in", "vmess-in", "trojan-in", "ss-in"],
        "outboundTag": "tor_out"
      },
      {
        "type": "field",
        "port": "22",
        "outboundTag": "tor_out"
      },
      {
        "type": "field",
        "port": "443",
        "outboundTag": "tor_out"
      },
      {
        "type": "field",
        "ip": ["geoip:private"],
        "outboundTag": "direct"
      },
      {
        "type": "field",
        "domain": ["geosite:cn"],
        "outboundTag": "direct"
      }
    ]
  },
  "transport": {
    "mux": {
      "enabled": true,
      "concurrency": 8
    }
  }
}
XRAY_CONFIG_EOF

# Placeholder for Xray service management (e.g., systemd unit file creation)
echo "Xray configuration complete. UUID for server2 is 36bfac8b-a9b4-47aa-b305-96f722bc4ae6"
