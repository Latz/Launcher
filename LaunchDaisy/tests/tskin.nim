import std/json
import skins, config

doAssert Skins[findSkin("lcars")].name == "LCARS" and Skins[findSkin("Blade Runner")].look == lkConsole
doAssert findSkin("") == 0 and findSkin("gibt es nicht") == 0 and Skins[0].name == "Klassisch"

# config.json: Standard, setzen, alles andere bleibt
doAssert parseConfig(DefaultJson).skin == "Klassisch"
let skinnedText = withSkin(DefaultJson, "LCARS")
doAssert parseConfig(skinnedText).skin == "LCARS" and parseConfig(skinnedText).slots == parseConfig(DefaultJson).slots
var (changedJson, defaultJson) = (parseJson(skinnedText), parseJson(DefaultJson))
changedJson.delete("skin"); defaultJson.delete("skin")
doAssert changedJson == defaultJson
doAssertRaises(ValueError): discard withSkin("{kaputt", "LCARS")   # never overwrite a broken file
echo "skin ok"
