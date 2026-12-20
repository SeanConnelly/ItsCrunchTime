/// Humidity readings, and one SCO exception for each humid spell: a run of days above the limit. A spell is open while the
/// exception's action is "Open". Its days are in actionDetails.
Class CrunchCo.Operation.HumidityRecords Extends Ens.BusinessOperation
{

Parameter INVOCATION = "Queue";

Method Store(request As CrunchCo.Msg.HumidityDays, Output response As Ens.Response) As %Status
{
    set key = "", sc = $$$OK
    for {
        set new = request.Days.GetNext(.key)
        quit:(key="")||$$$ISERR(sc)
        set row = ##class(CrunchCo.HumidityReading).ByDayOpen(request.Location, $zdateh(new.Date, 3), request.Kind)
        if '$isobject(row) set row = ##class(CrunchCo.HumidityReading).%New(), row.location = request.Location, row.day = $zdateh(new.Date, 3), row.kind = request.Kind
        if (request.Kind = "Forecast") || (new.Percent > row.percent) set row.percent = new.Percent
        set row.latest = new.Percent, row.at = ##class(CrunchCo.Clock).Now(), sc = row.%Save()
    }
    return sc
}

Method UpdateSpells(request As CrunchCo.Msg.SpellCheck, Output response As Ens.Response) As %Status
{
    set spells = ##class(CrunchCo.Spells).Find(request.Location), found = spells.%GetIterator()
    set open = ##class(%SQL.Statement).%ExecDirect(, "select uid, actionDetails from SC_Data.SCException where type = ? and associatedObjectId = ? and action = ?", "Humidity", request.Location, "Open")
    while open.%Next() { set was(open.%Get("uid")) = open.%Get("actionDetails") }
    while found.%GetNext(, .spell) {
        // a run that touches an open spell is that spell, with new days
        set uid = "", same = ""
        for { set uid = $order(was(uid), 1, details)  quit:uid=""  set old = ##class(%DynamicObject).%FromJSON(details) if '(old.from ] spell.to) && '(spell.from ] old.to) set same = uid quit }
        if same = "", ##class(SC.Data.SCException).uidIndexExists("HUM-"_request.Location_"-"_spell.from) set same = "HUM-"_request.Location_"-"_spell.from
        if same = "" {
            set exception = ##class(SC.Data.SCException).%New(), exception.uid = "HUM-"_request.Location_"-"_spell.from
            set exception.type = "Humidity", exception.category = "Weather", exception.source = "CrunchCo", exception.action = "Open"
            set exception.associatedObjectType = "Location", exception.associatedObjectId = request.Location
        } else {
            kill was(same)
            set exception = ##class(SC.Data.SCException).uidIndexOpen(same), exception.action = "Open"
        }
        if (exception.actionDetails = spell.%ToJSON()) && 'exception.%IsModified() continue
        set exception.actionDetails = spell.%ToJSON()
        set exception.reason = "Relative humidity above "_spell.limit_"% for "_spell.days_" days from "_##class(CrunchCo.Facts).Day(spell.from)_" to "_##class(CrunchCo.Facts).Day(spell.to)_". Peak "_spell.peak_"%."
        set sc = exception.%Save()
        if $$$ISERR(sc) return sc
    }
    set uid = ""
    for {
        set uid = $order(was(uid))
        quit:uid=""
        set exception = ##class(SC.Data.SCException).uidIndexOpen(uid), exception.action = "Ended", sc = exception.%Save()
        if $$$ISERR(sc) return sc
    }
    return $$$OK
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="CrunchCo.Msg.HumidityDays"><Method>Store</Method></MapItem>
  <MapItem MessageType="CrunchCo.Msg.SpellCheck"><Method>UpdateSpells</Method></MapItem>
</MapItems>
}

}
