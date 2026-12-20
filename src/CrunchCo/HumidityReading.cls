/// Relative humidity at a warehouse, one row for each day and kind. SCO has no record for a reading.
Class CrunchCo.HumidityReading Extends %Persistent
{

Property location As %String(MAXLEN = 64) [ Required ];

Property day As %Date(FORMAT = 3) [ Required ];

Property kind As %String(VALUELIST = ",Forecast,Measured") [ Required ];

/// Percent. For Measured, the highest reading of the day.
Property percent As %Numeric(SCALE = 1) [ Required ];

/// The time of the forecast, or of the latest reading, and that reading.
Property at As %String(MAXLEN = 19);

Property latest As %Numeric(SCALE = 1);

Index ByDay On (location, day, kind) [ Unique ];

}
