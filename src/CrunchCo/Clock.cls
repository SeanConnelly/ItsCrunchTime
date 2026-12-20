/// The day every figure is counted for, and dates as days from it. Today is day 0 here and "day one" on screen.
Class CrunchCo.Clock
{

/// Today as a $horolog day: the AsOfDate setting, or the system date when that is blank.
ClassMethod Today() As %Integer
{
    set date = ##class(CrunchCo.Settings).Get("AsOfDate")
    return $select(date = "": +$horolog, 1: $zdateh(date, 3))
}

/// Today as YYYY-MM-DD, for SQL: SELECT CrunchCo.Clock_Date()
ClassMethod Date(days As %Integer = 0) As %String [ SqlProc ]
{
    return $zdate(..Today() + days, 3)
}

/// Now as "YYYY-MM-DD HH:MM:SS": today's date with the time of day, plus some hours.
ClassMethod Now(hours As %Integer = 0) As %String
{
    set seconds = $piece($horolog, ",", 2) + (hours * 3600)
    return $zdatetime((..Today() + (seconds \ 86400))_","_(seconds # 86400), 3)
}

/// Days from today to a date or timestamp; negative for the past, "" when there is no date.
ClassMethod DaysTo(when As %String) As %Integer [ SqlProc ]
{
    return $select(when = "": "", 1: $zdateh($piece($translate(when, "T", " "), " "), 3) - ..Today())
}

}
