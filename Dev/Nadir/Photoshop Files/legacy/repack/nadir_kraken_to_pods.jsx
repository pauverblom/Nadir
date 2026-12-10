// ---------------------------------------------------------------------------
// Nadir: move the green Kraken danger sign from the band onto the two RCS pods.
// Works on the ACTIVE document (the organized/packed PSD, packed UV layout) and
// does NOT save: check it, then save yourself (or Edit > Undo to go back).
// The "Kraken" layer keeps its name, blend mode and position in the stack.
// Placement checked with a Blender render: ~6 cm sign, upright, just below the
// pod's V-shaped top edge. The pod face UVs are squashed across, which is why
// the sign is stretched 1.25x one way and 0.38x the other here.
// ---------------------------------------------------------------------------
#target photoshop
app.bringToFront();
var cTID = function (s) { return charIDToTypeID(s); };
var KRAKEN_ID = 389;
var SRC = [745, 1709, 37, 32];                   // x, y, w, h of the band copy that is upright on the hull
var TARGETS = [[740, 1511.5], [436, 1511.5]];    // centres on the 0 deg and 180 deg pod faces
var ALONG = 40, ACROSS = 14;                     // final size in px (wide x tall on the canvas)

function selectById(id) {
    var d = new ActionDescriptor(), r = new ActionReference();
    r.putIdentifier(cTID('Lyr '), id); d.putReference(cTID('null'), r);
    d.putBoolean(cTID('MkVs'), false);
    executeAction(cTID('slct'), d, DialogModes.NO);
}
function px(v) { return v.as('px'); }
function centre(L) { var b = L.bounds; return [(px(b[0]) + px(b[2])) / 2, (px(b[1]) + px(b[3])) / 2]; }

var DOC = app.activeDocument;
var oldUnits = app.preferences.rulerUnits; app.preferences.rulerUnits = Units.PIXELS;
try {
    selectById(KRAKEN_ID);
    var K = DOC.activeLayer;
    if (K.name != 'Kraken') throw new Error('Layer ' + KRAKEN_ID + ' is "' + K.name + '", expected "Kraken". Is the packed/organized PSD the active document?');
    var wasVis = K.visible; K.visible = true;
    // 1. copy the sign
    DOC.selection.select([[SRC[0], SRC[1]], [SRC[0] + SRC[2], SRC[1]], [SRC[0] + SRC[2], SRC[1] + SRC[3]], [SRC[0], SRC[1] + SRC[3]]]);
    executeAction(cTID('CpTL'), undefined, DialogModes.NO);
    DOC.selection.deselect();
    var P = DOC.activeLayer;
    P.blendMode = BlendMode.NORMAL; P.opacity = 100;
    // 2. orient and size it for the pod face (rotate 90 deg counter-clockwise, then stretch)
    P.rotate(-90, AnchorPosition.MIDDLECENTER);
    var b = P.bounds, w = px(b[2]) - px(b[0]), h = px(b[3]) - px(b[1]);
    P.resize(ALONG / w * 100, ACROSS / h * 100, AnchorPosition.MIDDLECENTER);
    var c = centre(P); P.translate(TARGETS[0][0] - c[0], TARGETS[0][1] - c[1]);
    // 3. second pod
    var P2 = P.duplicate();
    c = centre(P2); P2.translate(TARGETS[1][0] - c[0], TARGETS[1][1] - c[1]);
    // 4. empty the old Kraken layer and merge the two pod signs into it
    selectById(KRAKEN_ID);
    DOC.selection.selectAll(); DOC.selection.clear(); DOC.selection.deselect();
    P2.merge();               // into P
    DOC.activeLayer.merge();  // into Kraken
    DOC.activeLayer.visible = wasVis;
    alert('Kraken sign moved onto both RCS pods. Check it, then save.');
} catch (e) {
    alert('Kraken move failed: ' + e.message);
} finally {
    app.preferences.rulerUnits = oldUnits;
}
