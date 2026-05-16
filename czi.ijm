inputDir  = getDirectory("Input folder");
outputDir = getDirectory("Output folder");
list = getFileList(inputDir);

setBatchMode(true);
for (i = 0; i < list.length; i++) {
    lname = toLowerCase(list[i]);
    name  = list[i];

    if (endsWith(lname, ".czi")) {
        if (lengthOf(name) > 11) {
            stem    = substring(name, 7, lengthOf(name) - 4);
            outName = "3col" + stem + ".png";
            c1Name  = "C1-"  + stem + ".png";
            processCZI(inputDir + name, outputDir + outName, outputDir + c1Name);
        }
    }
    else if (endsWith(lname, "_overlay.jpg")) {
        if (lengthOf(name) > 19) {
            stem    = substring(name, 7, lengthOf(name) - 12);
            outName = "3col" + stem + "_overlay.png";
            c1Name  = "C1-"  + stem + "_overlay.png";
            processJPEG(inputDir + name, outputDir + outName, outputDir + c1Name);
        }
    }
}
setBatchMode(false);

function processCZI(inPath, outPath, c1Path) {
    run("Bio-Formats Importer",
        "open=[" + inPath + "] color_mode=Composite view=Hyperstack stack_order=XYCZT");
    Stack.getDimensions(w, h, channels, slices, frames);
    if (slices > 1) run("Z Project...", "projection=[Max Intensity]");

    origID = getImageID();

    // --- Extract channel 1 as its own PNG ---
    run("Duplicate...", "duplicate channels=1");
    run("Red");
    run("Enhance Contrast", "saturated=0.35");
    run("RGB Color");
    saveAs("PNG", c1Path);
    close();

    // --- Back to the original for the 3-color composite ---
    selectImage(origID);
    luts = newArray("Red", "Green", "Blue");
    for (c = 1; c <= channels && c <= luts.length; c++) {
        Stack.setChannel(c);
        run(luts[c-1]);
        run("Enhance Contrast", "saturated=0.35");
    }
    run("RGB Color");
    saveAs("PNG", outPath);
    close("*");
}

function processJPEG(inPath, outPath, c1Path) {
    open(inPath);
    origID = getImageID();

    // --- Extract red signal as its own PNG (C1) ---
    // For each input pixel, compute R - max(G, B) (clipped to [0, 255]) and
    // place that value directly in the R channel of a fresh RGB output, with
    // G and B at zero. Gray pixels (R=G=B) and pure blue pixels (B>R) cancel
    // to ~0 -> black; only true red excess survives -> red. Done pixel by
    // pixel to bypass the Red LUT + RGB Color path, whose display-range
    // auto-stretching kept washing the noise floor red.
    w = getWidth();
    h = getHeight();

    signal = newArray(w * h);
    for (y = 0; y < h; y++) {
        for (x = 0; x < w; x++) {
            v = getPixel(x, y);
            r = (v >> 16) & 0xFF;
            g = (v >> 8) & 0xFF;
            b = v & 0xFF;
            m = g;
            if (b > m) m = b;
            d = r - m;
            if (d < 0) d = 0;
            signal[y * w + x] = d;
        }
    }

    newImage("c1_out", "RGB black", w, h, 1);
    for (y = 0; y < h; y++) {
        for (x = 0; x < w; x++) {
            setPixel(x, y, signal[y * w + x] << 16);
        }
    }
    saveAs("PNG", c1Path);
    close();

    // --- Build 4-channel composite: red, green, blue, gray ---
    selectImage(origID);
    run("Duplicate...", "title=split_me");
    run("Split Channels");                          // -> split_me (red), (green), (blue)

    selectImage(origID);
    run("Duplicate...", "title=gray_channel");
    run("8-bit");                                   // RGB -> luminance grayscale

    run("Merge Channels...",
        "c1=[split_me (red)] " +
        "c2=[split_me (green)] " +
        "c3=[split_me (blue)] " +
        "c4=gray_channel " +
        "create");

    run("RGB Color");
    saveAs("PNG", outPath);
    close("*");
}
