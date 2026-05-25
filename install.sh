#!/bin/bash
# -------------------------------------------------------------------------
# DNSTT to SSH Server Auto Installer (One-Click)
# Supported OS: Ubuntu 20.04 / 22.04 / Debian 11
# -------------------------------------------------------------------------

# Color definitions for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
NC='\033[0m'

clear
echo -e "${GREEN}====================================================${NC}"
echo -e "${GREEN}     DNSTT + SSH Server Auto Installer Script        ${NC}"
echo -e "${GREEN}====================================================${NC}"

# Check Root Privileges
if [ "$EUID" -ne 0 ]; then
  echo -e "${RED}Error: ဘာသာစကား - Please run as root user! (sudo -i)${NC}"
  exit 1
fi

# 1. Update System and Install Dependencies
echo -e "${YELLOW}[1/4] Updating system and installing packages...${NC}"
apt update -y && apt upgrade -y
apt install -y wget curl git screen bind9-dnsutils OpenSSH-server golang

# 2. Configure SSH Server
echo -e "${YELLOW}[2/4] Configuring SSH Server...${NC}"
# Enable Password Authentication and Permit Root Login
sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin yes/g' /etc/ssh/sshd_config
sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/g' /etc/ssh/sshd_config
systemctl restart sshd

# 3. Download and Build DNSTT
echo -e "${YELLOW}[3/4] Downloading and building DNSTT...${NC}"
cd /usr/local/src
rm -rf dnstt
git clone https://www.bamsoftware.com/git/dnstt.git
cd dnstt/dnstt-server
go build

# Copy binary to global path
cp dnstt-server /usr/local/bin/dnstt-server
chmod +x /usr/local/bin/dnstt-server

# 4. Generate DNSTT Encryption Keys
echo -e "${YELLOW}[4/4] Generating DNSTT Crypto Keys...${NC}"
cd /usr/local/bin
rm -f server.key server.pub
dnstt-server -gen-key -key server.key -pub server.pub

# Display generated public key
PUB_KEY=$(cat server.pub)

clear
echo -e "${GREEN}====================================================${NC}"
echo -e "${GREEN}        INSTALLATION COMPLETED SUCCESSFULLY!        ${NC}"
echo -e "${GREEN}====================================================${NC}"
echo -e "${YELLOW}Your DNSTT Public Key is:${NC}"
echo -e "${GREEN}$PUB_KEY${NC}"
echo -e "${GREEN}====================================================${NC}"

# Input Domain Information from User
echo -e "${YELLOW}တပ်ဆင်မှုကို အပြီးသတ်ရန် အောက်ပါအချက်အလက်များကို ထည့်ပေးပါ:${NC}"
read -p "သင့်ရဲ့ NS (NameServer) Domain ကိုရိုက်ထည့်ပါ (ဥပမာ- ns.yourdomain.com): " NS_DOMAIN

if [ -z "$NS_DOMAIN" ]; then
    echo -e "${RED}Error: NS Domain မထည့်ခဲ့သောကြောင့် DNSTT Server မပွင့်ပါ။${NC}"
    exit 1
fi

# Start DNSTT Server in background using Screen (Listening on Port 5300)
# This will forward DNS traffic to localhost SSH (Port 22)
echo -e "${YELLOW}Starting DNSTT Server in background...${NC}"
screen -dmS dnstt-server dnstt-server -udp :5300 -pubkey server.pub -key server.key "$NS_DOMAIN" 127.0.0.1:22

# Configure iptables to forward standard DNS Port 53 to 5300
iptables -t nat -A PREROUTING -p udp --dport 53 -j REDIRECT --to-ports 5300
ip6tables -t nat -A PREROUTING -p udp --dport 53 -j REDIRECT --to-ports 5300

echo -e "${GREEN}DNSTT Server is now RUNNING on Port 53 and forwarding to SSH (Port 22)!${NC}"
echo -e "${YELLOW}ပြီးပါပြီ။ Client App (ဥပမာ- HTTP Custom / HTTP Injector) ထဲမှာ သုံးနိုင်ပါပြီ။${NC}"

