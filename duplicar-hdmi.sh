#!/usr/bin/env bash
set -euo pipefail

# Duplica a tela do notebook em uma saída HDMI (ou DisplayPort externa).
# Uso:
#   duplicar-hdmi.sh [duplicar|estender|externo|interno|auto|status]
#
# Modos:
#   duplicar  - mesma imagem nas duas telas (padrão)
#   estender  - HDMI ao lado direito da tela interna
#   externo   - somente a tela externa (útil com a tampa fechada)
#   interno   - somente a tela do notebook
#   auto      - duplica se houver HDMI conectado, senão usa só a interna
#   status    - mostra as saídas detectadas

modo="${1:-duplicar}"

log() { printf '%s\n' "$*" >&2; }
erro() { log "Erro: $*"; exit 1; }

command -v xrandr >/dev/null 2>&1 || erro "xrandr não encontrado. Instale o pacote x11-xserver-utils."

# Garante acesso ao display quando executado fora da sessão gráfica (ex.: udev).
exportar_display() {
  if [[ -n "${DISPLAY:-}" ]]; then
    return 0
  fi
  local uid user runtime
  uid="$(id -u)"
  user="$(id -un)"
  runtime="/run/user/${uid}"
  export DISPLAY=":0"
  export XAUTHORITY="${XAUTHORITY:-/home/${user}/.Xauthority}"
  export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=${runtime}/bus}"
}

exportar_display

saida_interna() {
  xrandr --query | awk '/ connected/{print $1}' | grep -E '^(eDP|LVDS|DSI)' | head -n1
}

saida_externa() {
  # Prefere HDMI conectado; se não houver, pega o primeiro conector externo conectado.
  local hdmi dp
  hdmi="$(xrandr --query | awk '/ connected/{print $1}' | grep -E '^HDMI' | head -n1 || true)"
  if [[ -n "$hdmi" ]]; then
    printf '%s\n' "$hdmi"
    return 0
  fi
  dp="$(xrandr --query | awk '/ connected/{print $1}' | grep -E '^(DP|DisplayPort|USB-C)' | grep -v '^eDP' | head -n1 || true)"
  if [[ -n "$dp" ]]; then
    printf '%s\n' "$dp"
    return 0
  fi
  return 1
}

resolucao_preferida() {
  # Melhor modo marcado com + (preferido) ou o primeiro modo disponível.
  local saida="$1"
  local pref
  pref="$(xrandr --query | awk -v out="$saida" '
    $1==out {found=1; next}
    found && /^[A-Za-z]/ {found=0}
    found && $0 ~ /[0-9]+x[0-9]+/ {
      for(i=1;i<=NF;i++) if ($i ~ /[0-9]+x[0-9]+/) {mode=$i; break}
      if ($0 ~ /\+/) {print mode; exit}
      if (first=="") first=mode
    }
    END {if (first!="") print first}
  ')"
  printf '%s\n' "$pref"
}

resolucao_comum() {
  # Primeira resolução (maior primeiro por aparição do xrandr) presente nas duas saídas.
  local a="$1" b="$2"
  local modos_a modos_b m
  modos_a="$(xrandr --query | awk -v out="$a" '
    $1==out {found=1; next}
    found && /^[A-Za-z]/ {found=0}
    found && /[0-9]+x[0-9]+/ {for(i=1;i<=NF;i++) if ($i ~ /^[0-9]+x[0-9]+$/) print $i}
  ')"
  modos_b="$(xrandr --query | awk -v out="$b" '
    $1==out {found=1; next}
    found && /^[A-Za-z]/ {found=0}
    found && /[0-9]+x[0-9]+/ {for(i=1;i<=NF;i++) if ($i ~ /^[0-9]+x[0-9]+$/) print $i}
  ')"
  while IFS= read -r m; do
    [[ -z "$m" ]] && continue
    if grep -Fxq "$m" <<<"$modos_b"; then
      printf '%s\n' "$m"
      return 0
    fi
  done <<<"$modos_a"
  return 1
}

modo_status() {
  log "Saídas detectadas:"
  xrandr --query | awk '/connected/{print "  " $0}'
  local interna externa
  interna="$(saida_interna || true)"
  externa="$(saida_externa || true)"
  log ""
  log "Tela interna: ${interna:-não encontrada}"
  log "Tela externa: ${externa:-não encontrada}"
}

modo_interno() {
  local interna externa
  interna="$(saida_interna || true)"
  [[ -n "$interna" ]] || erro "tela interna não encontrada."
  externa="$(saida_externa || true)"
  if [[ -n "$externa" ]]; then
    xrandr --output "$externa" --off --output "$interna" --auto --primary --scale 1x1 --panning 0x0 --pos 0x0
  else
    xrandr --output "$interna" --auto --primary --scale 1x1 --panning 0x0 --pos 0x0
  fi
  log "Ativa apenas a tela interna ($interna)."
}

modo_externo() {
  local interna externa modo_ext
  interna="$(saida_interna || true)"
  externa="$(saida_externa || true)"
  [[ -n "$externa" ]] || erro "nenhuma tela externa conectada (HDMI/DP)."
  modo_ext="$(resolucao_preferida "$externa")"
  if [[ -n "$interna" ]]; then
    if [[ -n "$modo_ext" ]]; then
      xrandr --output "$interna" --off --output "$externa" --mode "$modo_ext" --primary --scale 1x1 --panning 0x0 --pos 0x0
    else
      xrandr --output "$interna" --off --output "$externa" --auto --primary --scale 1x1 --panning 0x0 --pos 0x0
    fi
  else
    xrandr --output "$externa" --auto --primary --scale 1x1 --panning 0x0 --pos 0x0
  fi
  log "Ativa apenas a tela externa ($externa)${modo_ext:+ em $modo_ext}."
}

modo_duplicar() {
  local interna externa modo_comum modo_ext modo_int
  interna="$(saida_interna || true)"
  externa="$(saida_externa || true)"
  [[ -n "$interna" ]] || erro "tela interna não encontrada."
  [[ -n "$externa" ]] || erro "nenhuma tela externa conectada (HDMI/DP)."

  modo_comum="$(resolucao_comum "$interna" "$externa" || true)"
  if [[ -n "$modo_comum" ]]; then
    # Reseta escala/transform para evitar erros ao trocar de modo.
    xrandr --output "$interna" --scale 1x1 --transform none --output "$externa" --scale 1x1 --transform none 2>/dev/null || true
    xrandr --output "$interna" --primary --mode "$modo_comum" --pos 0x0 \
           --output "$externa" --mode "$modo_comum" --pos 0x0 --same-as "$interna"
    log "Telas duplicadas em ${modo_comum} ($interna = $externa)."
    return 0
  fi

  # Sem resolução comum: usa a resolução preferida da externa e escala a interna para caber.
  modo_ext="$(resolucao_preferida "$externa")"
  modo_int="$(resolucao_preferida "$interna")"
  [[ -n "$modo_ext" ]] || modo_ext="1920x1080"
  [[ -n "$modo_int" ]] || modo_int="1366x768"

  local ext_w ext_h int_w int_h
  ext_w="${modo_ext%x*}"; ext_h="${modo_ext#*x}"
  int_w="${modo_int%x*}"; int_h="${modo_int#*x}"

  # Calcula escala para a tela interna preencher a externa (mantém proporção pelo maior fator).
  local scale
  scale="$(awk -v ew="$ext_w" -v eh="$ext_h" -v iw="$int_w" -v ih="$int_h" 'BEGIN{
    sx=ew/iw; sy=eh/ih; s=(sx>sy)?sx:sy; printf "%.6f", s
  }')"

  xrandr --output "$interna" --scale 1x1 --transform none --output "$externa" --scale 1x1 --transform none 2>/dev/null || true
  xrandr --output "$externa" --primary --mode "$modo_ext" --pos 0x0 \
         --output "$interna" --mode "$modo_int" --pos 0x0 --scale "${scale}x${scale}" --same-as "$externa"
  log "Telas duplicadas (sem resolução comum). Externa: ${modo_ext}, interna: ${modo_int} com escala ${scale}."
}

modo_estender() {
  local interna externa
  interna="$(saida_interna || true)"
  externa="$(saida_externa || true)"
  [[ -n "$interna" ]] || erro "tela interna não encontrada."
  [[ -n "$externa" ]] || erro "nenhuma tela externa conectada (HDMI/DP)."
  xrandr --output "$interna" --auto --primary --scale 1x1 --panning 0x0 --pos 0x0          --output "$externa" --auto --scale 1x1 --panning 0x0 --right-of "$interna"
  log "Tela estendida: $externa à direita de $interna."
}

case "$modo" in
  duplicar|mirror)  modo_duplicar ;;
  estender|extend)  modo_estender ;;
  externo|external) modo_externo ;;
  interno|internal) modo_interno ;;
  auto)
    if saida_externa >/dev/null 2>&1; then modo_duplicar; else modo_interno; fi
    ;;
  status) modo_status ;;
  -h|--help|help)
    sed -n '2,20p' "$0"
    ;;
  *)
    erro "modo inválido: $modo (use duplicar|estender|externo|interno|auto|status)"
    ;;
esac
