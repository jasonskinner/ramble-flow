#!/bin/sh
# Reads the team ID (the certificate's OU field) from your Apple Development certificate.
set -eu
cd "$(dirname "$0")/.."
if ! security find-identity -v -p codesigning | grep -q "Apple Development"; then
  echo "No valid Apple Development certificate found." >&2
  echo "Xcode > Settings > Accounts > add your Apple ID > Manage Certificates > + > Apple Development" >&2
  exit 1
fi
team=$(security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject -nameopt multiline \
  | sed -n 's/^ *organizationalUnitName *= *//p')
[ -n "$team" ] || { echo "Could not read a team ID from the certificate." >&2; exit 1; }
echo "DEVELOPMENT_TEAM = $team" > Config/Local.xcconfig
echo "Wrote Config/Local.xcconfig (team $team)"
