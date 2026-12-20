Include Ensemble

/// What every issue process shares: the analysis SCO created, what was found, what was checked, and the options.
/// <p>The finding is kept on SCO's analysis in supportingData as JSON, for the screens: outcome (one of a fixed list of
/// words), answer (what the outside system said), until (the day IRIS looks again) and checked (one line per step, each
/// starting with its time).</p>
Class CrunchCo.Process.Context Extends SC.Core.BP.IssueContext
{

/// The name shown for the component, store or supplier the issue is about.
Property name As %String(MAXLEN = 256);

Property weight As CrunchCo.Rule.Weight;

/// The issue. SCO's own property issueId is for setting only: it loads the issue and reads back empty.
Property uid As %String(MAXLEN = 64);

/// The task queue that is asked, and the option that was chosen.
Property role As %String(MAXLEN = 64);

Property choice As %String(MAXLEN = 64);

/// How often the process has looked whether SCO has noted the answer.
Property waits As %Integer [ InitialExpression = 0 ];

Property outcome As %String(MAXLEN = 32);

Property answer As %String(MAXLEN = 200);

Property until As %String(MAXLEN = 10);

Property checked As list Of %String(MAXLEN = 200);

/// Take up the analysis SCO created for the request. When the last answer to this issue could not be carried out, that is
/// the first thing said.
Method Open(request As SC.Core.BP.Message.IssueAnalysisRequest) As %Status
{
    set ..issueId = request.issueId, ..uid = request.issueId, ..weight = ##class(CrunchCo.Rule.Weight).%New()
    set ..analysis = ##class(SC.Core.Data.Internal.IssueAnalysis).%OpenId(request.issueAnalysisId, , .sc)
    if '$isobject(..analysis) return sc
    set ..analysis.processName = request.targetProcess, uid = request.issueId, this = ..analysis.%Id()
    &sql(select top 1 a.supportingData into :last from SC_Core_Data_Internal.IssueAnalysis a join SC_Data.Issue i on i.ID = a.issueId where i.uid = :uid and a.ID < :this order by a.ID desc)
    if SQLCODE || ($get(last) = "") return $$$OK
    set last = ##class(%DynamicObject).%FromJSON(last)
    if last.outcome = "failed" return ..Checked($extract("The last answer could not be carried out: "_last.answer, 1, 190))
    return $$$OK
}

/// A step that was done, with the time.
Method Checked(text As %String) As %Status
{
    return ..checked.Insert($extract($ztime($piece($horolog, ",", 2), 1), 1, 5)_" "_$replace(text, "..", "."))
}

/// What was found, and the day IRIS looks again.
Method Found(outcome As %String, answer As %String, until As %String = "")
{
    // a company name can end with a full stop
    set ..outcome = outcome, ..answer = $replace(answer, "..", "."), ..until = until
}

/// Offer a person an option. <var>data</var> is kept with it for the step that carries it out and for the screens.
/// <var>why</var>: one line on why the option is recommended.
Method Option(number As %Integer, name As %String, does As %String, downside As %String, recommended As %Boolean = 0, data As %DynamicObject = "", why As %String = "") As %Status
{
    if '$isobject(data) set data = {}
    if recommended && (why '= "") set data.why = why
    do ..createNewScenario()
    set ..newScenario.optionNumber = number, ..newScenario.optionName = $extract(name, 1, 64), ..newScenario.description = $replace(does, "..", ".")
    set ..newScenario.recommended = ''recommended, ..newScenario.feasibility = 1
    set data.downside = downside, ..newScenario.supportingData = data.%ToJSON()
    if recommended set ..analysis.recommendation = name
    do ..addScenarioToAnalysis()
    return $$$OK
}

/// The data kept with the option that was chosen.
Method Chosen() As %DynamicObject
{
    set number = ..choice, data = "{}", key = ""
    set analysis = ##class(SC.Core.Data.Internal.IssueAnalysis).%OpenId(..analysis.%Id(), , .sc)
    if '$isobject(analysis) $$$ThrowStatus(sc)
    for {
        set option = analysis.scenarios.GetNext(.key)
        quit:key=""
        if option.optionNumber = number set data = option.supportingData
    }
    return ##class(%DynamicObject).%FromJSON(data)
}

/// Whether SCO has noted the answer. SCO resumes the process first and saves the comment and the new status of the issue
/// after that. A process that acts before then finds no comment, and SCO overwrites what it reports.
Method Noted() As %Boolean
{
    set uid = ..uid
    &sql(select status into :status from SC_Data.Issue where uid = :uid)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return '$listfind($listbuild("open", "workflow"), $get(status))
}

/// The comment the person gave with the answer.
Method Comment() As %String
{
    set uid = ..uid
    &sql(select resolutionNote into :note from SC_Data.Issue where uid = :uid)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return $get(note)
}

/// The first date (YYYY-MM-DD) in the comment, or an error.
Method DateGiven() As %String
{
    set at = $locate(..Comment(), "\d{4}-\d{2}-\d{2}", 1, , date)
    if 'at || ($zdateh($get(date), 3, , , , , , , "") = "") $$$ThrowStatus($$$ERROR($$$GeneralError, "No date was given. Put the date in the comment as YYYY-MM-DD."))
    return date
}

/// Save the analysis: as a question for <var>role</var> when one is given, else as finished.
Method Save(role As %String = "") As %Status
{
    set ..role = role, ..analysis.supportingData = ..Finding()
    set:role="" ..analysis.actionTaken = $extract(..answer, 1, 128)
    return $select(role = "": ..saveAnalysisToIssue(), 1: ..saveWorkflowAnalysisToIssue())
}

/// The chosen option has been carried out: keep what came of it and let SCO close the issue.
Method Done(outcome As %String, answer As %String, until As %String = "") As %Status
{
    do ..Found(outcome, answer, until), ..Checked(answer)
    set sc = ..Keep()
    if $$$ISERR(sc) return sc
    do ##class(SC.Core.Util.IssueUtil).WorkflowActionStatus(..uid, $$$OK)
    return $$$OK
}

/// An outside system did not answer. Before anyone was asked: not checked. After: the chosen action failed.
Method Stopped(error As %Status) As %Status
{
    set reason = $piece($system.Status.GetErrorText(error), $char(13))
    $$$LOGWARNING(..name_" ("_..uid_"): "_$system.Status.GetErrorText(error))
    set ..analysis.statusMessage = $extract(reason, 1, 1024)
    if ..choice = "" {
        do ..Found("notChecked", "No answer"), ..Checked("No answer. IRIS will ask again.")
        // the options of a run that stopped half way are not offered
        do ..analysis.scenarios.Clear()
        return ..Save()
    }
    do ..Found("failed", $extract($piece(reason, "ERROR #5001: ", *), 1, 160))
    set sc = ..Keep()
    if $$$ISERR(sc) return sc
    do ##class(SC.Core.Util.IssueUtil).WorkflowActionStatus(..uid, error)
    return $$$OK
}

/// Write the finding to the saved analysis without touching what SCO has changed on it since.
Method Keep() As %Status [ Private ]
{
    set id = ..analysis.%Id(), finding = ..Finding()
    &sql(update SC_Core_Data_Internal.IssueAnalysis set supportingData = :finding where ID = :id)
    if SQLCODE < 0 return $$$ERROR($$$SQLCode, SQLCODE, %msg)
    // SCO saves the same object when it is told of the end; it must not hold the older finding
    return ..analysis.%Reload()
}

/// The finding as JSON, in the 512 characters SCO has for it: the oldest steps are dropped when it is longer.
Method Finding() As %String [ Private ]
{
    set checked = [], key = ""
    for { set text = ..checked.GetNext(.key)  quit:key=""  do checked.%Push(text) }
    set finding = {"outcome":(..outcome), "answer":(..answer), "until":(..until), "checked":(checked)}
    while ($length(finding.%ToJSON()) > 512) && checked.%Size() { do checked.%Remove(0) }
    return finding.%ToJSON()
}

}
