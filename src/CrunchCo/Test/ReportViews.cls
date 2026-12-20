/// The views a reporting tool reads (package CrunchCo.BI) give the figures the Dashboard shows. Reads only.
Class CrunchCo.Test.ReportViews Extends %UnitTest.TestCase
{

Method One(sql As %String, args...) As %String
{
    set rows = ##class(%SQL.Statement).%ExecDirect(, sql, args...)
    do $$$AssertTrue(rows.%SQLCODE >= 0, "Read: "_sql)
    return $select(rows.%Next(): rows.%GetData(1), 1: "")
}

/// The Dashboard's figures. SCO's KPI calls read the web request, so there has to be one.
Method Dashboard() As %DynamicObject
{
    new %request
    set %request = ##class(%CSP.Request).%New()
    return ##class(CrunchCo.Screens.Dashboard).Read()
}

Method TestUnitsAgreeWithTheDashboard()
{
    set dashboard = ..Dashboard()
    do $$$AssertEquals(+..One("select sum(Units) from CrunchCo_BI.Outstanding where Stage = ?", "Not shipped"), +dashboard.onOrder.units, "On order, not shipped")
    do $$$AssertEquals(+..One("select sum(Units) from CrunchCo_BI.Outstanding where Stage = ?", "On the way"), +dashboard.inTransit.units, "In transit")
    do $$$AssertEquals(+..One("select count(distinct Record) from CrunchCo_BI.Outstanding where Stage = ? and DueOn < CrunchCo_BI.Today()", "On the way"), +dashboard.inTransit.pastExpected, "Shipments past expected arrival")
}

Method TestOnTimeAgreesWithTheKpi()
{
    set suppliers = ..Dashboard().suppliers.%GetIterator()
    while suppliers.%GetNext(, .supplier) {
        set onTime = ..One("select 100.0 * sum(a.OnTime) / count(*) from CrunchCo_BI.Arrival a join CrunchCo_BI.Supplier s on s.SupplierId = a.SupplierId where s.Supplier = ?", supplier.name)
        do $$$AssertEquals(+$fnumber(onTime, "", 1), +supplier.percent, supplier.name)
    }
}

}
