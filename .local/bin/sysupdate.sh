#!/bin/bash

# update mirrorlist.
echo "Updating mirrorlists"
sudo reflector --country France --fastest 10 --protocol https --sort rate --save /etc/pacman.d/mirrorlist

# update the system.
echo "Updating the system"
sudo pacman -Syyu

# show explicitly installed native packages not tracked in packages.txt
DOTS="$(dirname "$(dirname "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")")")"
if [ -f "$DOTS/packages.txt" ]; then
    extra="$(comm -23 <(pacman -Qqen | sort) <(sed 's/#.*//; s/[[:space:]]//g; /^$/d' "$DOTS/packages.txt" | sort))"
    if [ -n "$extra" ]; then
        printf '\nExplicitly installed packages not in packages.txt:\n%s\n' "$(paste -sd' ' - <<< "$extra")"
    fi
fi
