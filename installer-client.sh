#!/bin/bash
# Installe le bot WhatsApp d'un NOUVEAU salon (modèle Ariel) sur le VPS bots-shlomo.
# Ne touche à aucun bot existant (Chlomo, Ariel, Noa…).
#
# Usage (en root sur le VPS) :
#   GH_TOKEN=github_pat_xxx ADMIN_PASSWORD=motdepasse BOT_PHONE=05XXXXXXXX \
#   bash installer-client.sh <slug> <depot-github> [port]
#   ex. : bash installer-client.sh dana dana-barber
#
#  - GH_TOKEN : clé GitHub avec Contents Read/Write sur le dépôt du salon
#  - ADMIN_PASSWORD : mot de passe de l'utilisateur « bot » créé dans le panel du salon (onglet כללי)
#  - BOT_PHONE (facultatif) : numéro du bot → code d'appairage au lieu du QR
#  - WA_MODE=shared : formule Base, le salon passe par le numéro central BarberShops (pas de SIM, pas de QR)
set -e
SLUG="$1"; REPO="$2"; PORT="$3"
OWNER="${GH_OWNER:-chlomo111-bit}"
[ -z "$SLUG" ] || [ -z "$REPO" ] && { echo "usage : bash installer-client.sh <slug> <depot> [port]"; exit 1; }
DIR="/opt/bots/$SLUG"
if pm2 describe "$SLUG" >/dev/null 2>&1; then echo "❌ Un bot « $SLUG » existe déjà dans pm2 — rien n'a été touché."; exit 1; fi
if [ -f "$DIR/.env" ]; then echo "❌ $DIR/.env existe déjà — rien n'a été touché."; exit 1; fi

# port libre (8790 et +), sans prendre celui d'un autre bot
if [ -z "$PORT" ]; then
  PORT=8790
  while ss -ltn | awk '{print $4}' | grep -q ":$PORT$" || grep -qs "^PORT=$PORT$" /opt/bots/*/.env; do PORT=$((PORT+1)); done
fi

echo "== Nouveau bot salon : $SLUG (dépôt $OWNER/$REPO, port $PORT) =="
command -v node >/dev/null && command -v pm2 >/dev/null && command -v cloudflared >/dev/null || {
  echo "❌ Node / pm2 / cloudflared manquants : lancer d'abord le install-server.sh d'Ariel (installation de base du serveur)"; exit 1; }

mkdir -p "$DIR"; cd "$DIR"
BASE="https://raw.githubusercontent.com/$OWNER/$REPO/main/bot"
for f in bot.js package.json package-lock.json .env.example; do curl -fsSL "$BASE/$f" -o "$f"; done
npm ci --omit=dev --no-audit --no-fund --silent

cat > .env <<EOF
GH_TOKEN=${GH_TOKEN:-github_pat_A_REMPLIR}
GH_OWNER=$OWNER
GH_REPO=$REPO
ADMIN_USER=bot
ADMIN_PASSWORD=${ADMIN_PASSWORD:-}
PORT=$PORT
BOT_PHONE=${BOT_PHONE:-}
STATUS_PHONES=0536670760
WA_MODE=${WA_MODE:-}
EOF
chmod 600 .env

if [ -z "$GH_TOKEN" ] || [ -z "$ADMIN_PASSWORD" ]; then
  echo ""; echo "⚠️  Remplir GH_TOKEN et ADMIN_PASSWORD dans $DIR/.env puis :"
  echo "   cd $DIR && pm2 start bot.js --name $SLUG && pm2 save"; exit 0
fi

pm2 start bot.js --name "$SLUG" --cwd "$DIR" >/dev/null && pm2 save >/dev/null
echo ""
echo "✅ Bot « $SLUG » lancé (pm2, port $PORT)."
if [ "$WA_MODE" = "shared" ]; then
  [ -f /opt/bots/barbershops-admin/gateway.key ] || echo "⚠️  Le numéro central BarberShops n'est pas installé (/opt/bots/barbershops-admin) : le salon ne pourra pas envoyer de messages."
  echo "   Formule Base : le salon utilise le numéro BarberShops. Rien à scanner, c'est prêt."
else
  echo "   Connexion WhatsApp : panel du salon → onglet וואטסאפ (QR ou code), ou : pm2 logs $SLUG"
fi
