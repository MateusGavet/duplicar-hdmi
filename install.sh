#!/usr/bin/env bash
set -euo pipefail

# Instala o utilitário duplicar-hdmi no usuário atual.
# Por padrão instala em ~/.local/bin e cria um atalho no menu.

PREFIX="${HOME}/.local/bin"
APPS="${HOME}/.local/share/applications"
UDEV_RULE="/etc/udev/rules.d/90-duplicar-hdmi.rules"

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

instalar_binario() {
  mkdir -p "$PREFIX"
  install -m 0755 "$script_dir/duplicar-hdmi.sh" "$PREFIX/duplicar-hdmi"
  echo "Instalado: $PREFIX/duplicar-hdmi"
}

instalar_atalho() {
  mkdir -p "$APPS"
  cat > "$APPS/duplicar-hdmi.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Duplicar tela (HDMI)
Comment=Duplicar ou estender a tela no HDMI
Exec=${PREFIX}/duplicar-hdmi duplicar
Terminal=false
Icon=video-display
Categories=Settings;Utility;
DESKTOP
  echo "Atalho criado: $APPS/duplicar-hdmi.desktop"
}

instalar_udev() {
  if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    echo "Para instalar a regra udev, execute como root:"
    echo "  sudo $0 --udev"
    return 0
  fi
  cat > "$UDEV_RULE" <<'RULE'
# Ao conectar/desconectar HDMI, reaplica o modo automático para o usuário mateus.
# Ajuste o nome do usuário e o caminho do script se necessário.
ACTION=="change", SUBSYSTEM=="drm", ENV{DISPLAY}=":0", RUN+="/usr/bin/su - mateus -c '/home/mateus/.local/bin/duplicar-hdmi auto'"
RULE
  udevadm control --reload-rules || true
  echo "Regra udev instalada: $UDEV_RULE"
  echo "Obs.: ajuste o usuário/caminho na regra se o seu usuário não for 'mateus'."
}

instalar_config_tampa() {
  if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    echo "Para configurar o sistema para não suspender ao fechar a tampa, execute:"
    echo "  sudo $0 --lid"
    return 0
  fi
  mkdir -p /etc/systemd/logind.conf.d
  cat > /etc/systemd/logind.conf.d/99-lid-ignore.conf <<'CONF'
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
CONF
  systemctl restart systemd-logind
  echo "Configuração aplicada: /etc/systemd/logind.conf.d/99-lid-ignore.conf"
  echo "O notebook não vai suspender ao fechar a tampa."
}

uso() {
  cat <<USO
Uso: $0 [opções]

Opções:
  --bin      Instala apenas o script em ~/.local/bin (padrão)
  --desktop  Instala também o atalho no menu
  --udev     Instala regra udev para aplicar automaticamente ao plugar HDMI (requer root)
  --lid      Configura o sistema para não suspender ao fechar a tampa (requer root)
  --all      Instala binário + atalho (partes de usuário)
  --help     Mostra esta ajuda

Exemplos:
  $0 --all
  sudo $0 --lid
  sudo $0 --udev
USO
}

case "${1:---all}" in
  --bin) instalar_binario ;;
  --desktop) instalar_binario; instalar_atalho ;;
  --udev) instalar_udev ;;
  --lid) instalar_config_tampa ;;
  --all) instalar_binario; instalar_atalho ;;
  --help|-h) uso ;;
  *) uso; exit 1 ;;
esac
