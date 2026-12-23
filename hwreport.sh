#!/bin/sh
# Copyright 2026, Ian Dumych, idumych@gmail.com.
# SPDX-License-Identifier: MIT
#
# Prints a hardware report for the hardware compatibility list (README.md):
# every PCI and USB device with its IDs and the driver that claimed it, the
# drivers loaded in the kernel, /dev, the raw listdev and listusb output,
# and draft rows for devices.csv with the status left for you to fill in.
#
# usage: sh hwreport.sh > report.txt   (on RenkuOS)
set -u

echo "# RenkuOS hardware report"
echo "# $(uname -a)"
echo "# $(date -u '+%Y-%m-%d %H:%M UTC')"
sysinfo -cpu 2>/dev/null | grep -m1 -i "CPU #0" | sed 's/^/# /'
echo

# listdev -d prints the device tree: a "(level)" line starts each node, then
# its "name" : type : value attributes. A PCI or USB device's driver is a
# node below it: a legacy driver's reservation ("legacy_driver") or a newer
# driver's module ("device/driver").
devices=$(listdev -d | awk '
function str(line) { sub(/^[^:]*: string : "/, "", line); sub(/"$/, "", line); return line }
function num(line) { sub(/^[^:]*: uint[0-9]+ : /, "", line); sub(/ .*/, "", line); return line + 0 }
# Called at the end of each node, with the devices above it on the stack.
function done_node() {
	if (lvl == "")
		return
	while (top > 0 && level[stack[top]] >= lvl)
		top--
	if (vendor != "" && id != "") {
		n++
		bus[n] = usb ? "usb" : "pci"
		ids[n] = sprintf("%04x:%04x", vendor, id)
		type[n] = usb ? usbclass : type_ "/" subtype
		level[n] = lvl
		stack[++top] = n
	} else if (driver != "" && top > 0 && drv[stack[top]] == "")
		drv[stack[top]] = driver
}
/^ *\([0-9]+\)$/ {
	done_node()
	lvl = $1; gsub(/[()]/, "", lvl); lvl += 0
	vendor = id = type_ = subtype = usbclass = driver = ""; usb = 0
	next
}
/"device\/vendor"/ { vendor = num($0) }
/"device\/id"/ { id = num($0) }
/"device\/type"/ { type_ = num($0) }
/"device\/subtype"/ { subtype = num($0) }
/"usb\// { usb = 1 }
/"usb\/class"/ { usbclass = num($0) }
/"device\/bus" : string : "usb"/ { usb = 1 }
/"legacy_driver" :/ { driver = str($0) }
/"device\/driver"/ {
	d = str($0)
	if (driver == "" && d !~ /^bus_managers\/(pci|usb)\//)
		driver = d
}
END {
	done_node()
	for (k = 1; k <= n; k++)
		print bus[k], ids[k], type[k], (drv[k] == "" ? "-" : drv[k])
}')

# vesa and framebuffer don't claim their device in the tree. With one
# graphics device and one driver in /dev/graphics, that driver is it.
gfx=$(ls /dev/graphics 2>/dev/null | sed 's/_[0-9a-f]\{6\}$//' | sort -u)
if [ "$(echo "$gfx" | grep -c .)" = 1 ] \
		&& [ "$(echo "$devices" | grep -c '^pci [^ ]* 3/')" = 1 ]; then
	devices=$(echo "$devices" | awk -v g="$gfx" '$1 == "pci" && $3 ~ /^3\// && $4 == "-" { $4 = g } 1')
fi

# PCI class base/sub and USB class to the list's classes.
class_of() {
	case "$1:$2" in
	pci:1/*) echo storage ;;
	pci:2/128) echo wifi ;;
	pci:2/*) echo network ;;
	pci:3/*) echo graphics ;;
	pci:4/*) echo audio ;;
	pci:6/*) echo bridge ;;
	pci:12/3) echo usb-host ;;
	pci:12/5) echo smbus ;;
	pci:13/17) echo bluetooth ;;
	usb:1) echo audio ;;
	usb:3) echo input ;;
	usb:8) echo storage ;;
	usb:14) echo camera ;;
	usb:224) echo bluetooth ;;
	*) echo other ;;
	esac
}

# Names: listdev prints "vendor XXXX: name" then "device XXXX: name" for
# PCI; listusb prints "vvvv:dddd path "vendor" "product"".
names=$( (listdev | awk '
	/^ *vendor [0-9a-f]+:/ { v = $2; sub(/:/, "", v); sub(/^ *vendor [0-9a-f]+: /, ""); vn = $0 }
	/^ *device [0-9a-f]+:/ { d = $2; sub(/:/, "", d); sub(/^ *device [0-9a-f]+: /, "");
		name = vn " " $0
		if (name == "Unknown Unknown")
			name = ""
		printf "%s:%s\t%s\n", v, d, name }'
	listusb | awk -F'"' '{ split($1, a, " "); printf "%s\t%s %s\n", a[1], $2, $4 }') )

echo "## Devices and drivers"
echo "# bus  vendor:device  class  driver  name"
echo "$devices" | while read -r b i t d; do
	[ -n "$b" ] || continue
	n=$(printf '%s\n' "$names" | awk -F'\t' -v i="$i" '$1 == i { print $2; exit }')
	printf '%s  %s  %s  %s  %s\n' "$b" "$i" "$(class_of "$b" "$t")" "$d" "$n"
done
echo
echo "# '-': no driver in the device tree. USB drivers and some graphics"
echo "# drivers (vesa, framebuffer) never appear there: see the loaded"
echo "# drivers and /dev below."
echo

echo "## Drivers loaded in the kernel"
listimage 1 | awk '/add-ons\/kernel\/(drivers|busses|bus_managers)\// { sub(/.*add-ons\/kernel\//, ""); print }'
echo

echo "## /dev"
find /dev -type c 2>/dev/null | grep -v -E '^/dev/(pt|tt|null|zero|random|urandom|console|dprintf|tty)' | sort
echo

echo "## listdev"
listdev
echo
echo "## listusb"
listusb
echo

echo "## Draft rows for devices.csv"
echo "# Keep the devices you tested, fill in status (works, partial, broken),"
echo "# machine and notes, then run check.py --sort."
arch=$(uname -m)
echo "$devices" | while read -r b i t d; do
	[ -n "$b" ] && [ "$i" != "0000:0000" ] || continue
	n=$(printf '%s\n' "$names" | awk -F'\t' -v i="$i" '$1 == i { print $2; exit }' \
		| sed 's/"/""/g')
	case "$d" in
	-) d="" ;;
	*/*) d=$(echo "$d" | awk -F/ '{ print ($1 == "drivers") ? $(NF-1) : $3 }') ;;
	esac
	printf '%s,%s,,%s,"%s",%s,,%s,,,\n' "$b" "$i" "$(class_of "$b" "$t")" "$n" "$d" "$arch"
done
