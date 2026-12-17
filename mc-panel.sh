#!/bin/bash

SERVER_DIR="$HOME/mc-server"
PLUGINS_DIR="$SERVER_DIR/plugins"
SERVICE_NAME="minecraft"

# رنگ‌ها
GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
PURPLE='\033[0;35m'
NC='\033[0m'

# بنر اختصاصی Tondarcraft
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
    echo -e "${CYAN}========================================================================${NC}"
}

# تابع کمکی: نصب/تبدیل به PaperMC فقط در صورت نیاز
ensure_paper() {
    if [ ! -d "$SERVER_DIR" ]; then
        echo -e "${RED}>> اول باید از گزینه 1 سرور ماینکرفت رو نصب کنی!${NC}"
        return 1
    fi

    if [ ! -f "$SERVER_DIR/.is_paper" ]; then
        echo -e "${YELLOW}>> سرور فعلی Paper نیست. در حال تبدیل خودکار به PaperMC...${NC}"
        sudo systemctl stop $SERVICE_NAME 2>/dev/null || true
        rm -f "$SERVER_DIR/server.jar"

        LATEST_VERSION=$(curl -s https://api.papermc.io/v2/projects/paper | jq -r '.versions[-1]')
        LATEST_BUILD=$(curl -s https://api.papermc.io/v2/projects/paper/versions/${LATEST_VERSION} | jq -r '.builds[-1]')
        JAR_NAME="paper-${LATEST_VERSION}-${LATEST_BUILD}.jar"
        DOWNLOAD_URL="https://api.papermc.io/v2/projects/paper/versions/${LATEST_VERSION}/builds/${LATEST_BUILD}/downloads/${JAR_NAME}"

        curl -sL -o "$SERVER_DIR/server.jar" "$DOWNLOAD_URL"
        touch "$SERVER_DIR/.is_paper"
        mkdir -p "$PLUGINS_DIR"
        echo -e "${GREEN}>> PaperMC نسخه ${LATEST_VERSION} با موفقیت جایگزین شد!${NC}"
    fi
    return 0
}

# تابع کمکی: دانلود آخرین نسخه پلاگین از Modrinth
install_modrinth_plugin() {
    local slug="$1"
    local display_name="$2"
    echo -e "${CYAN}>> در حال دانلود ${display_name}...${NC}"
    
    local url=$(curl -s "https://api.modrinth.com/v2/project/${slug}/version" | jq -r '[.[] | select(.loaders[] | contains("paper") or contains("spigot") or contains("bukkit"))][0].files[0].url')
    
    if [ "$url" == "null" ] || [ -z "$url" ]; then
        url=$(curl -s "https://api.modrinth.com/v2/project/${slug}/version" | jq -r '.[0].files[0].url')
    fi

    if [ "$url" != "null" ] && [ -n "$url" ]; then
        curl -sL -o "$PLUGINS_DIR/${slug}.jar" "$url"
        echo -e "${GREEN}>> ${display_name} با موفقیت نصب شد!${NC}"
    else
        echo -e "${RED}>> خطا در دانلود ${display_name}.${NC}"
    fi
}

# گزینه 1: نصب کامل سرور
install_server() {
    show_banner
    echo -e "${CYAN}>> در حال آپدیت سیستم و نصب Java 21...${NC}"
    sudo apt update && sudo apt upgrade -y
    sudo apt install -y openjdk-21-jre-headless curl jq ufw

    read -p "چقدر رم (به گیگ) اختصاص بدیم؟ (پیش‌فرض: 2): " RAM_GB
    RAM_GB=${RAM_GB:-2}
    read -p "پورت سرور؟ (پیش‌فرض: 25565): " MC_PORT
    MC_PORT=${MC_PORT:-25565}

    mkdir -p "$SERVER_DIR" "$PLUGINS_DIR"
    cd "$SERVER_DIR"

    echo -e "${CYAN}>> در حال دانلود آخرین نسخه PaperMC...${NC}"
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
java -Xms${RAM_GB}G -Xmx${RAM_GB}G -XX:+UseG1GC -XX:+ParallelRefProcEn

abled -XX:MaxGCPauseMillis=200 -XX:+UnlockExperimentalVMOptions -XX:+DisableExplicitGC -XX:+AlwaysPreTouch -jar server.jar --nogui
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
    echo -e "${GREEN}  سرور Tondarcraft با موفقیت نصب و روشن شد!${NC}"
    echo -e "  آی‌پی سرور: ${YELLOW}${SERVER_IP}:${MC_PORT}${NC}"
    echo -e "  نسخه بازی: ${YELLOW}${LATEST_VERSION}${NC} | حالت تی‌لانچر: فعال"
    echo -e "${GREEN}========================================================================${NC}"
    read -p "برای برگشت به منو Enter بزن..."
}

# گزینه 2: منوی نصب پلاگین‌ها
plugins_menu() {
    while true; do
        show_banner
        echo -e "${YELLOW}                  منوی نصب پلاگین‌ها (PaperMC)                  ${NC}"
        echo "------------------------------------------------------------------------"
        echo "  1) AuthMeReloaded   (امنیت و لاگین برای تی‌لانچر)"
        echo "  2) EssentialsX      (دستورات پایه: home, tpa, spawn)"
        echo "  3) ViaVersion       (ورود با نسخه‌های مختلف بازی)"
        echo "  4) LuckPerms        (مدیریت رنک و دسترسی‌ها)"
        echo "  5) SkinsRestorer    (نمایش اسکین روی تی‌لانچر)"
        echo -e "  ${YELLOW}6) نصب پکیج پیشنهادی (همه 5 پلاگین بالا یک‌جا!)${NC}"
        echo "  0) برگشت به منوی اصلی"
        echo "------------------------------------------------------------------------"
        read -p "انتخاب کن: " p_choice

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
                    echo -e "${GREEN}>> پکیج پیشنهادی نصب و سرور ریستارت شد!${NC}"
                fi
                ;;
            0) break ;;
            *) echo -e "${RED}گزینه نامعتبر!${NC}" ;;
        esac
        read -p "برای ادامه Enter بزن..."
    done
}

# منوی اصلی
while true; do
    show_banner
    echo "  1) نصب کامل سرور ماینکرفت (PaperMC + تنظیمات تی‌لانچر)"
    echo "  2) نصب پلاگین‌ها (تکی یا پکیج پیشنهادی)"
    echo "  3) دیدن کنسول زنده سرور (خروج با Ctrl+C)"
    echo "  4) ریستارت کردن سرور"
    echo "  5) خاموش کردن سرور"
    echo "  6) روشن کردن سرور"
    echo "  0) خروج"
    echo "------------------------------------------------------------------------"
    read -p "یک گزینه را انتخاب کن: " choice

    case $choice in
        1) install_server ;;
        2) plugins_menu ;;
        3) sudo journalctl -u $SERVICE_NAME -f ;;
        4) sudo systemctl restart $

SERVICE_NAME && echo -e "${GREEN}>> سرور ریستارت شد.${NC}" && sleep 2 ;;
        5) sudo systemctl stop $SERVICE_NAME && echo -e "${YELLOW}>> سرور خاموش شد.${NC}" && sleep 2 ;;
        6) sudo systemctl start $SERVICE_NAME && echo -e "${GREEN}>> سرور روشن شد.${NC}" && sleep 2 ;;
        0) exit 0 ;;
        *) echo -e "${RED}گزینه نامعتبر!${NC}" && sleep 1 ;;
    esac
done
