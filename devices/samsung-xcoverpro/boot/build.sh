#!/usr/bin/env bash
# Builds uniLoader for the Galaxy XCover Pro with a RAM-only test kernel.
# Usage: build.sh <work dir> <output dir>
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1" "$2"
work=$(cd "$1" && pwd)
out=$(cd "$2" && pwd)

# Every source is pinned to a commit.
LINUX_URL=https://github.com/baoanh1123/linux-a51
LINUX_REV=1596c048709041133a33b06499ea42a7cce462d8
UNILOADER_URL=https://github.com/ivoszbg/uniLoader
UNILOADER_REV=ebfce2a040b120ff16d232f30978816c8c9c1317
A51_URL=https://github.com/YvesKindelD3v/galaxy-a51-mainline
A51_REV=30ebc4d347e49bce5e6fcf223554967afc526eea
BUSYBOX=busybox:1.37.0-musl@sha256:ab3c17bffe320906cb217e1ef8d840a2c188a4a133b53216f6f10acb6360981d

export CROSS_COMPILE=aarch64-linux-gnu-
export KBUILD_BUILD_USER=cheip KBUILD_BUILD_HOST=ci

fetch() { # url rev dir
	git init -q "$3"
	git -C "$3" fetch -q --depth 1 "$1" "$2"
	git -C "$3" checkout -q FETCH_HEAD
	test "$(git -C "$3" rev-parse HEAD)" = "$2"
}

echo "::group::Fetch sources"
fetch "$LINUX_URL" "$LINUX_REV" "$work/linux"
fetch "$UNILOADER_URL" "$UNILOADER_REV" "$work/uniloader"
fetch "$A51_URL" "$A51_REV" "$work/a51"
echo "::endgroup::"

echo "::group::Kernel"
cd "$work/linux"
# Any reset after the kernel has started goes to download mode.
git apply "$work/a51/patches/dev/0008-download-mode-on-reset.patch"
cp "$here/exynos9611-xcoverpro.dts" arch/arm64/boot/dts/exynos/

mkdir xcp
cid=$(docker create --platform linux/arm64 "$BUSYBOX")
docker cp -L "$cid:/bin/busybox" xcp/busybox
docker rm "$cid" > /dev/null
file xcp/busybox | tee /dev/stderr | grep -q 'aarch64.*static'
cp "$here/init" xcp/init
cat > xcp/list <<'EOF'
dir /bin 0755 0 0
dir /dev 0755 0 0
dir /proc 0755 0 0
dir /sys 0755 0 0
dir /tmp 1777 0 0
nod /dev/console 0600 0 0 c 5 1
file /bin/busybox xcp/busybox 0755 0 0
file /init xcp/init 0755 0 0
EOF

cp "$work/a51/configs/a51-test.config" .config
cat "$here/kernel.config" >> .config
echo 'CONFIG_INITRAMFS_SOURCE="xcp/list"' >> .config
make ARCH=arm64 olddefconfig
bad=0
while read -r line; do
	case $line in
	CONFIG_*=*)
		grep -qxF "$line" .config || { echo "missing: $line"; bad=1; } ;;
	"# CONFIG_"*" is not set")
		name=${line#\# }; name=${name%% *}
		if grep -q "^$name=" .config; then echo "still on: $name"; bad=1; fi ;;
	esac
done < "$here/kernel.config"
test $bad = 0

make ARCH=arm64 -j"$(nproc)" Image exynos/exynos9611-xcoverpro.dtb
echo "::endgroup::"

echo "::group::uniLoader"
cd "$work/uniloader"
cp "$here/board-xcoverpro.c" board/samsung/
cp "$here/xcoverpro_defconfig" configs/
python3 - <<'EOF'
def insert(path, before, text):
    s = open(path).read()
    assert s.count(before) == 1, path
    open(path, "w").write(s.replace(before, text + before))

insert("board/Makefile", "lib-$(CONFIG_SAMSUNG_ZEROFLTE)",
       "lib-$(CONFIG_SAMSUNG_XCOVERPRO) += samsung/board-xcoverpro.o\n")
insert("board/Kconfig", "\tconfig SAMSUNG_ZEROFLTE\n",
       "\tconfig SAMSUNG_XCOVERPRO\n"
       "\t\tbool \"Support for Samsung Galaxy XCover Pro\"\n"
       "\t\tdefault n\n"
       "\t\tdepends on EXYNOS_9610\n"
       "\t\thelp\n"
       "\t\t  Say Y if you want to include support for Samsung Galaxy XCover Pro\n\n")
EOF
cp "$work/linux/arch/arm64/boot/Image" blob/Image
cp "$work/linux/arch/arm64/boot/dts/exynos/exynos9611-xcoverpro.dtb" blob/dtb
(cd "$work/linux" && usr/gen_init_cpio xcp/list | gzip -9n) > blob/ramdisk
make ARCH=aarch64 xcoverpro_defconfig
grep -qx 'CONFIG_SAMSUNG_XCOVERPRO=y' .config
make ARCH=aarch64 -j"$(nproc)"
echo "::endgroup::"

cp uniLoader "$out/uniLoader-xcoverpro"
cp blob/Image blob/ramdisk "$out/"
cp blob/dtb "$out/exynos9611-xcoverpro.dtb"
cp "$work/linux/.config" "$out/kernel-final.config"

# The loader must really contain the kernel and the device tree.
python3 - "$out" <<'EOF'
import sys
from pathlib import Path

out = Path(sys.argv[1])
loader = (out / "uniLoader-xcoverpro").read_bytes()
for name in ("Image", "exynos9611-xcoverpro.dtb", "ramdisk"):
    assert (out / name).read_bytes() in loader, f"{name} is not in the loader"
assert loader[:4] != b"\x7fELF", "the loader is an ELF file, not a raw image"
print("loader:", len(loader), "bytes, first bytes", loader[:64].hex())
EOF
(cd "$out" && sha256sum -- * > SHA256SUMS && cat SHA256SUMS)
