Include %occStatus

/// The Baskets screen: which baskets can be packed on the day they are wanted, and what the rest are waiting for.
Class CrunchCo.Screens.Baskets
{

/// {plan, recent: the outlook for each view of demand, with onTimeKept: baskets on time when scarce components are kept for the
/// baskets that earn most; names; short: components with an open shortage issue; checkedTo: the last day a shortage is raised for}.
ClassMethod Read() As %DynamicObject
{
    set out = ##class(CrunchCo.Screens.Tasks).Frame(), out.names = {}, out.short = []
    set out.checkedTo = ##class(CrunchCo.Clock).Date(##class(CrunchCo.Settings).Get("ShortageWindowDays") - 1)
    for view = "plan", "recent" {
        set outlook = ##class(CrunchCo.BasketOutlook).Read(view), kept = ##class(CrunchCo.BasketOutlook).Read(view_"-hold")
        if $isobject(outlook) set outlook.onTimeKept = kept.onTime
        do out.%Set(view, outlook)
    }
    set names = ##class(CrunchCo.Screens.Tasks).Run("select uid, name from SC_Data.Product")
    while names.%Next() { do out.names.%Set(names.%Get("uid"), names.%Get("name")) }
    set short = ##class(CrunchCo.Screens.Tasks).Run("select impactedObjectId as id from SC_Data.Issue where triggerObjectId = ? and status <> ?", "CCComponentShort", "closed")
    while short.%Next() { do out.short.%Push(short.%Get("id")) }
    return out
}

}
