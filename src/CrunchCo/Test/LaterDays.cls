/// The test environment is opened on days after it was installed. Its own day stays 11 Dec 2026, and SCO goes on stamping the
/// system date.
Class CrunchCo.Test.LaterDays Extends %UnitTest.TestCase
{

Method OnBeforeOneTest(name As %String) As %Status
{
    tstart
    return ##class(CrunchCo.Settings).Set("AsOfDate", "2026-12-11")
}

Method OnAfterOneTest(name As %String) As %Status
{
    trollback
    return $$$OK
}

Method TestWhatWasDoneEarlierIsStillToday()
{
    for days = 0, 1, 30 {
        do $$$AssertEquals(##class(CrunchCo.Screens.Tasks).AsOf($zdate($horolog - days, 3)_" 10:15:00"), "2026-12-11 10:15", "closed "_days_" days ago")
    }
}

Method TestOnALiveSiteTheDateIsSCOs()
{
    do ##class(CrunchCo.Settings).Set("AsOfDate", "")
    do $$$AssertEquals(##class(CrunchCo.Screens.Tasks).AsOf("2026-11-30 10:15:00"), "2026-11-30 10:15", "the date SCO stamped")
}

}
