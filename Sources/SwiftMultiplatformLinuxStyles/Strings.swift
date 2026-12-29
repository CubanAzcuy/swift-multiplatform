// The words the controls say by themselves, in the languages listed here; English in every other.
#if os(Linux)
import SwiftMultiplatformFoundation

enum LinuxStrings {
    /// Set by tests; else the language of the session.
    nonisolated(unsafe) static var language = Locale.current.language.languageCode?.identifier ?? "en"

    static let languages = ["de", "es", "fr", "it", "pt"]
    /// By the English text, in the order of `languages`. `%@` is the control's name.
    static let words: [String: [String]] = [
        "Search": ["Suchen", "Buscar", "Rechercher", "Cerca", "Pesquisar"],
        "Clear": ["Löschen", "Borrar", "Effacer", "Cancella", "Limpar"],
        "Close": ["Schließen", "Cerrar", "Fermer", "Chiudi", "Fechar"],
        "Less %@": ["%@ verringern", "Reducir %@", "Réduire %@", "Riduci %@", "Diminuir %@"],
        "More %@": ["%@ erhöhen", "Aumentar %@", "Augmenter %@", "Aumenta %@", "Aumentar %@"],
        "Expanded": ["Ausgeklappt", "Desplegado", "Développé", "Espanso", "Expandido"],
        "Collapsed": ["Eingeklappt", "Contraído", "Réduit", "Compresso", "Recolhido"],
        "Previous month": ["Vorheriger Monat", "Mes anterior", "Mois précédent", "Mese precedente", "Mês anterior"],
        "Next month": ["Nächster Monat", "Mes siguiente", "Mois suivant", "Mese successivo", "Próximo mês"],
        "Previous year": ["Vorheriges Jahr", "Año anterior", "Année précédente", "Anno precedente", "Ano anterior"],
        "Next year": ["Nächstes Jahr", "Año siguiente", "Année suivante", "Anno successivo", "Próximo ano"],
        "Previous": ["Zurück", "Anterior", "Précédent", "Precedente", "Anterior"],
        "Next": ["Weiter", "Siguiente", "Suivant", "Successivo", "Próximo"],
        "Days": ["Tage", "Días", "Jours", "Giorni", "Dias"],
        "Months": ["Monate", "Meses", "Mois", "Mesi", "Meses"],
        "Years": ["Jahre", "Años", "Années", "Anni", "Anos"],
        "Today": ["Heute", "Hoy", "Aujourd’hui", "Oggi", "Hoje"],
        "Cancel": ["Abbrechen", "Cancelar", "Annuler", "Annulla", "Cancelar"],
        "Select": ["Auswählen", "Seleccionar", "Sélectionner", "Seleziona", "Selecionar"],
        "OK": ["OK", "Aceptar", "OK", "OK", "OK"],
        "Date": ["Datum", "Fecha", "Date", "Data", "Data"],
        "Time": ["Uhrzeit", "Hora", "Heure", "Ora", "Hora"],
        "Choose %@": ["%@ auswählen", "Elegir %@", "Choisir %@", "Scegli %@", "Escolher %@"],
        "hour": ["Stunde", "hora", "heure", "ora", "hora"],
        "minute": ["Minute", "minuto", "minute", "minuto", "minuto"],
        "Later hour": ["Spätere Stunde", "Hora posterior", "Heure suivante", "Ora successiva", "Hora seguinte"],
        "Earlier hour": ["Frühere Stunde", "Hora anterior", "Heure précédente", "Ora precedente", "Hora anterior"],
        "Later minute": ["Spätere Minute", "Minuto posterior", "Minute suivante", "Minuto successivo", "Minuto seguinte"],
        "Earlier minute": ["Frühere Minute", "Minuto anterior", "Minute précédente", "Minuto precedente", "Minuto anterior"],
    ]
    private static let monthNames: [[String]] = [
        ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"],
        ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"],
        ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"],
        ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"],
        ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"],
    ]
    private static let dayNames: [[String]] = [
        ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"],
        ["lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo"],
        ["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche"],
        ["lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato", "domenica"],
        ["segunda-feira", "terça-feira", "quarta-feira", "quinta-feira", "sexta-feira", "sábado", "domingo"],
    ]
    private static let englishMonths = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    private static let englishDays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    static var months: [String] { languages.firstIndex(of: language).map { monthNames[$0] } ?? englishMonths }
    static var weekdays: [String] { languages.firstIndex(of: language).map { dayNames[$0] } ?? englishDays }
}

func linuxText(_ english: String) -> String {
    LinuxStrings.languages.firstIndex(of: LinuxStrings.language).flatMap { LinuxStrings.words[english]?[$0] } ?? english
}
/// `english` with the control's name in the place of `%@`.
func linuxText(_ english: String, _ name: String) -> String {
    let parts = linuxText(english).split(separator: "@", omittingEmptySubsequences: false)
    return parts.count == 2 ? parts[0].dropLast() + name + parts[1] : english
}
#endif
