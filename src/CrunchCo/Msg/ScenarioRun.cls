/// A Scenario Analysis run: its status and, when it is complete, each possibility with its impacts.
Class CrunchCo.Msg.ScenarioRun Extends (Ens.Response, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property uid As %String(%JSONFIELDNAME = "uid", MAXLEN = 64);

/// Created, In Progress, Complete or Error.
Property status As %String(%JSONFIELDNAME = "status", MAXLEN = 32);

/// The snapshot the template's rule recommends.
Property recommendation As %String(%JSONFIELDNAME = "recommendation", MAXLEN = 64);

Property report As list Of CrunchCo.Msg.ScenarioPossibility(%JSONFIELDNAME = "report");

}
