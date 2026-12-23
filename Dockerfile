# syntax=docker/dockerfile:1
FROM python:3.12-slim-trixie@sha256:df5f432ededef71dda688441d1e57f631b2427541ac6cce5cf65da41745d3f76

LABEL org.opencontainers.image.title="Silicon Labs Zephyr build image" \
      org.opencontainers.image.source="https://github.com/mbush91/silabs-zephyr-build-image"

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bash ca-certificates cmake curl device-tree-compiler file git gperf \
      make ninja-build openssl unzip xz-utils zip zstd \
 && rm -rf /var/lib/apt/lists/*

ARG ZEPHYR_SDK_VERSION=0.17.4
RUN base=https://github.com/zephyrproject-rtos/sdk-ng/releases/download/v${ZEPHYR_SDK_VERSION} \
 && sdk=/opt/zephyr-sdk-${ZEPHYR_SDK_VERSION} \
 && cd /tmp \
 && curl -fsSL --retry 3 -o sdk.tar.xz "$base/zephyr-sdk-${ZEPHYR_SDK_VERSION}_linux-x86_64_minimal.tar.xz" \
 && curl -fsSL --retry 3 -o arm.tar.xz "$base/toolchain_linux-x86_64_arm-zephyr-eabi.tar.xz" \
 && echo "a7258bf50c892c4669712b2aacdfcd5e303245bcf36cb458a296039a664594f5  sdk.tar.xz" | sha256sum -c - \
 && echo "1b61084fe12076a3639aa2d028b5258f41eb3d0f7d46a16264949e1d213f1915  arm.tar.xz" | sha256sum -c - \
 && tar -xf sdk.tar.xz -C /opt --no-same-owner \
 && tar -xf arm.tar.xz -C "$sdk" --no-same-owner \
 && rm -f sdk.tar.xz arm.tar.xz "$sdk"/zephyr-sdk-*-hosttools-standalone-*.sh

# The two Silicon Labs HAL projects are under the MSLA. The project filter keeps
# west from ever fetching them here; fetch-silabs-hal gets them at run time.
COPY west.yml /opt/zephyrproject/manifest/west.yml
COPY constraints.txt /opt/zephyrproject/manifest/constraints.txt
RUN cd /opt/zephyrproject \
 && pip install --no-cache-dir -c manifest/constraints.txt west \
 && west init -l manifest \
 && west config manifest.project-filter -- "-hal_silabs,-zephyr-hal-silabs-extra" \
 && west update --narrow --fetch-opt=--depth=1 \
 && west list -f '{abspath}' | grep -v /manifest | xargs -n1 git config --system --add safe.directory \
 && west config -d manifest.project-filter \
 && west config zephyr.base zephyr \
 && chmod 0777 .west && chmod 0666 .west/config \
 && pip install --no-cache-dir -c manifest/constraints.txt \
      -r zephyr/scripts/requirements-base.txt -r bootloader/mcuboot/scripts/requirements.txt \
 && ln -s /opt/zephyrproject/bootloader/mcuboot/scripts/imgtool.py /usr/local/bin/imgtool \
 && install -d -m 0777 modules/hal/{silabs,silabs_extra,.cache} zephyr/.cache

# Zlib-licensed radio blobs for the BGM240PA32VNA (xG24).
COPY blobs.sha256 runtime-downloads.txt /opt/silabs-blobs/
COPY licenses/ /opt/silabs-blobs/licenses/
RUN cd /opt/silabs-blobs \
 && while read -r sha path; do \
      mkdir -p "$(dirname "$path")"; \
      curl -fsSL --retry 3 -o "$path" \
        "https://artifacts.silabs.net/artifactory/gsdk/objects/${sha:0:2}/${sha:2:2}/$sha"; \
    done < blobs.sha256 \
 && sha256sum -c blobs.sha256

COPY fetch-silabs-hal /usr/local/bin/fetch-silabs-hal

ENV ZEPHYR_BASE=/opt/zephyrproject/zephyr \
    ZEPHYR_TOOLCHAIN_VARIANT=zephyr \
    ZEPHYR_SDK_INSTALL_DIR=/opt/zephyr-sdk-${ZEPHYR_SDK_VERSION}

WORKDIR /opt/zephyrproject
CMD ["/bin/bash"]
