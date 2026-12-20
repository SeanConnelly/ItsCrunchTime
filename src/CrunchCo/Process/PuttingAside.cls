/// Puts an issue aside: the day is handed to Recheck Later, then the task is withdrawn. The issue comes back on that day.
Class CrunchCo.Process.PuttingAside Extends Ens.BusinessProcessBPL [ ClassType = persistent ]
{

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='CrunchCo.Msg.PutAside' response='Ens.Response' layout='automatic'>
<context>
</context>
<sequence>
<call name='Look again on that day' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.IssueUid' action='set'/>
<assign property='callrequest.ProcessName' value='##class(CrunchCo.Facts).ProcessOf(request.IssueUid)' action='set'/>
<assign property='callrequest.Until' value='request.Until' action='set'/>
<assign property='callrequest.Reason' value='request.Reason' action='set'/>
</request>
</call>
<call name='Withdraw the task' target='Issue Records' async='0'>
<request type='CrunchCo.Msg.PutAside'>
<assign property='callrequest.IssueUid' value='request.IssueUid' action='set'/>
<assign property='callrequest.Until' value='request.Until' action='set'/>
<assign property='callrequest.Reason' value='request.Reason' action='set'/>
<assign property='callrequest.DecidedBy' value='request.DecidedBy' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
</sequence>
</process>
}

}
