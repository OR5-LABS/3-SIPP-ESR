#!/usr/bin/env bash
# Print the Arty's UART device (the second interface of its FTDI chip).
for p in /dev/serial/by-id/*Digilent*if01*; do [ -e "$p" ] && { readlink -f "$p"; exit 0; }; done
echo "Arty UART not found (is the USB cable plugged in?)" >&2; exit 1
