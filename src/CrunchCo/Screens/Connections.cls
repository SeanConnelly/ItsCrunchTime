Include %occStatus

/// How each outside system is answering, from the messages of the production items that talk to it.
Class CrunchCo.Screens.Connections
{

/// System names and the production items that talk to them.
ClassMethod Systems() As %DynamicArray
{
    return [{"system":"Bayline WMS", "items":["Warehouse System"]}, {"system":"Ledgerline", "items":["Purchasing System"]}, {"system":"UPS", "items":["Carrier Tracking UPS"]}, {"system":"FedEx", "items":["Carrier Tracking FedEx"]}, {"system":"DHL", "items":["Carrier Tracking DHL"]},
        {"system":"Suppliers", "items":["Supplier Messages"]}, {"system":"Weather service", "items":["Weather Service"]}, {"system":"Dock humidity sensor", "items":[]}]
}

/// [{system, answering, since, last, today, waiting}]: the time of the last answer, the messages since midnight, and those
/// waiting to be sent.
ClassMethod Read() As %DynamicArray
{
    set out = ..Systems(), systems = out.%GetIterator()
    while systems.%GetNext(, .s) {
        set s.today = 0, s.waiting = 0, s.last = "", s.since = "", failed = ""
        set items = s.items.%GetIterator()
        while items.%GetNext(, .item) {
            set sent = ##class(CrunchCo.Screens.Tasks).Run("select count(*) as n from Ens.MessageHeader where TargetConfigName = ? and Type = 1 and TimeCreated >= current_date", item)
            do sent.%Next()
            set s.today = s.today + sent.%Get("n"), s.waiting = s.waiting + ##class(Ens.Queue).GetCount(item)
            set answers = ##class(CrunchCo.Screens.Tasks).Run("select max(case when IsError = 1 then null else TimeProcessed end) as good, max(case when IsError = 1 then TimeProcessed end) as bad from Ens.MessageHeader where SourceConfigName = ? and Type = 2", item)
            do answers.%Next()
            if answers.%Get("good") ] s.last set s.last = answers.%Get("good")
            if answers.%Get("bad") ] failed set failed = answers.%Get("bad")
            // a message being tried again: it was sent some time ago and has no answer
            set trying = ##class(CrunchCo.Screens.Tasks).Run("select min(TimeCreated) as since from Ens.MessageHeader where TargetConfigName = ? and Type = 1 and Invocation = 2 and Status in (1, 2) and TimeCreated < dateadd('ss', -10, getdate())", item)
            if (item '= "Supplier Messages") && trying.%Next() && (trying.%Get("since") ] failed) set failed = trying.%Get("since")
        }
        if s.system = "Dock humidity sensor" {
            set today = ##class(CrunchCo.Clock).Today()
            &sql(select max("at") into :at from CrunchCo.HumidityReading where kind = 'Measured' and day = :today)
            if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
            set s.last = $get(at)
            &sql(select count(*) into :n from CrunchCo_Msg.HumidityCheck q join Ens.MessageHeader h on h.MessageBodyId = q.ID and h.MessageBodyClassName = 'CrunchCo.Msg.HumidityCheck' where q.Measured is not null and h.TimeCreated >= current_date)
            if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
            set s.today = +$get(n)
        }
        if failed ] s.last set s.since = $extract(failed, 12, 16)
        do s.%Set("answering", s.since = "", "boolean"), s.%Remove("items")
        set s.last = $extract(s.last, 12, 16)
    }
    return out
}

/// The systems that are not answering.
ClassMethod Failing() As %DynamicArray
{
    set all = ..Read()
    for i = all.%Size() - 1:-1:0 { if all.%Get(i).answering do all.%Remove(i) }
    return all
}

}
