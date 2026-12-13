#!/bin/bash
# Contrôle de syntaxe de chaque programme .bas par le compilateur officiel du PICAXE indiqué en tête du nom de fichier
cd "$(dirname "$0")"
COMP="$1"; RES="$2"; mkdir -p "$RES"
ok=0; ko=0
for f in *.bas; do
  puce="${f%%_*}"
  exe=$(find "$COMP" -type f -iname "picaxe${puce}" | head -1)
  if [ -z "$exe" ]; then echo "$f : compilateur picaxe${puce} introuvable" | tee -a "$RES/resume.txt"; ko=$((ko+1)); continue; fi
  chmod +x "$exe"
  cp "$f" /tmp/essai.bas; sed -i 's/\r$//' /tmp/essai.bas
  sortie=$(cd /tmp && timeout 60 "$exe" -s essai.bas 2>&1); code=$?
  err=$(cat /tmp/essai.err 2>/dev/null)
  { echo "=== $f (code $code)"; echo "$sortie"; echo "--- essai.err :"; echo "$err"; } > "$RES/${f%.bas}.txt"
  if [ $code -eq 0 ] && [ -z "$err" ]; then
    if [[ "$f" == *_erreur* ]]; then ko=$((ko+1)); echo "KO  $f : aurait dû être refusé" >> "$RES/resume.txt"
    else ok=$((ok+1)); echo "OK  $f : $(echo "$sortie" | grep -i -m1 'memory\|bytes\|octets')" >> "$RES/resume.txt"; fi
  elif [[ "$f" == *_erreur* ]]; then ok=$((ok+1)); echo "OK  $f (refusé comme prévu) : $(echo "$err" | tr '\n' ' ' | cut -c1-200)" >> "$RES/resume.txt"
  else ko=$((ko+1)); echo "KO  $f : $(echo "$sortie $err" | tr '\n' ' ' | cut -c1-400)" >> "$RES/resume.txt"; fi
  rm -f /tmp/essai.err
done
echo "Total : $ok bons, $ko en erreur" >> "$RES/resume.txt"
cat "$RES/resume.txt"
