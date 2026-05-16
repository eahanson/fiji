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

    // --- Extract red channel as its own PNG (C1) ---
    run("Duplicate...", "title=for_c1");
    run("Split Channels");
    selectWindow("for_c1 (green)"); close();
    selectWindow("for_c1 (blue)");  close();
    selectWindow("for_c1 (red)");
    run("Red");
    run("RGB Color");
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
