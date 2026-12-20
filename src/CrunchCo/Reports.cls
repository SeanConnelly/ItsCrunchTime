/// The contents of the two reports.
Class CrunchCo.Reports
{

Parameter SUBJECT = "Short-dated stock";

/// Short-dated stock for head office: {total, components, becoming, over}.
ClassMethod ShortDated() As %DynamicObject
{
    set out = {"asOf":(##class(CrunchCo.Clock).Date()), "lastSent":(..LastSent()), "total":{"lots":0, "units":0, "onHand":0}, "components":[], "becoming":[], "over":[]}
    set lots = ##class(%SQL.Statement).%ExecDirect(, "select i.productId, p.name, i.quantity, i.expirationDate, i.status from SC_Data.ProductInventory i join SC_Data.Product p on p.uid = i.productId where i.quantity > 0 order by p.name, i.expirationDate")
    set row = ""
    while lots.%Next() {
        set units = +lots.%Get("quantity"), level = ##class(CrunchCo.Levels).Lot(units, lots.%Get("expirationDate"), lots.%Get("status")), expires = $extract(lots.%Get("expirationDate"), 1, 10)
        set out.total.onHand = out.total.onHand + units
        if level = "LeavesThisWeek" do out.becoming.%Push({"name":(lots.%Get("name")), "units":(units), "expires":(expires), "crosses":($zdate($zdateh(expires, 3) - ##class(CrunchCo.Settings).Get("ShelfDays"), 3))})
        if '((level = "ShortDated") || (level = "Hold")) continue
        if '$isobject(row) || (row.component '= lots.%Get("productId")) {
            set row = {"component":(lots.%Get("productId")), "name":(lots.%Get("name")), "lots":0, "units":0, "earliest":(expires), "decision":(..Decision(lots.%Get("productId")))}
            do out.components.%Push(row)
        }
        set row.lots = row.lots + 1, row.units = row.units + units, out.total.lots = out.total.lots + 1, out.total.units = out.total.units + units
    }
    set parts = ##class(%SQL.Statement).%ExecDirect(, "select uid, name from SC_Data.Product order by name")
    while parts.%Next() {
        if '##class(CrunchCo.Projection).IsUsed(parts.%Get("uid")) continue
        set uid = parts.%Get("uid"), all = "CANCEL,REVIEW,CHASE,KEEP"
        set cancel = ##class(CrunchCo.OrderAdvice).Units(uid, "CANCEL"), review = ##class(CrunchCo.OrderAdvice).Units(uid, "REVIEW")
        if cancel + review do out.over.%Push({"component":(uid), "name":(parts.%Get("name")), "onOrder":(##class(CrunchCo.OrderAdvice).Units(uid, all)), "value":(##class(CrunchCo.OrderAdvice).Value(uid, all)), "cancelUnits":(cancel), "cancellable":(##class(CrunchCo.OrderAdvice).Value(uid, "CANCEL")), "reviewUnits":(review), "review":(##class(CrunchCo.OrderAdvice).Value(uid, "REVIEW"))})
    }
    return out
}

/// The last decision of head office on a component: {decision, at, by, comment}, or "" when it has not decided.
ClassMethod Decision(productId As %String) As %DynamicObject
{
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select top 1 Decision, DecidedAt, DecidedBy, Note from CrunchCo_Msg.HeadOfficeDecision where ComponentId = ? order by ID desc", productId)
    if rows.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$SQLCode, rows.%SQLCODE, rows.%Message))
    if 'rows.%Next() return ""
    return {"decision":(rows.%Get("Decision")), "at":(rows.%Get("DecidedAt")), "by":(rows.%Get("DecidedBy")), "comment":(rows.%Get("Note"))}
}

/// The time the report was last sent to head office, or "".
ClassMethod LastSent() As %String
{
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select top 1 SentAt from CrunchCo_Msg.Mail where Recipient = ? and Subject %STARTSWITH ? order by ID desc", "Head office", ..#SUBJECT)
    if rows.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$SQLCode, rows.%SQLCODE, rows.%Message))
    return $select(rows.%Next(): rows.%Get("SentAt"), 1: "")
}

/// The report as a message to head office.
ClassMethod ShortDatedMail() As CrunchCo.Msg.Mail
{
    set report = ..ShortDated(), end = $char(13, 10)
    set text = ..N(report.total.units)_" units on "_report.total.lots_" lots are short-dated: "_$fnumber(report.total.units / report.total.onHand * 100, "", 1)_"% of stock on hand."_end_end_"By component: lots, units, earliest expiry, decision"_end
    set rows = report.components.%GetIterator()
    while rows.%GetNext(, .r) { set text = text_r.name_": "_r.lots_", "_..N(r.units)_", "_##class(CrunchCo.Facts).Day(r.earliest)_", "_$select($isobject(r.decision): r.decision.decision, 1: "Not decided")_end }
    set text = text_end_"Becoming short-dated this week"_end, rows = report.becoming.%GetIterator()
    while rows.%GetNext(, .r) { set text = text_r.name_": "_..N(r.units)_" units on "_##class(CrunchCo.Facts).Day(r.crosses)_end }
    set text = text_end_"Open orders that are not needed: on order, value of it, value that can be cancelled, value to review"_end, rows = report.over.%GetIterator()
    while rows.%GetNext(, .r) { set text = text_r.name_": "_..N(r.onOrder)_", $"_..N($fnumber(r.value, "", 0))_", $"_..N($fnumber(r.cancellable, "", 0))_", $"_..N($fnumber(r.review, "", 0))_end }
    set mail = ##class(CrunchCo.Msg.Mail).%New(), mail.Recipient = "Head office", mail.Subject = ..#SUBJECT_", "_##class(CrunchCo.Facts).Day(report.asOf), mail.Text = text, mail.SentAt = ##class(CrunchCo.Clock).Now()
    return mail
}

ClassMethod N(value As %Numeric) As %String [ Private ]
{
    return ##class(CrunchCo.Facts).Number(value)
}

/// The season comparison: the 2026 season as the records stood before the solution ran, beside a projection. The figures
/// are fixed, because the records change as soon as the solution works on them.
ClassMethod Season() As %DynamicObject
{
    return ##class(%DynamicObject).%FromJSON(##class(%Dictionary.CompiledXData).%OpenId($classname()_"||Season").Data)
}

XData Season [ MimeType = application/json ]
{
{
  "period": "20 Nov to 11 Dec",
  "rows": [
    ["Store shipments more than 3 days late with no known outcome","36","0 to 3","Each is checked with its carrier. Those left are ones the carrier cannot account for or cannot be asked about."],
    ["Supplier deliveries on time","59.6%","59.6%","Crunch Time SCO does not change how fast suppliers deliver."],
    ["Late purchase lines with no confirmed date","13","6 to 7","Each supplier is asked automatically. Assumes half reply within their limit."],
    ["Days an expired lot stays on the books before its write-off is raised","2 to 20","0 to 1","The write-off is raised the day a lot expires."],
    ["Order lines more than 3 days late with stock on the shelf","36","0","Each is released or moved up the day it becomes late."],
    ["Order lines needing a second shipment","6.0%","6.0% or lower","Shortages are raised before packing stops. Not quantified."],
    ["Units on order that are not needed","25,871","Up to 25,871 fewer","The buyer sees each open order and what cancelling it does."],
    ["Shipment lookups done by hand","52","0","36 store shipments and 16 inbound shipments more than 3 days late: 52. IRIS asks the carriers."]
  ]
}
}

}
