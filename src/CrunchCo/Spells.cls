/// Humid spells in the readings of a warehouse.
Class CrunchCo.Spells
{

/// The limit in percent and the fewest days above it, from the lookup table HumidityLimit: {limit, days}.
ClassMethod Limit(location As %String) As %DynamicObject
{
    return {"limit":(+##class(CrunchCo.Facts).Lookup("HumidityLimit", location_":limit", 70)), "days":(+##class(CrunchCo.Facts).Lookup("HumidityLimit", location_":days", 1))}
}

/// Runs of days from today on which the forecast or a measured reading is above the limit:
/// [{from, to, days, peak, peakDay, limit}].
ClassMethod Find(location As %String) As %DynamicArray
{
    set rule = ..Limit(location), spells = [], spell = "", today = ##class(CrunchCo.Clock).Today(), last = ""
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select day, max(percent) as percent from CrunchCo.HumidityReading where location = ? and day >= ? group by day order by day", location, today)
    while rows.%Next() {
        set day = rows.%Get("day"), percent = rows.%Get("percent")
        if percent <= rule.limit set spell = "" continue
        if '$isobject(spell) || (day '= (last + 1)) {
            set spell = {"from":($zdate(day, 3)), "to":"", "days":0, "peak":0, "peakDay":"", "limit":(rule.limit)}
            do spells.%Push(spell)
        }
        set spell.to = $zdate(day, 3), spell.days = spell.days + 1, last = day
        if percent > spell.peak set spell.peak = +percent, spell.peakDay = $zdate(day, 3)
    }
    for i = spells.%Size() - 1:-1:0 { if spells.%Get(i).days < rule.days do spells.%Remove(i) }
    return spells
}

/// Stock that damp air harms, and what of it is due in a spell: {categories: [{category, units}], onHand, inbound}.
ClassMethod Exposed(from As %String, to As %String) As %DynamicObject
{
    set out = {"categories":[], "onHand":0, "inbound":0}
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select %EXACT(p.productCategory) as category, sum(i.quantity) as units from SC_Data.ProductInventory i join SC_Data.Product p on p.uid = i.productId where i.quantity > 0 group by p.productCategory order by 2 desc")
    while rows.%Next() {
        if '##class(CrunchCo.Facts).Lookup("HumiditySensitive", "category:"_rows.%Get("category"), 0) continue
        do out.categories.%Push({"category":(rows.%Get("category")), "units":(+rows.%Get("units"))})
        set out.onHand = out.onHand + rows.%Get("units")
    }
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select %EXACT(p.productCategory) as category, l.quantityShipped as units, isnull(s.updatedEta, s.estimatedTimeOfArrival) as due from SC_Data.SupplyShipment s join SC_Data.SupplyShipmentLine l on l.supplyShipmentId = s.uid join SC_Data.Product p on p.uid = l.productId where s.actualTimeOfArrival is null and s.cancelledDateTime is null")
    while rows.%Next() {
        set due = $extract(rows.%Get("due"), 1, 10)
        if (from ] due) || (due ] to) || '##class(CrunchCo.Facts).Lookup("HumiditySensitive", "category:"_rows.%Get("category"), 0) continue
        set out.inbound = out.inbound + rows.%Get("units")
    }
    return out
}

/// The location the screens show humidity for: the first one with a limit in the lookup table HumidityLimit.
ClassMethod Location() As %String
{
    &sql(select top 1 KeyName into :key from Ens_Util.LookupTable where TableName = 'HumidityLimit' order by KeyName)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return $piece($get(key), ":")
}

}
