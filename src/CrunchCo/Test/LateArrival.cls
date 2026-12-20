/// The likely arrival of late shipments. The history is given, so the figures do not depend on the data loaded.
Class CrunchCo.Test.LateArrival Extends %UnitTest.TestCase
{

/// Of eight shipments, four came on the day, two a day late, and two, two days late.
Method History(Output history) [ Private ]
{
    kill history
    set history(0) = 4, history(1) = 2, history(2) = 2
}

Method TestOneDayLate()
{
    do ..History(.history)
    set late(1) = 100
    do $$$AssertEquals(##class(CrunchCo.LateArrival).Spread(.late, .history, 7).%ToJSON(), "[50,50,0,0,0,0,0]", "half today, half tomorrow: it did not come on the day")
}

Method TestDueToday()
{
    do ..History(.history)
    set late(0) = 80
    do $$$AssertEquals(##class(CrunchCo.LateArrival).Spread(.late, .history, 7).%ToJSON(), "[40,20,20,0,0,0,0]", "in the proportions of the history")
}

Method TestWholeUnitsAddUp()
{
    kill history
    set history(0) = 1, history(1) = 1, history(2) = 1, late(0) = 100
    do $$$AssertEquals(##class(CrunchCo.LateArrival).Spread(.late, .history, 7).%ToJSON(), "[34,33,33,0,0,0,0]", "100 units stay 100")
}

Method TestLaterThanAnyInTheHistory()
{
    do ..History(.history)
    set late(5) = 10
    do $$$AssertEquals(##class(CrunchCo.LateArrival).Spread(.late, .history, 7).%ToJSON(), "[10,0,0,0,0,0,0]", "counted today")
}

Method TestNothingLate()
{
    do ..History(.history)
    do $$$AssertEquals(##class(CrunchCo.LateArrival).Spread(.late, .history, 7).%ToJSON(), "[0,0,0,0,0,0,0]", "no units")
}

}
