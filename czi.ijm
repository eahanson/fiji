inputDir  = getDirectory("Input folder");
outputDir = getDirectory("Output folder");
list = getFileList(inputDir);

setBatchMode(true);
for (i = 0; i < list.length; i++) {
    if (endsWith(toLowerCase(list[i]), ".czi")) {
        name = list[i];
        if (lengthOf(name) > 11) {
            stem    = substring(name, 7, lengthOf(name) - 4);
            outName = "3col" + stem + ".png";
            c1Name  = "C1-"  + stem + ".png";
            processOne(inputDir + name, outputDir + outName, outputDir + c1Name);
        }
    }
}
setBatchMode(false);

function processOne(inPath, outPath, c1Path) {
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
