# Demo

**Video:** [Azure_Bonus_Demo.mp4](Azure_Bonus_Demo.mp4) (6:57) shows the live app and tests the services from Azure Cloud Shell.

## Data recovery from the disk snapshot

The video lists the snapshot at 3:06. The recovery itself was done on 18 December 2026, and these screenshots show the app at each stage.

### 1. Before: 3 notes on the managed disk

The snapshot `snap-appdata-1` was then taken from `disk-appdata`.

![Three notes before the data loss](recovery_1_before_3_notes.png)

### 2. Data lost: 0 notes

`notes.db` was deleted from the disk on purpose.

![No notes after deleting the database](recovery_2_data_lost_0_notes.png)

### 3. Recovered: the same 3 notes

A new disk was created from the snapshot and attached to the VM, and `notes.db` was copied back.

![The same three notes after recovery](recovery_3_recovered_3_notes.png)

The commands are steps 3.13 to 3.17 in [Azure_Bonus_CLI_Commands.pdf](../Azure_Bonus_CLI_Commands.pdf).