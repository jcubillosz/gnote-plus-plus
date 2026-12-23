import Foundation

// La configuración de un repo (`.git/config` y lo que incluya) puede pedirle a git que ejecute
// programas: `core.fsmonitor` corre en cada `git status`, los filtros `clean`/`process` al
// comparar el árbol con el índice y `textconv` en blame/diff. Esa configuración viaja con
// una carpeta copiada o descomprimida, y la app corre git sola al abrir la carpeta: sin esto,
// abrir un repo ajeno ejecuta lo que él quiera. Se anulan esas claves con `-c` (pisa a la
// configuración del repo) antes de cada comando.

// BEGIN-PURE
/// `-c` que anulan todo lo que git podría ejecutar en los comandos que usa la app (status,
/// show, blame, rev-parse). `configKeys` = salida de `git config -l -z --name-only` (claves en
/// minúscula salvo la subsección). Los hooks, el pager y el editor no se tocan: ninguno de esos
/// comandos los usa (sin TTY, sin escritura de refs). La red se corta en `GitTool.environment` y los
/// submódulos, que tienen configuración propia, con `--ignore-submodules=dirty` en el `status`.
func gitSafetyArguments(configKeys: [String]) -> [String] {
    var args = ["-c", "core.fsmonitor=false"]
    var filters: [String] = []
    var diffs: [String] = []
    for key in configKeys {
        guard let firstDot = key.firstIndex(of: "."), let lastDot = key.lastIndex(of: "."), firstDot < lastDot else { continue }
        let section = key[..<firstDot].lowercased()
        let name = key[key.index(after: lastDot)...].lowercased()
        let subsection = String(key[key.index(after: firstDot)..<lastDot])
        if section == "filter", ["clean", "smudge", "process"].contains(name), !filters.contains(subsection) {
            filters.append(subsection)
        } else if section == "diff", ["textconv", "command"].contains(name), !diffs.contains(subsection) {
            diffs.append(subsection)
        }
    }
    // Valor vacío = sin filtro (git salta un comando vacío); `required=false` evita que el
    // comando falle por el filtro ausente.
    for sub in filters {
        args += ["-c", "filter.\(sub).clean=", "-c", "filter.\(sub).smudge=",
                 "-c", "filter.\(sub).process=", "-c", "filter.\(sub).required=false"]
    }
    for sub in diffs {
        args += ["-c", "diff.\(sub).textconv=", "-c", "diff.\(sub).command="]
    }
    return args
}

/// Claves de `git config -l -z --name-only`: separadas por NUL.
func parseGitConfigKeys(_ output: Data) -> [String] {
    output.split(separator: 0).map { String(decoding: $0, as: UTF8.self) }.filter { !$0.isEmpty }
}
// END-PURE
