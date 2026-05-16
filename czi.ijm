// --- Single-file CZI → 3-color PNG ---
inputPath  = "/Users/erik/Downloads/czi/20XgD1_1_041426_1.czi";
outputPath = "/Users/erik/Downloads/czi/output.png";

// 1. Open the CZI as a composite hyperstack
run("Bio-Formats Importer",
    "open=[" + inputPath + "] " +
    "color_mode=Composite " +
    "view=Hyperstack " +
    "stack_order=XYCZT");

// 2. If it's a z-stack, max-project (drop this block if you don't want that)
Stack.getDimensions(w, h, channels, slices, frames);
if (slices > 1) {
    run("Z Project...", "projection=[Max Intensity]");
}

// 3. Assign a color to each channel and auto-contrast
luts = newArray("Red", "Green", "Blue");           // or "Magenta","Cyan","Yellow"
for (c = 1; c <= channels && c <= luts.length; c++) {
    Stack.setChannel(c);
    run(luts[c-1]);
    run("Enhance Contrast", "saturated=0.35");      // tweak or replace with setMinAndMax()
}

// 4. Flatten the composite to a single RGB image
Stack.setDisplayMode("composite");
run("RGB Color");

// 5. Save as PNG and clean up
saveAs("PNG", outputPath);
close("*");