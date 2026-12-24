# MT7902 `shim-include/`

The MT7902 Wi-Fi kext build (`../mt7902-compat/`) compiles against PureDarwin's
`IONetworkingFamily` headers (`IOKit/network/*.h`). Those headers are part of
PureDarwin, so they are **not** copied into this repository.

Earlier snapshots of this branch stored them as symbolic links pointing at an
absolute path on the original build machine (`/workspace/openmacos-work/...`).
Those links were broken on every other computer. They have been replaced by:

| File | Purpose |
| --- | --- |
| `SHIM_INCLUDES.txt` | Manifest: each header expected here and its path inside the PureDarwin source tree. |
| `setup_shim_includes.sh` | Creates relative symlinks (or copies, with `--copy`) from your PureDarwin checkout. |
| `pd_xnu_compat.h` | Small OpenMac compatibility header (committed, our own source). |

## Populate it

1. Get the PureDarwin source (commit `4edd63a` was used for this driver):

   ```sh
   git clone https://github.com/PureDarwin/PureDarwin.git
   ```

2. Run the setup script from this directory:

   ```sh
   cd compatibility/0.14/hardware/mt7902/src-build/shim-include
   ./setup_shim_includes.sh /path/to/PureDarwin
   # or: PUREDARWIN_SRC=/path/to/PureDarwin ./setup_shim_includes.sh
   # add --copy if your filesystem does not support symlinks
   ```

3. Check the result: `ls -l IOKit/network` should list 20 headers, none dangling.

The generated links/copies are local build inputs; please do not commit them.
The headers keep PureDarwin's own license terms.
