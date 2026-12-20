/// Puts a question to a supplier and waits for the reply, up to the hours set for that supplier. Then the issue is analysed
/// again: with the date, or without one.
Class CrunchCo.Process.AwaitSupplierReply Extends Ens.BusinessProcessBPL [ ClassType = persistent ]
{

/// How often the time limit is checked, in seconds.
Property LookEvery As %Integer [ InitialExpression = 30 ];

Parameter SETTINGS = "LookEvery:Basic";

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='CrunchCo.Msg.SupplierRequest' response='Ens.Response' layout='automatic'>
<context>
<property name='lineId' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='64'/></parameters></property>
<property name='supplierId' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='64'/></parameters></property>
<property name='issueUid' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='64'/></parameters></property>
<property name='reason' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='128'/></parameters></property>
<property name='askedAt' type='%String' instantiate='0'/>
<property name='until' type='%String' instantiate='0'/>
<property name='untilAt' type='%String' instantiate='0'/>
<property name='repliedAt' type='%String' instantiate='0'/>
<property name='shipDate' type='%String' instantiate='0'/>
<property name='closedShort' type='%Boolean' instantiate='0'/>
<property name='issueStatus' type='%String' instantiate='0'/>
<property name='busy' type='%Boolean' instantiate='0'/>
</context>
<sequence>
<code name='What is asked, and until when'><![CDATA[
 set context.lineId = request.LineId, context.supplierId = request.SupplierId, context.issueUid = request.IssueUid, context.reason = request.Reason
 set context.askedAt = ##class(CrunchCo.Clock).Now()
 set context.untilAt = ##class(CrunchCo.Clock).Now(##class(CrunchCo.Facts).Contact(request.SupplierId).hours), context.until = $extract(context.untilAt, 1, 10)
 ]]></code>
<call name='Ask the supplier' target='Supplier Messages' async='1'>
<request type='CrunchCo.Msg.SupplierRequest'>
<assign property='callrequest.LineId' value='request.LineId' action='set'/>
<assign property='callrequest.SupplierId' value='request.SupplierId' action='set'/>
<assign property='callrequest.Component' value='request.Component' action='set'/>
<assign property='callrequest.Units' value='request.Units' action='set'/>
<assign property='callrequest.Ask' value='request.Ask' action='set'/>
<assign property='callrequest.ShipBy' value='request.ShipBy' action='set'/>
<assign property='callrequest.AskedAt' value='context.askedAt' action='set'/>
<assign property='callrequest.ReplyBy' value='context.untilAt' action='set'/>
</request>
<response type='CrunchCo.Msg.SupplierReply'>
<assign name='Replied at' property='context.repliedAt' value='callresponse.RepliedAt' action='set'/>
<assign name='Ship date' property='context.shipDate' value='callresponse.ShipDate' action='set'/>
<assign name='Closed short' property='context.closedShort' value='callresponse.ClosedShort' action='set'/>
</response>
</call>
<while name='No reply, and time is left?' condition='(context.repliedAt = "") &amp;&amp; (context.untilAt ] ##class(CrunchCo.Clock).Now())'>
<sync name='Wait for the reply' calls='Ask the supplier' type='all' timeout='process.LookEvery' allowresync='1'/>
</while>
<if name='Was it asked to come forward, and did the supplier agree to a date?' condition='(request.Ask = "BringForward") &amp;&amp; (context.shipDate &apos;= "")'>
<true>
<call name='Record the date' target='Order Line Date' async='0'>
<request type='CrunchCo.Msg.OrderLineChange'>
<assign property='callrequest.LineId' value='request.LineId' action='set'/>
<assign property='callrequest.Kind' value='"Date"' action='set'/>
<assign property='callrequest.ShipDate' value='context.shipDate' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
</true>
</if>
<sql name='Is the issue still open?'><![CDATA[ select status into :context.issueStatus from SC_Data.Issue where uid = :context.issueUid ]]></sql>
<if name='Still open?' condition='context.issueStatus &apos;= "closed"'>
<annotation><![CDATA[ A closed issue whose record still meets its KPI is reopened by Issue Upkeep, once nothing is pending for it. ]]></annotation>
<true>
<assign name='Not asked yet' property='context.busy' value='1' action='set'/>
<while name='Not taken yet?' condition='context.busy &amp;&amp; (context.issueStatus &apos;= "closed")'>
<call name='Analyse again' target='Issue Records' async='0'>
<request type='CrunchCo.Msg.IssueCheck'>
<assign property='callrequest.IssueUid' value='request.IssueUid' action='set'/>
<assign property='callrequest.ProcessName' value='request.ProcessName' action='set'/>
</request>
<response type='CrunchCo.Msg.IssueChecked'>
<assign name='Is an analysis running?' property='context.busy' value='callresponse.Busy' action='set'/>
</response>
</call>
<if name='Running?' condition='context.busy'>
<true>
<delay name='Let it finish' duration='"PT10S"'/>
<sql name='Was it closed meanwhile?'><![CDATA[ select status into :context.issueStatus from SC_Data.Issue where uid = :context.issueUid ]]></sql>
</true>
</if>
</while>
</true>
</if>
</sequence>
</process>
}

}
