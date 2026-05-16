# Fiji

Some macros for [Fiji](https://fiji.sc).

## czi.ijm

Batch-processes microscopy images, producing two PNGs per input:

- **`C1-…png`** — the red fluorescence channel alone, colored red on a black background.
- **`3col…png`** — a multi-channel composite of all available channels.

Run the macro and pick an input folder and an output folder. Every `.czi` or `*_overlay.jpg` file in the input folder is processed; both outputs are written into the output folder. The first 7 characters of each input filename are stripped from the output names (e.g. `C9128_N2_20x_0004.czi` → `3col2_20x_0004.png` and `C1-2_20x_0004.png`).

### How it works

Two input formats are supported, and they need different strategies because the data is structured differently.

#### `.czi` (native Zeiss microscope files)

CZI files carry each fluorescence channel as a separate plane, so isolating "the red channel" is direct.

1. Open with **Bio-Formats Importer** as a composite Hyperstack.
2. If the stack has multiple Z-slices, collapse them with a **max-intensity Z-projection**.
3. **C1 output:** duplicate channel 1, apply the **Red** LUT, run **Enhance Contrast** with `saturated=0.35` so the brightest 0.35% of pixels saturate, flatten to RGB with **RGB Color**, save.
4. **3-color output:** on the full stack, walk channels 1–3, applying **Red**, **Green**, **Blue** LUTs and the same `saturated=0.35` contrast stretch to each. Flatten to RGB and save.

#### `*_overlay.jpg` (pre-composited JPEG overlays)

These JPEGs are already a blend of phase contrast (gray) plus red and blue fluorescence layers. The native R, G, B channels are *not* the original signal channels — at a neutral gray pixel R=G=B, so the raw R channel is bright everywhere, not just where the fluorescent red lives. The macro has to recover the red signal from the blend.

1. **C1 output (pixel-by-pixel):**
   - For each pixel, compute `d = max(0, R − max(G, B))`. Gray pixels (R≈G≈B) and blue-dominant pixels cancel to 0; only pixels with a real red excess produce a positive `d`. The result goes into a per-pixel array, with a 256-bin histogram built alongside.
   - Find the saturation threshold by walking the histogram from 255 downward until 0.35% of the non-zero signal pixels are covered. That value becomes the new "full red" — equivalent to `Enhance Contrast saturated=0.35` but applied to the recovered signal.
   - Pre-compute a 256-entry lookup that linearly maps `0…topVal` onto `0…255`, clipping above.
   - Allocate a fresh black RGB image and, for each pixel, write `lut[d] << 16` so the scaled red excess lands in the R byte with G and B at zero. Save as PNG.

   This pixel-level construction sidesteps ImageJ's LUT + `RGB Color` path, whose auto-stretching display range would otherwise paint the noise floor pink.

2. **3-color (really 4-channel) composite:**
   - Split the original RGB into R, G, B planes; make an 8-bit luminance copy as the gray phase-contrast layer.
   - **Merge Channels** with `c1=red, c2=green, c3=blue, c4=gray` and flatten to RGB. This gives an additive blend of all four layers, but red can wash out where another channel is also bright at the same pixel.
   - **Overlay the cleaned red signal on top** by alpha-blending pixel-by-pixel: `redI = lut[d]` acts as alpha, and the pixel is interpolated from the composite base (`redI=0`) toward pure red `(255, 0, 0)` (`redI=255`). The effect is that red sits visually above gray/green/blue wherever there's real red signal. Save as PNG.
