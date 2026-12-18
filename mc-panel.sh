#!/bin/bash

SERVER_DIR="$HOME/mc-server"
PLUGINS_DIR="$SERVER_DIR/plugins"
SERVICE_NAME="minecraft"

# Colors
GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
PURPLE='\033[0;35m'
NC='\033[0m'

# Tondarcraft ASCII Banner
show_banner() {
    clear
    echo -e "${CYAN}"
    cat << "EOF"
  _____ ___  _   _ ____    _    ____   ____ ____      _    _____ _____ 
 |_   _/ _ \| \ | |  _ \  / \  |  _ \ / ___|  _ \    / \  |  ___|_   _|
   | || | | |  \| | | | |/ _ \ | |_) | |   | |_) |  / _ \ | |_    | |  
   | || |_| | |\  | |_| / ___ \|  _ <| |___|  _ <  / ___ \|  _|   | |  
   |_| \___/|_| \_|____/_/   \_\_| \_\\____|_| \_\/_/   \_\_|     |_|  
EOF
    echo -e "${NC}"
    echo -e "${PURPLE}          YouTube: youtube.com/@nimatondar${NC}"
    echo -e "${YELLOW}                  Version: v1.0.0${NC}"
    echo -e "${CYAN}========================================================================${NC}"
}

# Helper: Ensure PaperMC is installed only when needed
ensure_paper() {
    if [ ! -d "$SERVER_DIR" ]; then
        echo -e "${RED}>> Please install the Minecraft server first (Option 1)!${NC}"
        return 1
    fi

    if [ ! -f "$SERVER_DIR/.is_paper" ]; then
        echo -e "${YELLOW}>> Current server is not PaperMC. Converting automatically...${NC}"
        sudo systemctl stop $SERVICE_NAME 2>/dev/null || true
        rm -f "$SERVER_DIR/server.jar"

        LATEST_VERSION=$(curl -s https://api.papermc.io/v2/projects/paper | jq -r '.versions[-1]')
        LATEST_BUILD=$(curl -s https://api.papermc.io/v2/projects/paper/versions/${LATEST_VERSION} | jq -r '.builds[-1]')
        JAR_NAME="paper-${LATEST_VERSION}-${LATEST_BUILD}.jar"
        DOWNLOAD_URL="https://api.papermc.io/v2/projects/paper/versions/${LATEST_VERSION}/builds/${LATEST_BUILD}/downloads/${JAR_NAME}"

        curl -sL -o "$SERVER_DIR/server.jar" "$DOWNLOAD_URL"
        touch "$SERVER_DIR/.is_paper"
        mkdir -p "$PLUGINS_DIR"
        echo -e "${GREEN}>> PaperMC ${LATEST_VERSION} installed successfully!${NC}"
    fi
    return 0
}

# Helper: Download latest plugin from Modrinth API
install_modrinth_plugin() {
    local slug="$1"
    local display_name="$2"
    echo -e "${CYAN}>> Downloading ${display_name}...${NC}"
    
    local url=$(curl -s "https://api.modrinth.com/v2/project/${slug}/version" | jq -r '[.[] | select(.loaders[] | contains("paper") or contains("spigot") or contains("bukkit"))][0].files[0].url')
    
    if [ "$url" == "null" ] || [ -z "$url" ]; then
        url=$(curl -s "https://api.modrinth.com/v2/project/${slug}/version" | jq -r '.[0].files[0].url')
    fi

    if [ "$url" != "null" ] && [ -n "$url" ]; then
        curl -sL -o "$PLUGINS_DIR/${slug}.jar" "$url"
        echo -e "${GREEN}>> ${display_name} installed successfully!${NC}"
    else
        echo -e "${RED}>> Failed to download ${display_name}.${NC}"
    fi
}

# Option 1: Install Minecraft Server
install_server() {
    show_banner
    echo -e "${CYAN}>> Updating system and installing Java 21...${NC}"
    sudo apt update && sudo apt upgrade -y
    sudo apt install -y openjdk-21-jre-headless curl jq ufw

    read -p "Enter RAM allocation in GB (default: 2): " RAM_GB
    RAM_GB=${RAM_GB:-2}
    read -p "Enter server port (default: 25565): " MC_PORT
    MC_PORT=${MC_PORT:-25565}

    mkdir -p "$SERVER_DIR" "$PLUGINS_DIR"
    cd "$SERVER_DIR"

    echo -e "${CYAN}>> Downloading latest PaperMC...${NC}"
    LATEST_VERSION=$(curl -s https://api.papermc.io/v2/projects/paper | jq -r '.versions[-1]')
    LATEST_BUILD=$(curl -s https://api.papermc.io/v2/projects/paper/versions/${LATEST_VERSION} | jq -r '.builds[-1]')
    JAR_NAME="paper-${LATEST_VERSION}-${LATEST_BUILD}.jar"
    curl -sL -o server.jar "https://api.papermc.io/v2/projects/paper/versions/${LATEST_VERSION}/builds/${LATEST_BUILD}/downloads/${JAR_NAME}"
    touch "$SERVER_DIR/.is_paper"

    echo "eula=true" > eula.txt
    cat <<EOF > server.properties
server-port=${MC_PORT}
online-mode=false
enable-command-block=true
motd=Tondarcraft Minecraft Server
difficulty=normal
max-players=20
view-distance=8
EOF

    cat <<EOF > start.sh
#!/bin/bash
java -Xms${RAM_GB}G -Xmx${RAM_GB}G -XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=200 -XX:+UnlockExperimentalVMOptions -XX:+DisableExplicitGC -XX:+AlwaysPreTouch -jar server.jar --nogui
EOF
    chmod +x start.sh

    sudo bash -c "cat <<EOF > /etc/systemd/system/${SERVICE_NAME}.service
[Unit]
Description=Tondarcraft Minecraft Server
After=network.target

[Service]
User=$USER
WorkingDirectory=$SERVER_DIR
ExecStart=/bin/bash $SERVER_DIR/start.sh
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF"

    sudo ufw allow 22/tcp >/dev/null 2>&1
    sudo ufw allow ${MC_PORT}/tcp >/dev/null 2>&1
    sudo ufw --force enable >/dev/null 2>&1

    sudo systemctl daemon-reload
    sudo systemctl enable $SERVICE_NAME
    sudo systemctl start $SERVICE_NAME

    SERVER_IP=$(curl -s ifconfig.me)
    echo -e "${GREEN}========================================================================${NC}"
    echo -e "${GREEN}  Tondarcraft server installed and started successfully!${NC}"
    echo -e "  Server IP: ${YELLOW}${SERVER_IP}:${MC_PORT}${NC}"
    echo -e "  Version:   ${YELLOW}${LATEST_VERSION}${NC} | Cracked Mode (TLauncher): Enabled"
    echo -e "${GREEN}========================================================================${NC}"
    read -p "Press Enter to return to the main menu..."
}

# Option 2: Plugins Menu
plugins_menu() {
    while true; do
        show_banner
        echo -e "${YELLOW}                     Plugins Menu (PaperMC)                     ${NC}"
        echo "------------------------------------------------------------------------"
        echo "  1) AuthMeReloaded   (Login security for cracked/TLauncher)"
        echo "  2) EssentialsX      (Core commands: home, tpa, spawn)"
        echo "  3) ViaVersion       (Join from different game versions)"
        echo "  4) LuckPerms        (Ranks and permissions management)"
        echo "  5) SkinsRestorer    (Show skins on cracked servers)"
        echo -e "  ${YELLOW}6) Install Recommended Pack (All 5 plugins at once!)${NC}"
        echo "  0) Back to Main Menu"
        echo "------------------------------------------------------------------------"
        read -p "Select an option: " p_choice

        case $p_choice in
            1) ensure_paper && install_modrinth_plugin "authmereloaded" "AuthMeReloaded" && sudo systemctl restart $SERVICE_NAME ;;
            2) ensure_paper && install_modrinth_plugin "essentialsx" "EssentialsX" && sudo systemctl restart $SERVICE_NAME ;;
            3) ensure_paper && install_modrinth_plugin "viaversion" "ViaVersion" && sudo systemctl restart $SERVICE_NAME ;;
            4) ensure_paper && install_modrinth_plugin "luckperms" "LuckPerms" && sudo systemctl restart $SERVICE_NAME ;;
            5) ensure_paper && install_modrinth_plugin "skinsrestorer" "SkinsRestorer" && sudo systemctl restart $SERVICE_NAME ;;
            6)
                if ensure_paper; then
                    install_modrinth_plugin "authmereloaded" "AuthMeReloaded"
                    install_modrinth_plugin "essentialsx" "EssentialsX"
                    install_modrinth_plugin "viaversion" "ViaVersion"
                    install_modrinth_plugin "luckperms" "LuckPerms"
                    install_modrinth_plugin "skinsrestorer" "SkinsRestorer"
                    sudo systemctl restart $SERVICE_NAME
                    echo -e "${GREEN}>> Recommended pack installed and server restarted!${NC}"
                fi
                ;;
            0) break ;;
            *) echo -e "${RED}Invalid option!${NC}" ;;
        esac
        read -p "Press Enter to continue..."
    done
}

# Main Menu
while true; do
    show_banner
    echo "  1) Install Minecraft Server (PaperMC + Cracked Mode)"
    echo "  2) Install Plugins (Single or Recommended Pack)"
    echo "  3) View Live Server Console (Press Ctrl+C to exit)"
    echo "  4) Restart Server"
    echo "  5) Stop Server"
    echo "  6) Start Server"
    echo "  0) Exit"
    echo "------------------------------------------------------------------------"
    read -p "Select an option: " choice

    case $choice in
        1) install_server ;;
        2) plugins_menu ;;
        3) sudo journalctl -u $SERVICE_NAME -f ;;
        4) sudo systemctl restart $SERVICE_NAME && echo -e "${GREEN}>> Server restarted.${NC}" && sleep 2 ;;
        5) sudo systemctl stop $SERVICE_NAME && echo -e "${YELLOW}>> Server stopped.${NC}" && sleep 2 ;;
        6) sudo systemctl start $SERVICE_NAME && echo -e "${GREEN}>> Server started.${NC}" && sleep 2 ;;
        0) exit 0 ;;
        *) echo -e "${RED}Invalid option!${NC}" && sleep 1 ;;
    esac
done
