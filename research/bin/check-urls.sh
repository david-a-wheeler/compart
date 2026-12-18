#!/bin/bash
while read -r u; do
  code=$(curl -s -o /dev/null -w "%{http_code}" -L --max-time 20 -A "Mozilla/5.0 (X11; Linux aarch64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0 Safari/537.36" "$u" 2>/dev/null || echo "000")
  echo "$code $u"
done < "$1"
