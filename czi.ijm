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
    // place that value in the R channel of a fresh RGB output (G=B=0). Gray
    // pixels (R=G=B) and blue-dominant pixels (B>R) cancel to 0 -> black;
    // only true red excess survives. Then auto-stretch the result so the
    // brightest 0.35% of non-zero pixels saturate to full red — same shape
    // as Enhance Contrast saturated=0.35 in processCZI.
    w = getWidth();
    h = getHeight();
    n = w * h;

    signal = newArray(n);
    hist = newArray(256);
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
            hist[d] += 1;
        }
    }

    // Find the saturation threshold: walk down from 255 until the running
    // tally covers 0.35% of the non-zero signal pixels.
    nNonZero = n - hist[0];
    topVal = 1;
    if (nNonZero > 0) {
        target = nNonZero * 0.0035;
        if (target < 1) target = 1;
        accum = 0;
        for (i = 255; i >= 1; i--) {
            accum += hist[i];
            if (accum >= target) {
                topVal = i;
                break;
            }
        }
        if (topVal < 1) topVal = 1;
    }

    // Pre-compute the 256-entry scaling lookup so the write pass stays tight.
    lut = newArray(256);
    for (i = 0; i < 256; i++) {
        s = i * 255 / topVal;
        if (s > 255) s = 255;
        lut[i] = floor(s);
    }

    newImage("c1_out", "RGB black", w, h, 1);
    for (y = 0; y < h; y++) {
        for (x = 0; x < w; x++) {
            setPixel(x, y, lut[signal[y * w + x]] << 16);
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

    // Draw the cleaned red signal on top via alpha blending so red stays
    // visible above gray/green/blue at the same pixel. The 4-channel additive
    // merge alone can wash red out where another channel is also bright;
    // here, redI scales the blend from base (redI=0) toward pure red
    // (redI=255), making the red layer effectively the topmost one.
    for (y = 0; y < h; y++) {
        for (x = 0; x < w; x++) {
            redI = lut[signal[y * w + x]];
            if (redI > 0) {
                v = getPixel(x, y);
                rr = (v >> 16) & 0xFF;
                gg = (v >> 8) & 0xFF;
                bb = v & 0xFF;
                inv = 255 - redI;
                outR = floor((rr * inv + 255 * redI) / 255);
                outG = floor((gg * inv) / 255);
                outB = floor((bb * inv) / 255);
                if (outR > 255) outR = 255;
                setPixel(x, y, (outR << 16) | (outG << 8) | outB);
            }
        }
    }

    saveAs("PNG", outPath);
    close("*");
}
