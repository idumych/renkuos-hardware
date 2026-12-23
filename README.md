# RenkuOS hardware compatibility list

**https://idumych.github.io/renkuos-hardware/**

Hardware tested on [RenkuOS](https://github.com/RenkuOS/Source): PCI and USB
IDs, the driver that runs each device, whether it works, and the RenkuOS pull
requests that hold the test.

- [`devices.csv`](devices.csv): the list. One row per device, test machine,
  architecture and driver.
- [`hwreport.sh`](hwreport.sh): run on RenkuOS (`sh hwreport.sh > report.txt`)
  to list every PCI and USB device with its IDs and claiming driver, the
  loaded drivers, `/dev`, `listdev` and `listusb` output, and draft rows.
- [`reports/`](reports): full hardware reports of test machines.
- [`check.py`](check.py): checks the list's format (`python3 check.py --sort`).

## Adding a device

Run `hwreport.sh` on a RenkuOS nightly, try each device for its main job, and
open a pull request that adds your filled-in rows to `devices.csv` and your
report as `reports/<maker-model>.txt`. Put the issue or pull request that
describes the test in the `prs` column. `check.py` runs on every pull request.

The first 142 rows come from merged RenkuOS/Source pull requests whose "How
this was tested" sections name the hardware and its ID.

## Licence

MIT.
