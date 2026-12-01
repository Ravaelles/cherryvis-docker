FROM trzeci/emscripten:sdk-tag-1.38.13-64bit AS builder

# TorchCraftAI is pinned, not floating: upstream moves and our cvis-*.diffs
# below are verified against afce4b6 (all verify_fixes.sh checks pass on it).
# Rebuilds stay reproducible; verify_fixes.sh still fails loudly on drift.
RUN git clone https://github.com/TorchCraft/TorchCraftAI.git \
	&& cd TorchCraftAI \
	&& git checkout afce4b6004712e2c32ab825ad705608f8c042fc8 \
	&& cd 3rdparty/openbw \
	&& git clone https://github.com/OpenBW/bwapi.git \
	&& cd ../../scripts/cherryvis \
	&& git clone https://github.com/OpenBW/openbw.git \
	&& cd openbw \
	&& git checkout 4091cad0823eedef60283f1a9dc1fb55cc1793d7 \
	&& git apply --whitespace=nowarn ../openbw_patch.diff \
	&& cd .. \
	&& ./build_js.sh

# Viewer compat with modern `zstd` packages (which dropped
# ZstdDecompressor().stream_reader) while still serving Stardust-style
# compressed partitions: read whole file, one-shot decompress, pass plain
# files through. Fails the build loudly if upstream moved.
COPY cvis-views-zstd-compat.diff /tmp/cvis-views-zstd-compat.diff
RUN cd /src/TorchCraftAI/scripts/cherryvis \
	&& git apply /tmp/cvis-views-zstd-compat.diff \
	&& rm /tmp/cvis-views-zstd-compat.diff

# Silence noisy BW<->CP matching debug logs in viewer console.
COPY cvis-matching-no-console.diff /tmp/cvis-matching-no-console.diff
RUN cd /src/TorchCraftAI/scripts/cherryvis \
	&& git apply /tmp/cvis-matching-no-console.diff \
	&& rm /tmp/cvis-matching-no-console.diff

# CherryVis hotkeys: Z/X/C/V jumps, Q/W/E/R frame steps, A/D speed, arrows pan
# (pan via get_screen_info/set_screen_center_position; old WASM disables SDL keys).
COPY cvis-hotkeys.diff /tmp/cvis-hotkeys.diff
RUN cd /src/TorchCraftAI/scripts/cherryvis \
	&& git apply --whitespace=nowarn /tmp/cvis-hotkeys.diff \
	&& rm /tmp/cvis-hotkeys.diff

# CherryVis dark mode: toggle button plus gray control tone for text inputs,
# selects, and the game slider. Adds standalone assets without touching
# upstream stylesheets (Open/Closed Principle).
COPY cvis-darkmode.diff /tmp/cvis-darkmode.diff
RUN cd /src/TorchCraftAI/scripts/cherryvis \
	&& git apply /tmp/cvis-darkmode.diff \
	&& rm /tmp/cvis-darkmode.diff

# Bottom info dock: Production / Army / Tech strips in an always-visible
# bottom dock with auto-shrinking tiles. Dock-only changes; sound handling
# is intentionally excluded (see FIXES.md).
COPY cvis-bottom-dock.diff /tmp/cvis-bottom-dock.diff
RUN cd /src/TorchCraftAI/scripts/cherryvis \
	&& git apply /tmp/cvis-bottom-dock.diff \
	&& rm /tmp/cvis-bottom-dock.diff

# Track-on-select in the debugger sidebar: selecting a single unit or task
# auto-activates its tab (single tracked tab at a time).
COPY cvis-track-select.diff /tmp/cvis-track-select.diff
RUN cd /src/TorchCraftAI/scripts/cherryvis \
	&& git apply /tmp/cvis-track-select.diff \
	&& rm /tmp/cvis-track-select.diff

# Narrow debugger sidebar: .sidebar-cdb 30vw -> 25vw for a wider game view.
COPY cvis-sidebar-width.diff /tmp/cvis-sidebar-width.diff
RUN cd /src/TorchCraftAI/scripts/cherryvis \
	&& git apply /tmp/cvis-sidebar-width.diff \
	&& rm /tmp/cvis-sidebar-width.diff

# Fail the build loudly if any committed fix is missing (upstream drift).
COPY verify_fixes.sh /tmp/verify_fixes.sh
RUN cd /src/TorchCraftAI/scripts/cherryvis \
	&& sh /tmp/verify_fixes.sh \
	&& rm /tmp/verify_fixes.sh

FROM python:3.10-alpine

COPY --from=builder /src/TorchCraftAI/scripts/cherryvis .

COPY requirements.txt .

RUN apk add --no-cache --virtual .build-deps gcc musl-dev \
    && pip install -r requirements.txt \
	&& apk del .build-deps \
	&& rm -rf requirements.txt
	
EXPOSE 8770

CMD ["./server.py","--host","0.0.0.0:8770"]
