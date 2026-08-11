# Copyright 2024 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
################################################################################

# Ubuntu 24.04 based image with LLVM/Clang built from source.
# Supports amd64, arm64, and riscv64.

FROM zhangzhang1/oss-fuzz-base-image:riscv64

ARG TARGETARCH
ENV FUZZINTRO_OUTDIR=$SRC
ENV CMAKE_VERSION=3.29.2

# Install base dependencies required for building CMake from source (needed for riscv64)
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        wget curl ca-certificates sudo build-essential \
        libssl-dev zlib1g-dev libncurses5-dev libexpat1-dev && \
    rm -rf /var/lib/apt/lists/*

# Conditionally install CMake:
# - For riscv64: Build from source (no official binary release exists)
# - For amd64/arm64: Use official prebuilt binaries
RUN case "${TARGETARCH}" in \
      riscv64) \
        echo "Building CMake ${CMAKE_VERSION} from source for riscv64..." && \
        mkdir -p /tmp/cmake-src && cd /tmp/cmake-src && \
        curl -fsSL https://github.com/Kitware/CMake/archive/refs/tags/v${CMAKE_VERSION}.tar.gz | tar xz --strip-components=1 && \
        ./bootstrap --prefix=/usr/local --parallel=$(nproc) && \
        make -j$(nproc) && \
        make install && \
        rm -rf /tmp/cmake-src \
        ;; \
      amd64|arm64) \
        if [ "${TARGETARCH}" = "amd64" ]; then CMAKE_ARCH="x86_64"; else CMAKE_ARCH="aarch64"; fi && \
        echo "Downloading prebuilt CMake ${CMAKE_VERSION} for ${CMAKE_ARCH}..." && \
        wget -q https://github.com/Kitware/CMake/releases/download/v${CMAKE_VERSION}/cmake-${CMAKE_VERSION}-Linux-${CMAKE_ARCH}.sh && \
        chmod +x cmake-${CMAKE_VERSION}-Linux-${CMAKE_ARCH}.sh && \
        ./cmake-${CMAKE_VERSION}-Linux-${CMAKE_ARCH}.sh --skip-license --prefix="/usr/local" && \
        rm cmake-${CMAKE_VERSION}-Linux-${CMAKE_ARCH}.sh \
        ;; \
      *) \
        echo "ERROR: Unsupported architecture: ${TARGETARCH}" && exit 1 \
        ;; \
    esac && \
    rm -rf /usr/local/doc/cmake /usr/local/bin/cmake-gui

# Cleanup build dependencies only needed for CMake source compilation
RUN SUDO_FORCE_REMOVE=yes apt-get autoremove --purge -y \
        wget curl sudo build-essential \
        libssl-dev zlib1g-dev libncurses5-dev libexpat1-dev && \
    rm -rf /var/lib/apt/lists/*

COPY checkout_build_install_llvm_ubuntu_24_04.sh /root/
RUN chmod +x /root/checkout_build_install_llvm_ubuntu_24_04.sh

ARG FULL_LLVM_BUILD
RUN FULL_LLVM_BUILD=$FULL_LLVM_BUILD /root/checkout_build_install_llvm_ubuntu_24_04.sh
RUN rm /root/checkout_build_install_llvm_ubuntu_24_04.sh

ENV CC=clang
ENV CXX=clang++
ENV CCC_CXX=clang++

# FUZZING_BUILD_MODE_UNSAFE_FOR_PRODUCTION is described at
# https://llvm.org/docs/LibFuzzer.html#fuzzer-friendly-build-mode

# The implicit-function-declaration and implicit-int errors are downgraded to a
# warning, to allow compiling legacy code.
# See https://releases.llvm.org/16.0.0/tools/clang/docs/ReleaseNotes.html#potentially-breaking-changes
# Same for deprecated-declarations, int-conversion,
# incompatible-function-pointer-types, enum-constexpr-conversion,
# vla-cxx-extension

ENV CFLAGS -O1 \
  -fno-omit-frame-pointer \
  -gline-tables-only \
  -Wno-error=incompatible-function-pointer-types \
  -Wno-error=int-conversion \
  -Wno-error=deprecated-declarations \
  -Wno-error=implicit-function-declaration \
  -Wno-error=implicit-int \
  -Wno-error=unknown-warning-option \
  -Wno-error=vla-cxx-extension \
  -DFUZZING_BUILD_MODE_UNSAFE_FOR_PRODUCTION
ENV CXXFLAGS_EXTRA "-stdlib=libc++"
ENV CXXFLAGS "$CFLAGS $CXXFLAGS_EXTRA"
