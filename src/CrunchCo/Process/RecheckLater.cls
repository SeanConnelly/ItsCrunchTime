/// Waits until a day, or for some minutes, then has the issue analysed again: a carrier's new date, a trace, a count, a review date.
/// <p>No issue process waits inside its analysis; it hands the date to this one and ends. The date is pending while
/// this process runs, and the Issues screen shows it. The day is compared with the as-of date every Look Every, so a
/// changed as-of date is noticed.</p>
Class CrunchCo.Process.RecheckLater Extends Ens.BusinessProcessBPL [ ClassType = persistent ]
{

/// How often the day is checked, as an XML duration.
Property LookEvery As %String [ InitialExpression = "PT1M" ];

Parameter SETTINGS = "LookEvery:Basic";

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='CrunchCo.Msg.Recheck' response='Ens.Response' layout='automatic'>
<context>
<property name='issueUid' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='64'/></parameters></property>
<property name='until' type='%String' instantiate='0'/>
<property name='reason' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='128'/></parameters></property>
<property name='issueStatus' type='%String' instantiate='0'/>
<property name='busy' type='%Boolean' instantiate='0'/>
</context>
<sequence>
<assign name='Issue' property='context.issueUid' value='request.IssueUid' action='set'/>
<assign name='Day to wait for' property='context.until' value='request.Until' action='set'/>
<assign name='What for' property='context.reason' value='request.Reason' action='set'/>
<if name='Minutes, or a day?' condition='request.Minutes &gt; 0'>
<true>
<delay name='Wait some minutes' duration='"PT"_request.Minutes_"M"'/>
</true>
<false>
<while name='Not that day yet?' condition='##class(CrunchCo.Clock).DaysTo(context.until) &gt; 0'>
<delay name='Wait' duration='process.LookEvery'/>
</while>
</false>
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
