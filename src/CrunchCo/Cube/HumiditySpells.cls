/// Humid spells, each held as an SCO exception. An issue KPI needs an SCO data object behind it.
/// Kept current by the production item Cube Refresh.
Class CrunchCo.Cube.HumiditySpells Extends %DeepSee.CubeDefinition [ DependsOn = (SC.Data.SCException, CrunchCo.Levels) ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="CCHumiditySpells" displayName="Humid spells" description="Runs of days with humidity above the limit" sourceClass="SC.Data.SCException" countMeasureName="%COUNT" defaultListing="CCHumiditySpellsListing">
  <dimension name="spell" displayName="Spell" hasAll="false">
    <hierarchy name="H1"><level name="spell" sourceExpression="##class(CrunchCo.Levels).Spell(%source.type, %source.action)" nullReplacement="None"/></hierarchy>
  </dimension>
  <dimension name="location" displayName="Warehouse" hasAll="false">
    <hierarchy name="H1"><level name="location" sourceProperty="associatedObjectId" nullReplacement="None"/></hierarchy>
  </dimension>
  <listing name="CCHumiditySpellsListing" listingType="table" fieldList="uid,associatedObjectId,reason,action"/>
</cube>
}

}
