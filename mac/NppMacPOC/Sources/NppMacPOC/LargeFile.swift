import Foundation

// BEGIN-PURE
/// Muestra que se le da a uchardet en archivos grandes: la detección sobre cientos de MB cuesta
/// segundos y la primera parte basta para decidir.
let encodingDetectionSampleBytes = 1_048_576

/// Estrictamente mayor que el umbral: un archivo justo en el umbral sigue siendo normal.
func isLargeFile(byteCount: Int, thresholdMB: Int) -> Bool {
    byteCount > thresholdMB * 1_048_576
}

func clampedLargeFileThreshold(_ mb: Int) -> Int {
    min(1000, max(10, mb))
}

func needsLargeOpenConfirmation(byteCount: Int) -> Bool {
    byteCount > 500 * 1_048_576
}
// END-PURE
