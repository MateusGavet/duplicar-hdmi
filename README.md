# duplicar-hdmi

Script simples para duplicar a tela do notebook no HDMI no Linux (X11/xrandr).

Útil quando você quer **espelhar** a tela (mesma imagem nas duas) em vez de estender, e também quando quer usar o monitor externo com a tampa do notebook fechada.

## Requisitos

- Linux com X11
- `xrandr` (pacote `x11-xserver-utils` no Debian/Ubuntu)

## Uso

```bash
./duplicar-hdmi.sh duplicar   # mesma imagem na tela interna e no HDMI (padrão)
./duplicar-hdmi.sh estender   # HDMI à direita da tela do notebook
./duplicar-hdmi.sh externo    # só o monitor externo (bom com a tampa fechada)
./duplicar-hdmi.sh interno    # só a tela do notebook
./duplicar-hdmi.sh auto       # duplica se houver HDMI conectado, senão usa só a interna
./duplicar-hdmi.sh status     # mostra as saídas detectadas
```

Se não existir uma resolução comum entre as duas telas, o script usa a resolução preferida do monitor externo e aplica escala na tela interna para a imagem ficar igual nas duas.

## Instalação

```bash
./install.sh --all
```

Isso instala o comando `duplicar-hdmi` em `~/.local/bin` e cria um atalho no menu.

## Funcionar com a tampa fechada

Por padrão, muitos notebooks suspendem ao fechar a tampa. Para manter o sistema ativo (por exemplo, usando só o monitor externo), instale a configuração do logind:

```bash
sudo ./install.sh --lid
```

Isso cria `/etc/systemd/logind.conf.d/99-lid-ignore.conf` com:

```ini
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
```

Depois você pode fechar a tampa e usar:

```bash
duplicar-hdmi externo
# ou
duplicar-hdmi duplicar
```

## Aplicar automaticamente ao plugar o HDMI (opcional)

```bash
sudo ./install.sh --udev
```

Instala uma regra udev que executa `duplicar-hdmi auto` quando um monitor é conectado/removido. Revise o usuário/caminho na regra se necessário.

## Dica no Cinnamon

Se o Cinnamon estiver resetando o layout, você também pode ajustar em:
**Configurações > Energia** e definir "Quando a tampa for fechada" para "Não fazer nada".
