# Silicon Labs Zephyr build image

A `linux/amd64` image for building Zephyr 4.3 firmware for the Silicon Labs
BGM240PA32VNA (EFR32xG24):

- Zephyr SDK 0.17.4 (Arm toolchain only), CMake, Ninja, dtc, git, zip, OpenSSL
- west, Zephyr's base Python requirements, and MCUboot with `imgtool`
- a west workspace in `/opt/zephyrproject`, pinned by [`west.yml`](west.yml),
  with `ZEPHYR_BASE` set
- the Zlib-licensed xG24 radio blobs

Two HAL repositories and `libbgcommon.a` are **not** in the image, because the
Silicon Labs MSLA does not let us redistribute them. `fetch-silabs-hal` downloads
them from upstream when you build.

## Usage

```sh
docker run --rm -it -v "$PWD:/work" -v silabs-hal:/opt/zephyrproject/modules/hal/.cache \
  mbush91/silabs-zephyr-build-image:zephyr-4.3.0-1 bash

fetch-silabs-hal
cd /work
west config manifest.path "$(realpath --relative-to=/opt/zephyrproject app)"
west build --sysbuild -b <board> app
```

- `app` is the directory with your `west.yml`. Skip the `west config` line if you
  have no manifest of your own.
- Do not run `west init`, `west update` or `west blobs fetch`. Your manifest must
  pin the same revisions as the image; check it with
  `cmp app/west.yml /opt/zephyrproject/manifest/west.yml`.
- Your checkout must not contain a `.west` directory, which would take precedence
  over the image's workspace.
- To run as another user, add `-u "$(id -u):$(id -g)"`.

### `fetch-silabs-hal [--offline]`

The cache, `/opt/zephyrproject/modules/hal/.cache`, holds two source archives and
one library. Every run checks them against SHA-256 values baked into the image,
then recreates `modules/hal/silabs` and `modules/hal/silabs_extra` from the
verified bytes. Anything else in the cache is ignored. With a warm cache no
network is needed; `--offline` fails instead of downloading.

The HAL's `module.yml` is trimmed to list only the four BGM240PA32VNA blobs,
because Zephyr otherwise refuses to build Bluetooth until all of them are present.
Other Silicon Labs parts, and `CONFIG_SILABS_SISDK_RAIL_MULTIPROTOCOL`, are not
supported.

### GitHub Actions

```yaml
jobs:
  build:
    runs-on: ubuntu-latest
    container: mbush91/silabs-zephyr-build-image@sha256:<digest>
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
      - uses: actions/cache@v6
        with:
          path: /opt/zephyrproject/modules/hal/.cache
          key: silabs-hal-${{ hashFiles('app/west.yml') }}
      - run: |
          git config --global --add safe.directory "$GITHUB_WORKSPACE"
          cmp app/west.yml /opt/zephyrproject/manifest/west.yml
          fetch-silabs-hal
          west config manifest.path "$(realpath --relative-to=/opt/zephyrproject app)"
          west build --sysbuild -b <board> app
```

Use this only in a private repository. Actions caches of a public repository can
be read by anyone who can open a pull request, which would redistribute the HAL.
Let only trusted workflows and users write to the cache, even though the helper
verifies every file it uses.

## Licensing

By running `fetch-silabs-hal` you accept the
[Silicon Labs MSLA](https://www.silabs.com/about-us/legal/master-software-license-agreement).
Never commit, push or share a container, image or cache after running it.
The image's own contents are listed in
[`licenses/THIRD_PARTY.md`](licenses/THIRD_PARTY.md).

## Maintenance

```sh
docker build -t mbush91/silabs-zephyr-build-image:local .
tests/smoke.sh mbush91/silabs-zephyr-build-image:local
```

The smoke test checks that no restricted file is in the image, then builds
upstream Zephyr samples offline, including Bluetooth with MCUboot. CI runs the
same two commands and does not publish.

To update a revision, change `west.yml`, then `blobs.sha256` and
`runtime-downloads.txt` from the new HAL's `zephyr/module.yml` and archives. Check
the `license-path` of every blob before adding it to `blobs.sha256`.
`constraints.txt` is the `pip freeze` of the installed requirements.

To publish a tested image to Docker Hub:

```sh
docker login
docker tag mbush91/silabs-zephyr-build-image:local mbush91/silabs-zephyr-build-image:zephyr-4.3.0-1
docker push mbush91/silabs-zephyr-build-image:zephyr-4.3.0-1
```

Then use the digest that `docker push` prints. Increase the last number for each
rebuild instead of overwriting a tag.
