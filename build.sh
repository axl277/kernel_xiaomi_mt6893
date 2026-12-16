#!/bin/bash

SECONDS=0
DATE=$(date '+%Y%m%d-%H%M')

DEVICE="${1:-chopin}"
DEFCONFIG="${DEVICE}_defconfig"
ZIPNAME="Kernel-Chopin-OSS-${DEVICE}-${DATE}.zip"

echo -e "🚀 Building kernel for: $DEVICE\n"

TC_DIR="$HOME/toolchains/aosp-clang"
if [ ! -d "$TC_DIR" ]; then
    echo -e "📥 Downloading AOSP Clang 17...\n"
    mkdir -p "$TC_DIR"
    curl -sL "https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/refs/tags/android-14.0.0_r75/clang-r487747c.tar.gz" -o /tmp/aosp-clang.tar.gz
    tar -xzf /tmp/aosp-clang.tar.gz -C "$TC_DIR"
    rm -f /tmp/aosp-clang.tar.gz
fi
export PATH="$TC_DIR/bin:$PATH"

CLEAN_BUILD=false
INCLUDE_KSU=false
for arg in "$@"; do
    case $arg in
        -c) CLEAN_BUILD=true ;;
        -ksu)
            INCLUDE_KSU=true
            ZIPNAME="Kernel-BakaSU-${DEVICE}-${DATE}.zip"
            ;;
    esac
done

if [ "$CLEAN_BUILD" = true ]; then
    echo -e "🧹 Cleaning previous build output...\n"
    rm -rf out
fi

if [ "$INCLUDE_KSU" = true ]; then
    echo -e "🦊 Integrating BakaSU...\n"
    curl -LSs "https://raw.githubusercontent.com/Baka-SU/BakaSU/main/kernel/setup.sh" | bash
fi

mkdir -p out
echo -e "⚙️ Generating $DEFCONFIG...\n"
make O=out ARCH=arm64 $DEFCONFIG

echo -e "\n🔨 Starting compilation with AOSP Clang 17...\n"
if make -j$(nproc --all) O=out ARCH=arm64 CC="ccache clang" LLVM=1 LLVM_IAS=1 CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- Image.gz; then
    echo -e "\n✅ Kernel compiled successfully! 📦 Zipping up...\n"
    git clone -q --depth=1 https://github.com/axl277/AnyKernel3 AnyKernel3
    cp out/arch/arm64/boot/Image.gz AnyKernel3
    rm -rf *zip out/arch/arm64/boot
    (cd AnyKernel3 && zip -r9 "../$ZIPNAME" * -x '*.git*' README.md *placeholder)
    rm -rf AnyKernel3
    echo -e "\n🎉 Completed in $((SECONDS / 60)) minute(s) and $((SECONDS % 60)) second(s)!"
    echo "📁 Zip: $ZIPNAME"
else
    echo -e "\n❌ Compilation failed!"
    exit 1
fi
