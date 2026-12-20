/// The solution's settings, kept in System Default Settings so the warehouse can read and change them in the
/// Management Portal (Interoperability, Configure, System Default Settings) with no compile.
/// <p>Each setting is a row for production <b>CrunchCo.Production</b> with item and host class "*". The names, their
/// installed values and what each means are in the XData block <b>Defaults</b>; <method>Install</method> creates
/// the rows that are missing and never overwrites a value somebody changed. The same block lists the lookup
/// tables the solution reads (Interoperability, Configure, Data Lookup Tables).</p>
/// <p>Settings of one production item (the analysis queue interval, the cube refresh interval, who is asked per
/// kind of issue) are item settings in <class>CrunchCo.Production</class>, not here.</p>
Class CrunchCo.Settings
{

/// The production the rows belong to.
Parameter PRODUCTION = "CrunchCo.Production";

/// The value of a setting; the installed value when the row has been deleted.
ClassMethod Get(name As %String) As %String
{
    if ##class(Ens.Config.DefaultSettings).%GetSetting(..#PRODUCTION, "*", "*", "", name, .value) return value
    return ..Installed(name)
}

/// The value a setting is installed with (from the Defaults block), or "" when there is no such setting.
ClassMethod Installed(name As %String) As %String
{
    set it = ..Defaults().settings.%GetIterator()
    while it.%GetNext(, .s) { if s.name = name return s.value }
    return ""
}

/// Change a setting (the installer uses it for the as-of date of the demonstration data).
ClassMethod Set(name As %String, value As %String) As %Status
{
    set row = ##class(Ens.Config.DefaultSettings).%OpenId(..#PRODUCTION_"||*||*||"_name)
    if '$isobject(row) return $$$ERROR($$$GeneralError, "No setting named "_name)
    set row.SettingValue = value
    return row.%Save()
}

/// Create the settings and lookup table rows that do not exist yet. Safe to run again.
ClassMethod Install() As %Status
{
    set sc = $$$OK, defaults = ..Defaults()
    set it = defaults.settings.%GetIterator()
    while it.%GetNext(, .s) && $$$ISOK(sc) {
        if ##class(Ens.Config.DefaultSettings).%ExistsId(..#PRODUCTION_"||*||*||"_s.name) continue
        set row = ##class(Ens.Config.DefaultSettings).%New()
        set row.ProductionName = ..#PRODUCTION, row.ItemName = "*", row.HostClassName = "*"
        set row.SettingName = s.name, row.SettingValue = s.value, row.Description = s.description
        set sc = row.%Save()
    }
    set it = defaults.lookups.%GetIterator()
    while it.%GetNext(, .l) && $$$ISOK(sc) {
        if ##class(Ens.Util.LookupTable).%ExistsId(l.table_"||"_l.key) continue
        set sc = ##class(Ens.Util.LookupTable).%UpdateValue(l.table, l.key, l.value, 1)
    }
    return sc
}

/// The Defaults block as an object.
ClassMethod Defaults() As %DynamicObject
{
    set xdata = ##class(%Dictionary.CompiledXData).%OpenId($classname()_"||Defaults")
    return ##class(%DynamicObject).%FromJSON(xdata.Data)
}

/// Print every setting with its current value.
ClassMethod Show()
{
    set it = ..Defaults().settings.%GetIterator()
    while it.%GetNext(, .s) { write s.name, " = ", ..Get(s.name), "   (", s.description, ")", ! }
}

XData Defaults [ MimeType = application/json ]
{
{
  "settings": [
    {"name": "AsOfDate", "value": "",
     "description": "The day every figure is counted for, as YYYY-MM-DD. Blank means the system date. The test environment sets 2026-12-11, the last day of its data."},
    {"name": "ToleranceDays", "value": "3", "min": 0, "max": 14,
     "description": "Days past its date before a delivery, a purchase order line or a store order line is late enough to act on."},
    {"name": "ShortageWindowDays", "value": "14", "min": 1, "max": 60,
     "description": "Days ahead, counting today, in which a component must cover store orders and the demand plan."},
    {"name": "ChartDays", "value": "52", "min": 14, "max": 90,
     "description": "Days ahead, counting today, that the chart of a component shows."},
    {"name": "NewGoodsDays", "value": "42", "min": 22, "max": 365,
     "description": "The fewest days new goods are expected to keep when they arrive. This is not recorded. A purchase order line is offered for cancelling only if it is not needed at this life or a longer one."},
    {"name": "ShelfDays", "value": "21", "min": 0, "max": 90,
     "description": "Stores take only goods with more than this many days left before expiry."},
    {"name": "SaveWindowDays", "value": "7", "min": 1, "max": 30,
     "description": "A lot that becomes short-dated within this many days is to be shipped this week."},
    {"name": "NoScanDays", "value": "5", "min": 1, "max": 14,
     "description": "Days without a carrier scan before a shipment is treated as lost."},
    {"name": "ReportDay", "value": "Monday",
     "description": "The day of the week the short-dated stock report is sent to head office."}
  ],
  "lookups": [
    {"table": "WhoIsAsked", "key": "Expired stock", "value": "Warehouse Manager"},
    {"table": "WhoIsAsked", "key": "Store delivery overdue", "value": "Warehouse Manager"},
    {"table": "WhoIsAsked", "key": "Component short", "value": "Warehouse Manager"},
    {"table": "WhoIsAsked", "key": "Humidity", "value": "Warehouse Manager"},
    {"table": "WhoIsAsked", "key": "Late to pack", "value": "Warehouse Manager"},
    {"table": "WhoIsAsked", "key": "Inbound not received", "value": "Buyer"},
    {"table": "WhoIsAsked", "key": "Inbound delivered, not scanned in", "value": "Receiving"},
    {"table": "WhoIsAsked", "key": "Purchase line not shipped", "value": "Buyer"},
    {"table": "WhoIsAsked", "key": "Component over", "value": "Buyer"},
    {"table": "WhoIsAsked", "key": "Ship this week", "value": "Inventory Control"},
    {"table": "CarrierItem", "key": "CAR001", "value": "Carrier Tracking UPS"},
    {"table": "CarrierItem", "key": "CAR002", "value": "Carrier Tracking FedEx"},
    {"table": "CarrierItem", "key": "CAR003", "value": "Carrier Tracking DHL"},
    {"table": "SupplierContact", "key": "SUP-0006:method", "value": "telephone"},
    {"table": "SupplierContact", "key": "SUP-0006:phone", "value": "717 555 0142"},
    {"table": "MailAddress", "key": "Head office", "value": "headoffice@crunchco.example"},
    {"table": "HumidityLimit", "key": "LOC-WARE-001:limit", "value": "70"},
    {"table": "HumidityLimit", "key": "LOC-WARE-001:days", "value": "1"},
    {"table": "HumiditySensitive", "key": "category:Cookies", "value": "1"},
    {"table": "HumiditySensitive", "key": "category:Candy", "value": "1"}
  ]
}
}

}
