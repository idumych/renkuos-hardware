#!/usr/bin/env python3
# Copyright 2026, Ian Dumych, idumych@gmail.com.
# SPDX-License-Identifier: MIT
#
# Checks devices.csv, the hardware compatibility list: the header, the
# allowed values of every field, no duplicate rows, and the sort order.
#
# usage: check.py [--sort] [devices.csv]
# --sort rewrites the file in the required order before checking it.
import csv
import os
import re
import sys

HEADER = ["bus", "id", "subsystem", "class", "name", "driver", "status",
	"arch", "machine", "notes", "prs"]
CLASSES = {"audio", "bluetooth", "bridge", "camera", "graphics", "input",
	"midi", "network", "wifi", "storage", "usb-host", "i2c", "sensor",
	"smbus", "other"}
STATUSES = {"works", "partial", "broken"}
ARCHES = {"", "x86_64", "x86", "arm64", "arm", "riscv64"}
HEX_ID = re.compile(r"[0-9a-f]{4}:[0-9a-f]{4}")
OTHER_ID = re.compile(r"[0-9A-Za-z_:.-]+")
PRS = re.compile(r"#[0-9]+( #[0-9]+)*")


def key(row):
	return tuple((row[f] or "").lower()
		for f in ("bus", "id", "subsystem", "machine", "arch", "driver"))


def problems(row):
	if row["bus"] not in ("pci", "usb", "other"):
		yield "bus must be pci, usb or other"
	pattern = OTHER_ID if row["bus"] == "other" else HEX_ID
	if not pattern.fullmatch(row["id"]):
		yield "id must be vendor:device in lowercase hex, such as 8086:0d26"
	if row["subsystem"] and not HEX_ID.fullmatch(row["subsystem"]):
		yield "subsystem must be empty or vendor:device in lowercase hex"
	if row["class"] not in CLASSES:
		yield "class must be one of " + ", ".join(sorted(CLASSES))
	if row["status"] not in STATUSES:
		yield "status must be works, partial or broken"
	if row["arch"] not in ARCHES:
		yield "arch must be empty or one of " + ", ".join(sorted(ARCHES - {""}))
	if not row["name"]:
		yield "name must not be empty"
	if not PRS.fullmatch(row["prs"]):
		yield "prs must list the pull requests or issues, such as #420 #421"


def main(args):
	sort = "--sort" in args
	args = [a for a in args if a != "--sort"]
	path = args[0] if args else os.path.join(os.path.dirname(__file__),
		"devices.csv")
	with open(path, newline="", encoding="utf-8") as f:
		reader = csv.DictReader(f)
		header = reader.fieldnames
		rows = list(reader)
	if header != HEADER:
		print(f"{path}:1: the header must be: " + ",".join(HEADER))
		return 1
	if sort:
		for line, row in enumerate(rows, start=2):
			if None in row or None in row.values():
				print(f"{path}:{line}: needs exactly {len(HEADER)} fields; "
					"fix it before sorting")
				return 1
		rows.sort(key=key)
		with open(path, "w", newline="", encoding="utf-8") as f:
			writer = csv.DictWriter(f, HEADER, lineterminator="\n")
			writer.writeheader()
			writer.writerows(rows)

	errors = 0
	seen = {}
	for line, row in enumerate(rows, start=2):
		if None in row or None in row.values():
			print(f"{path}:{line}: needs exactly {len(HEADER)} fields")
			errors += 1
			continue
		for problem in problems(row):
			print(f"{path}:{line}: {problem}")
			errors += 1
		if key(row) in seen:
			print(f"{path}:{line}: same device, machine, arch and driver as line "
				f"{seen[key(row)]}: merge the two rows")
			errors += 1
		seen.setdefault(key(row), line)
		if line > 2 and key(row) < key(rows[line - 3]):
			print(f"{path}:{line}: out of order: run check.py --sort")
			errors += 1
	print(f"{path}: {len(rows)} devices, {errors} problems")
	return 1 if errors else 0


if __name__ == "__main__":
	sys.exit(main(sys.argv[1:]))
