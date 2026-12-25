#!/bin/bash

SERVER_DIR="$HOME/mc-server"
PLUGINS_DIR="$SERVER_DIR/plugins"
SERVICE_NAME="minecraft"

MODRINTH_API="https://api.modrinth.com/v2"
USER_AGENT="Tondarcraft/1.1.0 (https://github.com/Nimatondar/Tondarcraft)"
DETECTED_MC_VER=""

# Colors
GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
PURPLE='\033[0;35m'
NC='\033[0m'

# Recommended Pack for a complete PaperMC server
# Format: "modrinth_slug|Display Name"
RECOMMENDED_PLUGINS=(
    "authmereloaded|AuthMeReloaded"
    "essentialsx|EssentialsX"
    "luckperms|LuckPerms"
    "skinsrestorer|SkinsRestorer"
    "viaversion|ViaVersion"
    "viabackwards|ViaBackwards"
    "vault|Vault"
    "chunky|Chunky"
    "coreprotect|CoreProtect"
)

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
    echo -e "${YELLOW}                  Version: v1.1.0${NC}"
    echo -e "${CYAN}========================================================================${NC}"
}

# Helper: Ensure curl and jq are installed
ensure_plugin_deps() {
    local missing=()
    command -v curl >/dev/null 2>&1 || missing+=(curl)
    command -v jq >/dev/null 2>&1 || missing+=(jq)
    if (( ${#missing[@]} > 0 )); then
        echo -e "${YELLOW}>> Installing required tools: ${missing[*]}...${NC}"
        sudo apt update -qq && sudo apt install -y -qq "${missing[@]}"
    fi
}

# Helper: URL-encode query strings safely via jq
urlencode() {
    jq -rn --arg s "$1" '$s | @uri'
}

# Helper: Silently detect Minecraft version from PaperMC's version_history.json
detect_mc_version() {
    DETECTED_MC_VER=""
    if [ -f "$SERVER_DIR/version_history.json" ]; then
        local raw_ver
        raw_ver=$(jq -r '.currentVersion // empty' "$SERVER_DIR/version_history.json" 2>/dev/null)
        if [[ "$raw_ver" =~ MC:[[:space:]]*([0-9]+\.[0-9]+(\.[0-9]+)?) ]]; then
            DETECTED_MC_VER="${BASH_REMATCH[1]}"
        elif [[ "$raw_ver" =~ ([0-9]+\.[0-9]+(\.[0-9]+)?) ]]; then
            DETECTED_MC_VER="${BASH_REMATCH[1]}"
        fi
    fi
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

        ensure_plugin_deps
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

# Helper: Download a .jar safely and verify it is a real ZIP/JAR archive
download_jar_url() {
    local url="$1"
    local filename="${2:-}"
    mkdir -p "$PLUGINS_DIR"

    if [ -z "$filename" ]; then
        filename=$(basename "${url%%\?*}")
    fi

    # Sanitize filename and ensure .jar extension
    filename=$(echo "$filename" | tr -cd 'A-Za-z0-9._-')
    if [ -z "$filename" ] || [ "$filename" = ".jar" ]; then
        filename="custom-plugin-$(date +%s).jar"
    elif [[ "$filename" != *.jar ]]; then
        filename="${filename}.jar"
    fi

    local tmp_file
    tmp_file=$(mktemp) || return 1

    if ! curl -fSL -A "$USER_AGENT" --retry 2 --connect-timeout 15 -o "$tmp_file" "$url"; then
        rm -f "$tmp_file"
        echo -e "${RED}>> Download failed from URL.${NC}"
        return 1
    fi

    # Verify ZIP/JAR magic bytes (PK -> 504b) so HTML error pages aren't saved as plugins
    local magic
    magic=$(od -An -tx1 -N2 "$tmp_file" 2>/dev/null | tr -d ' \n')
    if [ ! -s "$tmp_file" ] || [ "$magic" != "504b" ]; then
        rm -f "$tmp_file"
        echo -e "${RED}>> Error: Downloaded file is not a valid .jar archive.${NC}"
        return 1
    fi

    mv -f "$tmp_file" "$PLUGINS_DIR/$filename"
    chmod 644 "$PLUGINS_DIR/$filename"
    echo -e "${GREEN}>> Saved as plugins/${filename}${NC}"
    return 0
}

# Helper: Download plugin from Modrinth API (supports optional version ref)
install_modrinth_plugin() {
    local slug="$1"
    local display_name="${2:-$slug}"
    local ver_ref="${3:-}"
    local loaders_enc gv_enc raw_json="" version_json=""

    echo -e "${CYAN}>> Downloading ${display_name}...${NC}"

    if [ -n "$ver_ref" ]; then
        version_json=$(curl -sfL -A "$USER_AGENT" --connect-timeout 15 \
            "${MODRINTH_API}/project/${slug}/version/${ver_ref}") || version_json=""
        if ! jq -e 'type == "object" and (.files | type == "array") and (.files | length > 0)' >/dev/null 2>&1 <<< "$version_json"; then
            echo -e "${RED}>> Failed to find version '${ver_ref}' for ${display_name} on Modrinth.${NC}"
            return 1
        fi
    else
        loaders_enc=$(urlencode '["paper","purpur","spigot","bukkit"]')

        if [ -n "$DETECTED_MC_VER" ]; then
            gv_enc=$(urlencode "[\"${DETECTED_MC_VER}\"]")
            raw_json=$(curl -sfL -A "$USER_AGENT" --connect-timeout 15 \
                "${MODRINTH_API}/project/${slug}/version?loaders=${loaders_enc}&game_versions=${gv_enc}") || raw_json=""
        fi

        # Fallback: latest Paper/Purpur/Spigot/Bukkit build if exact MC version wasn't matched
        if ! jq -e 'type == "array" and length > 0' >/dev/null 2>&1 <<< "$raw_json"; then
            if [ -n "$DETECTED_MC_VER" ]; then
                echo -e "${YELLOW}>> No exact match for MC ${DETECTED_MC_VER}; trying latest compatible build...${NC}"
            fi
            raw_json=$(curl -sfL -A "$USER_AGENT" --connect-timeout 15 \
                "${MODRINTH_API}/project/${slug}/version?loaders=${loaders_enc}") || raw_json=""
        fi

        # Final fallback: latest version array if loaders aren't tagged
        if ! jq -e 'type == "array" and length > 0' >/dev/null 2>&1 <<< "$raw_json"; then
            raw_json=$(curl -sfL -A "$USER_AGENT" --connect-timeout 15 \
                "${MODRINTH_API}/project/${slug}/version") || raw_json=""
        fi

        if ! jq -e 'type == "array" and length > 0' >/dev/null 2>&1 <<< "$raw_json"; then
            echo -e "${RED}>> Failed to find ${display_name} (${slug}) on Modrinth.${NC}"
            return 1
        fi

        # Prefer latest stable release; otherwise fall back to latest available build
        version_json=$(jq -c '([.[] | select(.version_type == "release")][0] // .[0]) // empty' <<< "$raw_json")
    fi

    local file_url ver_num
    ver_num=$(jq -r '.version_number // "unknown"' <<< "$version_json")
    file_url=$(jq -r '([.files[] | select(.primary == true)][0] // .files[0]).url // empty' <<< "$version_json")

    if [ -z "$file_url" ] || [ "$file_url" = "null" ]; then
        echo -e "${RED}>> No downloadable file found for ${display_name}.${NC}"
        return 1
    fi

    echo -e "${CYAN}>> Selected version: ${ver_num}${NC}"
    if download_jar_url "$file_url" "${slug,,}.jar"; then
        echo -e "${GREEN}>> ${display_name} installed successfully!${NC}"
        return 0
    else
        echo -e "${RED}>> Failed to download ${display_name}.${NC}"
        return 1
    fi
}

# Helper: Install the full Recommended Pack
install_recommended_pack() {
    ensure_plugin_deps
    detect_mc_version

    local ok=0 fail=0 failed_list=()
    echo -e "${CYAN}>> Installing Recommended Pack (${#RECOMMENDED_PLUGINS[@]} plugins)...${NC}"
    if [ -n "$DETECTED_MC_VER" ]; then
        echo -e "${CYAN}>> Detected Server MC Version: ${DETECTED_MC_VER}${NC}"
    fi

    for entry in "${RECOMMENDED_PLUGINS[@]}"; do
        local slug name
        IFS='|' read -r slug name <<< "$entry"
        echo "------------------------------------------------------------------------"
        if install_modrinth_plugin "$slug" "$name"; then
            ok=$((ok + 1))
        else
            fail=$((fail + 1))
            failed_list+=("$name")
        fi
    done

    echo "========================================================================"
    echo -e "${GREEN}>> Summary: ${ok} installed${NC} | ${RED}${fail} failed${NC}"
    if (( fail > 0 )); then
        echo -e "${YELLOW}>> Failed: ${failed_list[*]}${NC}"
        echo -e "${YELLOW}>> You can install these manually using Option 7 (Custom Plugin).${NC}"
    fi

    (( ok > 0 )) && return 0 || return 1
}

# Helper: Search Modrinth by plugin name and let user pick one to install
search_and_install_modrinth() {
    local query="$1"
    local q_enc facets_enc results count

    q_enc=$(urlencode "$query")
    facets_enc=$(urlencode '[["project_type:plugin"],["categories:paper","categories:purpur","categories:spigot","categories:bukkit"]]')

    echo -e "${CYAN}>> Searching Modrinth for '${query}'...${NC}"
    results=$(curl -sfL -A "$USER_AGENT" --connect-timeout 15 \
        "${MODRINTH_API}/search?query=${q_enc}&limit=8&facets=${facets_enc}") || {
        echo -e "${RED}>> Failed to connect to Modrinth API.${NC}"
        return 1
    }

    count=$(jq '.hits | length' 2>/dev/null <<< "$results")
    if [ -z "$count" ] || ! [[ "$count" =~ ^[0-9]+$ ]] || [ "$count" -eq 0 ]; then
        echo -e "${YELLOW}>> No matching plugins found on Modrinth for '${query}'.${NC}"
        echo -e "${YELLOW}>> Tip: Paste the Modrinth plugin URL or a direct .jar link instead.${NC}"
        return 1
    fi

    echo ""
    echo -e "${YELLOW}Search Results:${NC}"
    echo "------------------------------------------------------------------------"
    jq -r '.hits | to_entries[] | "  \(.key + 1)) \(.value.title) [\(.value.slug)] — \(.value.downloads) downloads\n     \((.value.description // "") | gsub("[\r\n]+"; " ") | .[0:75])"' <<< "$results"
    echo "  0) Cancel"
    echo "------------------------------------------------------------------------"

    local choice
    read -rp "Select plugin number (0-${count}): " choice
    if [[ ! "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -eq 0 ] || [ "$choice" -gt "$count" ]; then
        echo -e "${YELLOW}>> Cancelled.${NC}"
        return 2
    fi

    local chosen_slug chosen_title
    chosen_slug=$(jq -r --argjson idx "$((choice - 1))" '.hits[$idx].slug' <<< "$results")
    chosen_title=$(jq -r --argjson idx "$((choice - 1))" '.hits[$idx].title' <<< "$results")

    install_modrinth_plugin "$chosen_slug" "$chosen_title"
}

# Helper: Custom plugin installer (search by name, Modrinth URL, or direct .jar URL)
# Returns: 0 = installed, 1 = failed, 2 = cancelled
install_custom_plugin() {
    ensure_plugin_deps
    detect_mc_version

    echo ""
    echo -e "${YELLOW}              Custom Plugin Installer (Modrinth / Direct)              ${NC}"
    echo "------------------------------------------------------------------------"
    echo "  You can enter any of the following:"
    echo "   • Plugin name (e.g. WorldEdit, TAB, Geyser)"
    echo "   • Modrinth URL (e.g. https://modrinth.com/plugin/chunky)"
    echo "   • Modrinth version URL (.../plugin/<slug>/version/<ver>)"
    echo "   • Direct .jar link (e.g. from GitHub Releases / CDN)"
    echo "------------------------------------------------------------------------"
    if [ -n "$DETECTED_MC_VER" ]; then
        echo -e "  Detected Server MC Version: ${CYAN}${DETECTED_MC_VER}${NC}"
    fi
    read -rp "Enter plugin name or URL (press Enter to cancel): " input

    # Trim leading/trailing whitespace
    input="${input#"${input%%[![:space:]]*}"}"
    input="${input%"${input##*[![:space:]]}"}"

    if [ -z "$input" ]; then
        echo -e "${YELLOW}>> Cancelled.${NC}"
        return 2
    fi

    local re_modrinth='^https?://(www\.)?modrinth\.com/(plugin|mod)/([^/?#]+)(/version/([^/?#]+))?'

    if [[ "$input" =~ $re_modrinth ]]; then
        local slug="${BASH_REMATCH[3]}"
        local ver_ref="${BASH_REMATCH[5]:-}"
        install_modrinth_plugin "$slug" "$slug" "$ver_ref"
        return $?
    elif [[ "$input" =~ ^https?:// ]]; then
        echo -e "${CYAN}>> Downloading directly from URL...${NC}"
        download_jar_url "$input"
        return $?
    else
        search_and_install_modrinth "$input"
        return $?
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
        echo -e "  ${YELLOW}6) Install Recommended Pack (9 essential plugins for PaperMC)${NC}"
        echo -e "  ${CYAN}7) Custom Plugin (Search by name / Modrinth URL / Direct .jar)${NC}"
        echo "  0) Back to Main Menu"
        echo "------------------------------------------------------------------------"
        read -p "Select an option: " p_choice

        case $p_choice in
            1) ensure_paper && ensure_plugin_deps && detect_mc_version && install_modrinth_plugin "authmereloaded" "AuthMeReloaded" && sudo systemctl restart $SERVICE_NAME ;;
            2) ensure_paper && ensure_plugin_deps && detect_mc_version && install_modrinth_plugin "essentialsx" "EssentialsX" && sudo systemctl restart $SERVICE_NAME ;;
            3) ensure_paper && ensure_plugin_deps && detect_mc_version && install_modrinth_plugin "viaversion" "ViaVersion" && sudo systemctl restart $SERVICE_NAME ;;
            4) ensure_paper && ensure_plugin_deps && detect_mc_version && install_modrinth_plugin "luckperms" "LuckPerms" && sudo systemctl restart $SERVICE_NAME ;;
            5) ensure_paper && ensure_plugin_deps && detect_mc_version && install_modrinth_plugin "skinsrestorer" "SkinsRestorer" && sudo systemctl restart $SERVICE_NAME ;;
            6)
                if ensure_paper && install_recommended_pack; then
                    sudo systemctl restart $SERVICE_NAME
                    echo -e "${GREEN}>> Server restarted to load the recommended plugins!${NC}"
                fi
                ;;
            7)
                if ensure_paper; then
                    install_custom_plugin
                    if [ $? -eq 0 ]; then
                        sudo systemctl restart $SERVICE_NAME
                        echo -e "${GREEN}>> Server restarted to load the new plugin!${NC}"
                    fi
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
    echo "  2) Install Plugins (Single, Recommended Pack, or Custom)"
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
