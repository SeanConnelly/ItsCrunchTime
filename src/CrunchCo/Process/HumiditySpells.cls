/// Humidity of one warehouse: takes in a forecast or a reading, then brings the spells up to date. SCO raises the issue from the
/// spell.
Class CrunchCo.Process.HumiditySpells Extends Ens.BusinessProcessBPL [ ClassType = persistent ]
{

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='CrunchCo.Msg.HumidityCheck' response='Ens.Response' layout='automatic'>
<context>
<property name='days' type='CrunchCo.Msg.HumidityDays' instantiate='0'/>
<property name='forecast' type='CrunchCo.Msg.Forecast' instantiate='0'/>
<property name='place' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='64'/></parameters></property>
</context>
<sequence>
<if name='A forecast to fetch?' condition='request.Measured = ""'>
<true>
<code name='Where it is'><![CDATA[ set context.place = $zstrip(##class(CrunchCo.Facts).Value("Location", request.Location, "coordinates"), "*W") ]]></code>
<call name='Fetch the forecast' target='Weather Service' async='0'>
<request type='CrunchCo.Msg.ForecastQuery'>
<assign property='callrequest.Latitude' value='$piece(context.place, ",", 1)' action='set'/>
<assign property='callrequest.Longitude' value='$piece(context.place, ",", 2)' action='set'/>
<assign property='callrequest.From' value='##class(CrunchCo.Clock).Date()' action='set'/>
<assign property='callrequest.To' value='##class(CrunchCo.Clock).Date(6)' action='set'/>
</request>
<response type='CrunchCo.Msg.Forecast'>
<assign name='Forecast' property='context.forecast' value='callresponse' action='set'/>
</response>
</call>
</true>
</if>
<code name='Days to keep'><![CDATA[
 set context.days = ##class(CrunchCo.Msg.HumidityDays).%New(), context.days.Location = request.Location
 set context.days.Kind = $select(request.Measured = "": "Forecast", 1: "Measured")
 if request.Measured = "" {
     set context.days.Days = context.forecast.Days
 } else {
     set today = ##class(CrunchCo.Msg.ForecastDay).%New(), today.Date = ##class(CrunchCo.Clock).Date(), today.Percent = request.Measured
     do context.days.Days.Insert(today)
 }
 ]]></code>
<call name='Keep them' target='Humidity Records' async='0'>
<request type='CrunchCo.Msg.HumidityDays'>
<assign name='Days' property='callrequest' value='context.days' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
<call name='Bring the spells up to date' target='Humidity Records' async='0'>
<request type='CrunchCo.Msg.SpellCheck'>
<assign property='callrequest.Location' value='request.Location' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
</sequence>
</process>
}

}
