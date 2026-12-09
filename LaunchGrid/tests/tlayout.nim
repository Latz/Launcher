import ../src/layout

doAssert sc(112, 96) == 112 and sc(112, 144) == 168 and sc(10, 120) == 13
doAssert winSize(96) == (388, 384)
doAssert tileRect(0, 96) == (16, 16, 128, 120)
doAssert tileRect(4, 96) == (138, 130, 250, 234)
doAssert hitTest(20, 20, 96) == 0
doAssert hitTest(250, 234, 96) == -1   # exklusive Kante
doAssert hitTest(132, 20, 96) == -1    # Lücke
doAssert hitTest(240, 230, 96) == 4
doAssert hitTest(370, 370, 96) == -1
doAssert hitTest(140, 300, 192 div 2) == 7
doAssert ellipsize("Explorer") == "Explorer"
doAssert ellipsize("Windows-Terminal-X") == "Windows-Termi…"
doAssert ellipsize("Ärzteverzeichnis!!") == "Ärzteverzeich…"
