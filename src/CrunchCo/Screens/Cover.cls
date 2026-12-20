Include %occStatus

/// The component chart: stock that can ship, day by day, as far as the setting says.
Class CrunchCo.Screens.Cover
{

ClassMethod Read(productId As %String) As %DynamicObject
{
    if '##class(CrunchCo.Projection).IsUsed(productId) return ""
    set run = ##class(CrunchCo.Projection).Run(productId, ##class(CrunchCo.Settings).Get("ChartDays")), level = ##class(CrunchCo.Projection).Level(productId)
    set out = {"component":(productId), "name":(##class(CrunchCo.Facts).Name(productId)), "level":(level), "asOf":(##class(CrunchCo.Clock).Date()), "to":(run.days.%Get(run.days.%Size() - 1).date),
        "checkedTo":(##class(CrunchCo.Clock).Date(##class(CrunchCo.Settings).Get($select(level = "Over": "ChartDays", 1: "ShortageWindowDays")) - 1)), "canShip":(run.canShip), "upper":(+..Upper(productId)), "series":[], "shortDated":[]}
    set days = run.days.%GetIterator()
    while days.%GetNext(, .day) {
        do out.series.%Push(day.stock)
        if day.leaving do out.shortDated.%Push({"date":(day.date), "units":(day.leaving)})
    }
    return out
}

/// The upper stock threshold of a component in SCO.
ClassMethod Upper(productId As %String) As %Integer
{
    set upper = 0
    &sql(select top 1 quantityUpperThreshold into :upper from SC_Data.InventoryThreshold where productId = :productId)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return upper
}

}
