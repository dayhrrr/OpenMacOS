#!/bin/sh
printf 'FAST_SMOKE_OK uname=%s\n' "$(uname -smr)"
ls -la /Volumes/OpenMacLab/browser-proof.html /Applications/Ghostty.app/Contents/MacOS/ghostty
printf 'OPENMAC_SHOT fast-smoke\n'
sleep 2
