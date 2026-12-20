/// The highest humidity the sensor at the dock measures on each day. Loaded from src/dataset/dock_readings.csv.
Class CrunchCoSim.DockReading Extends %Persistent
{

Property ReadingDate As %Date [ Required ];

Property LocationId As %String(MAXLEN = 64) [ Required ];

/// Percent.
Property Humidity As %Numeric(SCALE = 1) [ Required ];

Index ByDay On (LocationId, ReadingDate) [ Unique ];

}
