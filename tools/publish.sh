#!/usr/bin/env bash
# Builds release APKs, uploads them to Supabase Storage (public bucket
# "downloads") and deploys the website to Firebase Hosting.
#
#   bash tools/publish.sh            # APKs + website
#   bash tools/publish.sh --site     # website only
#
# Needs: npx (Supabase CLI logged in, project linked), and for the website a
# Firebase login with access to qnow-77ce4 (`firebase login`), or
# GOOGLE_APPLICATION_CREDENTIALS pointing to a service-account key.
set -euo pipefail
cd "$(dirname "$0")/.."
REF=drkjmzbsvfnmwbwrddmk

if [[ "${1:-}" != "--site" ]]; then
  flutter build apk --release --split-per-abi \
    --android-project-arg=kotlin.compiler.execution.strategy=in-process
  OUT=build/app/outputs/flutter-apk
  for pair in "app-arm64-v8a-release.apk:qnow.apk" "app-armeabi-v7a-release.apk:qnow-armv7.apk"; do
    src="${pair%%:*}"; dst="${pair##*:}"
    # Storage refuses to overwrite: remove the old file first (ignore "not found").
    npx -y supabase@latest storage rm "ss:///downloads/$dst" --remote="$REF" --yes --experimental || true
    npx -y supabase@latest storage cp "$OUT/$src" "ss:///downloads/$dst" --remote="$REF" \
      --content-type application/vnd.android.package-archive --cache-control "max-age=300" --yes --experimental
  done
fi

firebase deploy --only hosting --project qnow-77ce4
