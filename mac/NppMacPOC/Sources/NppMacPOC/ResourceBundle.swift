import Foundation

// El `Bundle.module` que genera SwiftPM busca el bundle de recursos en la RAÍZ del .app
// (`GNote++.app/NppMacPOC_NppMacPOC.bundle`) y, si no está, en la ruta absoluta de `.build` de la
// máquina que compiló. En el .app el bundle va en Contents/Resources (en la raíz rompe la firma),
// así que solo funcionaba donde existía esa carpeta de build: en cualquier otro Mac, o tras borrar
// `.build`, la app moría al arrancar. Todo recurso pasa por `Bundle.appResources`.

let resourceBundleName = "NppMacPOC_NppMacPOC.bundle"

// BEGIN-PURE
/// Bundle de recursos dentro de `resourcesDirectory` (Contents/Resources del .app), o nil.
func resourceBundle(in resourcesDirectory: URL?) -> Bundle? {
    guard let resourcesDirectory else { return nil }
    let url = resourcesDirectory.appendingPathComponent(resourceBundleName, isDirectory: true)
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
        return nil
    }
    return Bundle(url: url)
}
// END-PURE

extension Bundle {
    /// Dentro del .app: Contents/Resources. Con `swift run`/`swift test` no hay .app y vale el
    /// accesor de SwiftPM (el bundle está junto al ejecutable en `.build`).
    static let appResources: Bundle = resourceBundle(in: Bundle.main.resourceURL) ?? .module
}
