Include %occStatus

/// What to do with an open purchase order line: one row for each line with units still to ship. Worked out by
/// <class>CrunchCo.OrderRules</class> whenever a record it depends on changes, and read by the Component cover cube, Scenario
/// Analysis and the screens.
/// sco-lint allow R01: a custom attribute on SC.Data.PurchaseOrderLine cannot be removed again; not without the owner's say
Class CrunchCo.OrderAdvice Extends %Persistent
{

Property LineId As %String(MAXLEN = 128) [ Required ];

Property Component As %String(MAXLEN = 64);

/// CANCEL: not needed in any case tested. REVIEW: look again before it ships. CHASE: it should have shipped. KEEP: needed.
Property Action As %String(VALUELIST = ",CANCEL,REVIEW,CHASE,KEEP");

/// CANCEL: never, or ask (it may have shipped already). REVIEW: minimum, or harder. CHASE: late. KEEP: needed, or why
/// nothing is recommended: plan, orders or record.
Property Reason As %String(MAXLEN = 16);

Property Units As %Integer;

Property Value As %Numeric(SCALE = 2);

/// The last day to ask the supplier to cancel the line.
Property AskBy As %String(MAXLEN = 10);

Index ByLine On LineId [ Unique ];

Index ByComponent On (Component, Action);

/// Is a row one of these answers (separated by commas)? An answer is an action, or one of its reasons: REVIEW, or only MINIMUM.
ClassMethod Is(row As %SQL.StatementResult, answers As %String) As %Boolean [ Private ]
{
    set list = $listfromstring(answers)
    return $listfind(list, row.%Get("Action")) || $listfind(list, row.%Get("Reason"))
}

/// The lines of a component with one of these answers, the first to ask about first.
ClassMethod Lines(component As %String, answers As %String) As %List
{
    set list = "", rows = ..Rows(component)
    while rows.%Next() { if ..Is(rows, answers) set list = list_$listbuild(rows.%Get("LineId")) }
    return list
}

/// Can this line be cancelled?
ClassMethod IsCancel(lineId As %String) As %Boolean
{
    set advice = ..ByLineOpen(lineId)
    return $select($isobject(advice): advice.Action = "CANCEL", 1: 0)
}

/// Their units.
ClassMethod Units(component As %String, answers As %String) As %Integer
{
    set units = 0, rows = ..Rows(component)
    while rows.%Next() { if ..Is(rows, answers) set units = units + rows.%Get("Units") }
    return units
}

/// What they cost.
ClassMethod Value(component As %String, answers As %String) As %Numeric
{
    set value = 0, rows = ..Rows(component)
    while rows.%Next() { if ..Is(rows, answers) set value = value + rows.%Get("Value") }
    return value
}

ClassMethod Rows(component As %String) As %SQL.StatementResult
{
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select LineId, Action, Reason, Units, Value, AskBy from CrunchCo.OrderAdvice where Component = ? order by AskBy, LineId", component)
    if rows.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$SQLCode, rows.%SQLCODE, rows.%Message))
    return rows
}

}
