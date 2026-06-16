#!/bin/bash

# Bricht das Skript ab, wenn ein Fehler auftritt
set -e

echo "=== 🦆 Duck & Cover Auto-Deploy Script ==="

# Prüfen, ob wir im richtigen Verzeichnis sind
if [ ! -f pubspec.yaml ]; then
  echo "❌ Fehler: pubspec.yaml wurde nicht gefunden! Bitte führe das Skript aus dem Projektverzeichnis aus."
  exit 1
fi

# 1. Version aus pubspec.yaml auslesen
echo "🔄 Extrahiere Versionsnummer aus pubspec.yaml..."
VERSION=$(grep '^version:' pubspec.yaml | cut -d' ' -f2)
echo "✅ Gefundene Version: $VERSION"

# 2. lib/version.dart aktualisieren
echo "✍️ Aktualisiere lib/version.dart..."
cat <<EOF > lib/version.dart
// Generated file. Do not edit.
const String kAppVersion = '$VERSION';
EOF
echo "✅ lib/version.dart erfolgreich aktualisiert."

# 3. Flutter Web Release bauen
echo "🏗️ Kompiliere Flutter Web Release..."
flutter build web --release
echo "✅ Build erfolgreich abgeschlossen."

# 4. Firebase Hosting bereitstellen
echo "🚀 Starte Firebase Deployment..."
if command -v firebase &> /dev/null; then
  firebase deploy --only hosting
else
  echo "⚠️ Firebase CLI ('firebase') ist nicht direkt im Pfad auffindbar."
  echo "🔄 Versuche Bereitstellung über npx..."
  npx firebase-tools deploy --only hosting
fi

echo "🎉 Deployment abgeschlossen!"
echo "📍 Das Spiel ist jetzt live unter deiner Firebase Hosting Domain erreichbar."
