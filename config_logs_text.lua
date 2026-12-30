-- Texts of the Discord logs. English and Romanian are included; every other language can be added here.
-- To add one: copy the whole 'ro' table, rename it (for example 'de') and translate the RIGHT side only.
-- The language used is LogsText.Locale, or Config.Locale of the script when it is empty.
-- To change the English wording, edit the right side of the 'en' table.
LogsText = {
    Locale = nil,   -- nil = same language as the script, or 'en', 'ro', 'de' ...

    en = {
        ['Action'] = 'Action',
        ['Amount'] = 'Amount',
        ['Big money change'] = 'Big money change',
        ['Count'] = 'Count',
        ['Discord bonus'] = 'Discord bonus',
        ['Money'] = 'Money',
        ['Player'] = 'Player',
        ['Reason'] = 'Reason',
        ['Too many requests'] = 'Too many requests',
    },

    ro = {
        ['Action'] = 'Actiune',
        ['Amount'] = 'Suma',
        ['Big money change'] = 'Suma mare de bani',
        ['Count'] = 'Numar',
        ['Discord bonus'] = 'Bonus Discord',
        ['Money'] = 'Bani',
        ['Player'] = 'Jucator',
        ['Reason'] = 'Motiv',
        ['Too many requests'] = 'Prea multe cereri',
    },
}
