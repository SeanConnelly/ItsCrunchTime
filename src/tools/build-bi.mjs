// Writes the Power BI project (src/bi/source) that src/bi/which-supplier-first.pbix is saved from. Run: node src/tools/build-bi.mjs
import fs from 'node:fs'; import path from 'node:path'; import crypto from 'node:crypto';
const ROOT = 'src/bi/source', NAME = 'which-supplier-first', S = 'https://developer.microsoft.com/json-schemas/fabric/';
const put = (f, x) => { const p = path.join(ROOT, f); fs.mkdirSync(path.dirname(p), { recursive: true }); fs.writeFileSync(p, typeof x === 'string' ? x : JSON.stringify(x, null, 2) + '\n'); };
const id = s => { const h = crypto.createHash('md5').update(s).digest('hex'); return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`; };
const M = `${NAME}.SemanticModel`, R = `${NAME}.Report`;

// ---- the model: the four views of the package CrunchCo.BI
const table = (name, cols, extra = '') => `table ${name}\n\tlineageTag: ${id(name)}\n\n${extra}` + cols.map(([c, type, fmt, hidden, sort]) => `\tcolumn ${c}\n\t\tdataType: ${type}\n${hidden ? '\t\tisHidden\n' : ''}${fmt ? `\t\tformatString: ${fmt}\n` : ''}\t\tlineageTag: ${id(name + c)}\n\t\tsummarizeBy: none\n\t\tsourceColumn: ${c}\n${sort ? `\t\tsortByColumn: ${sort}\n` : ''}\n`).join('');
const part = (name, types) => `\tpartition ${name} = m\n\t\tmode: import\n\t\tsource =\n\t\t\t\tlet\n\t\t\t\t\tSource = Odbc.Query("Driver={InterSystems IRIS ODBC35};Server=" & Server & ";Port=" & Port & ";Database=SC;", "select * from CrunchCo_BI.${name}"),\n\t\t\t\t\tTyped = Table.TransformColumnTypes(Source, {${types.map(([c, t]) => `{"${c}", ${t}}`).join(', ')}})\n\t\t\t\tin\n\t\t\t\t\tTyped\n\n\tannotation PBI_ResultType = Table\n`;
const measure = (name, dax, fmt) => `\tmeasure '${name}' =\n${dax.trim().split('\n').map(l => '\t\t\t' + l).join('\n')}\n${fmt ? `\t\tformatString: ${fmt}\n` : ''}\t\tlineageTag: ${id('m' + name)}\n\n`;
const calc = (name, dax, type, fmt, sort) => `\tcolumn '${name}' = ${dax}\n\t\tdataType: ${type}\n${fmt ? `\t\tformatString: ${fmt}\n` : ''}\t\tlineageTag: ${id('c' + name)}\n\t\tsummarizeBy: none\n${sort ? `\t\tsortByColumn: ${sort}\n` : ''}\n`;
const DAY = 'dd mmm yyyy';
const measures = measure('Overdue units', `CALCULATE ( SUM ( Outstanding[Units] ), Outstanding[Days late] > 0 )`, '#,0') +
  measure('Overdue value', `CALCULATE ( SUM ( Outstanding[Value] ), Outstanding[Days late] > 0 )`, '\\$#,0') +
  measure('Units short now', `CALCULATE ( [Overdue units], KEEPFILTERS ( Component[Cover] = "Short" ) )`, '#,0') +
  measure('Delivered on time', `DIVIDE ( SUM ( Arrival[OnTime] ), COUNTROWS ( Arrival ) )`, '0.0%') +
  measure('Call first', `
VAR Owing = FILTER ( ADDCOLUMNS ( VALUES ( Supplier[Supplier] ), "@units", [Units short now] ), [@units] > 0 )
VAR TopRow = TOPN ( 1, Owing, [@units], DESC, Supplier[Supplier], ASC )
VAR TopName = MAXX ( TopRow, Supplier[Supplier] )
VAR What = CONCATENATEX ( FILTER ( VALUES ( Component[Component] ), CALCULATE ( [Units short now], Supplier[Supplier] = TopName ) > 0 ), Component[Component], " and " )
RETURN IF ( ISEMPTY ( TopRow ), "No overdue goods here are for a component that is short.", TopName & ": " & FORMAT ( MAXX ( TopRow, [@units] ), "#,0" ) & " overdue units of " & What & ", which is short." )`) +
  measure('Counted for', `"Counted for " & FORMAT ( MAX ( Supplier[CountedFor] ), "d mmm yyyy" )`);
put(`${M}/definition/database.tmdl`, 'database\n\tcompatibilityLevel: 1600\n');
put(`${M}/definition/model.tmdl`, 'model Model\n\tculture: en-US\n\tdefaultPowerBIDataSourceVersion: powerBI_V3\n\tsourceQueryCulture: en-US\n\tdataAccessOptions\n\t\tlegacyRedirects\n\t\treturnErrorValuesAsNull\n\nannotation __PBI_TimeIntelligenceEnabled = 0\n\nref table Supplier\nref table Component\nref table Arrival\nref table Outstanding\n');
put(`${M}/definition/expressions.tmdl`, `expression Server = "localhost" meta [IsParameterQuery=true, Type="Text", IsParameterQueryRequired=true]\n\tlineageTag: ${id('Server')}\n\n\tannotation PBI_ResultType = Text\n\nexpression Port = "1972" meta [IsParameterQuery=true, Type="Text", IsParameterQueryRequired=true]\n\tlineageTag: ${id('Port')}\n\n\tannotation PBI_ResultType = Text\n`);
const rel = (a, ac, b, bc) => `relationship ${id(a + ac)}\n\tfromColumn: ${a}.${ac}\n\ttoColumn: ${b}.${bc}\n\n`;
put(`${M}/definition/relationships.tmdl`, rel('Arrival', 'SupplierId', 'Supplier', 'SupplierId') + rel('Outstanding', 'SupplierId', 'Supplier', 'SupplierId') + rel('Outstanding', 'ComponentId', 'Component', 'ComponentId'));
const T = 'type text', D = 'type date', N = 'type number', I = 'Int64.Type';
put(`${M}/definition/tables/Supplier.tmdl`, table('Supplier', [['SupplierId', 'string', '', 1], ['Supplier', 'string'], ['Telephone', 'string'], ['CountedFor', 'dateTime', DAY, 1]]) + part('Supplier', [['SupplierId', T], ['Supplier', T], ['Telephone', T], ['CountedFor', D]]));
put(`${M}/definition/tables/Component.tmdl`, table('Component', [['ComponentId', 'string', '', 1], ['Component', 'string'], ['Cover', 'string', '', 0, 'CoverOrder'], ['CoverOrder', 'int64', '0', 1]]) + part('Component', [['ComponentId', T], ['Component', T], ['Cover', T], ['CoverOrder', I]]));
put(`${M}/definition/tables/Arrival.tmdl`, table('Arrival', [['ShipmentId', 'string', '', 1], ['SupplierId', 'string', '', 1], ['PromisedOn', 'dateTime', DAY], ['ArrivedOn', 'dateTime', DAY], ['OnTime', 'int64', '0', 1]]) + part('Arrival', [['ShipmentId', T], ['SupplierId', T], ['PromisedOn', D], ['ArrivedOn', D], ['OnTime', I]]));
put(`${M}/definition/tables/Outstanding.tmdl`, table('Outstanding', [['Stage', 'string'], ['Record', 'string', '', 1], ['SupplierId', 'string', '', 1], ['ComponentId', 'string', '', 1], ['DueOn', 'dateTime', DAY], ['Units', 'double', '#,0'], ['Value', 'double', '\\$#,0']], measures) +
  calc('Days late', 'INT ( MAX ( Supplier[CountedFor] ) - Outstanding[DueOn] )', 'int64', '0') + part('Outstanding', [['Stage', T], ['Record', T], ['SupplierId', T], ['ComponentId', T], ['DueOn', D], ['Units', N], ['Value', N]]));
put(`${M}/definition.pbism`, { $schema: S + 'item/semanticModel/definitionProperties/1.0.0/schema.json', version: '4.2', settings: {} });

// ---- the report: one page
const INK = '#1b1f24', MID = '#5b636d', AMBER = '#d98a1f', GREY = '#9aa1a9', PALE = '#d5d8dc';
const lit = v => ({ expr: { Literal: { Value: v } } }), str = s => lit(`'${s.replace(/'/g, "''")}'`), colour = c => ({ solid: { color: str(c) } });
const col = (e, p, name) => ({ field: { Column: { Expression: { SourceRef: { Entity: e } }, Property: p } }, queryRef: `${e}.${p}`, nativeQueryRef: name || p, ...(name ? { displayName: name } : {}) });
const mea = (p, name) => ({ field: { Measure: { Expression: { SourceRef: { Entity: 'Outstanding' } }, Property: p } }, queryRef: `Outstanding.${p}`, nativeQueryRef: name || p, ...(name ? { displayName: name } : {}) });
const desc = (...f) => ({ sort: f.map(x => Array.isArray(x) ? { field: x[0].field, direction: 'Ascending' } : { field: x.field, direction: 'Descending' }), isDefaultSort: false });
const widths = w => ({ columnWidth: Object.entries(w).map(([metadata, v]) => ({ properties: { value: lit(v + 'D') }, selector: { metadata } })) });
const box = title => ({ background: [{ properties: { show: lit('true'), color: colour('#FFFFFF'), transparency: lit('0D') } }], border: [{ properties: { show: lit('true'), color: colour('#DCDFE3'), radius: lit('6D') } }],
  title: [{ properties: title ? { show: lit('true'), text: str(title), fontColor: colour(INK), fontSize: lit('12D') } : { show: lit('false') } }], padding: [{ properties: { left: lit('14D'), right: lit('14D'), top: lit('10D'), bottom: lit('10D') } }], visualHeader: [{ properties: { show: lit('false') } }] });
const plain = { background: [{ properties: { show: lit('false') } }], title: [{ properties: { show: lit('false') } }], border: [{ properties: { show: lit('false') } }], visualHeader: [{ properties: { show: lit('false') } }] };
let order = 0;
const visual = (name, [x, y, width, height], visualType, query, objects, frame, more = {}) => put(`${R}/definition/pages/suppliers/visuals/${name}/visual.json`, { $schema: S + 'item/report/definition/visualContainer/1.0.0/schema.json', name, position: { x, y, z: order * 1000, width, height, tabOrder: order++ * 1000 }, visual: { visualType, ...(query ? { query } : {}), objects, visualContainerObjects: frame, drillFilterOtherVisuals: true }, ...more });
const tableLook = { grid: [{ properties: { gridVertical: lit('false'), gridHorizontalColor: colour('#E4E6E9'), rowPadding: lit('2D'), outlineColor: colour('#DCDFE3') } }], columnHeaders: [{ properties: { fontColor: colour(MID), backColor: colour('#FFFFFF'), fontSize: lit('10D'), bold: lit('false') } }], values: [{ properties: { fontColorPrimary: colour(INK), fontColorSecondary: colour(INK), backColorPrimary: colour('#FFFFFF'), backColorSecondary: colour('#FFFFFF'), fontSize: lit('10D') } }], total: [{ properties: { totals: lit('false') } }] };
const text = (name, at, runs) => visual(name, at, 'textbox', null, { general: [{ properties: { paragraphs: [{ textRuns: runs }] } }] }, plain);
const card = (name, at, m, size, c) => visual(name, at, 'card', { queryState: { Values: { projections: [mea(m)] } } }, { labels: [{ properties: { fontSize: lit(size + 'D'), color: colour(c) } }], categoryLabels: [{ properties: { show: lit('false') } }], wordWrap: [{ properties: { show: lit('true') } }] }, plain);
const slicer = (name, at, e, p, title) => visual(name, at, 'slicer', { queryState: { Values: { projections: [col(e, p)] } } }, { data: [{ properties: { mode: str('Basic') } }], general: [{ properties: { orientation: lit('1D') } }], header: [{ properties: { show: lit('true'), text: str(title), fontColor: colour(MID), textSize: lit('10D') } }], items: [{ properties: { fontColor: colour(INK), textSize: lit('10D') } }], selection: [{ properties: { singleSelect: lit('false') } }] }, plain);

text('title', [18, 6, 800, 56], [{ value: 'Which supplier do I call first?', textStyle: { fontSize: '22pt', color: INK } }]);
card('counted', [1010, 18, 246, 32], 'Counted for', 10, MID);
visual('answer', [24, 62, 1232, 58], 'card', { queryState: { Values: { projections: [mea('Call first')] } } }, { labels: [{ properties: { fontSize: lit('16D'), color: colour(INK) } }], categoryLabels: [{ properties: { show: lit('false') } }], wordWrap: [{ properties: { show: lit('true') } }] }, box(''));
slicer('cover', [24, 126, 420, 62], 'Component', 'Cover', 'The component is');
slicer('stage', [470, 126, 420, 62], 'Outstanding', 'Stage', 'The goods are');
const short = mea('Units short now', 'Units we are short of');
visual('suppliers', [24, 192, 740, 262], 'tableEx', { queryState: { Values: { projections: [col('Supplier', 'Supplier'), short, mea('Overdue units', 'All units'), mea('Overdue value', 'Value'), mea('Delivered on time', 'On time'), col('Supplier', 'Telephone', 'Telephone only')] } }, sortDefinition: desc(short) }, { ...tableLook, ...widths({ 'Supplier.Supplier': 195, 'Outstanding.Units short now': 145, 'Outstanding.Overdue units': 75, 'Outstanding.Overdue value': 80, 'Outstanding.Delivered on time': 75, 'Supplier.Telephone': 120 }) }, box('Overdue, by supplier. Select one to see what to ask about.'));
const cover = (v, c) => ({ properties: { fill: colour(c) }, selector: { data: [{ scopeId: { Comparison: { ComparisonKind: 0, Left: col('Component', 'Cover').field, Right: { Literal: { Value: `'${v}'` } } } } }] } });
visual('value', [776, 192, 480, 262], 'barChart', { queryState: { Category: { projections: [col('Supplier', 'Supplier')] }, Series: { projections: [col('Component', 'Cover')] }, Y: { projections: [mea('Overdue value')] } }, sortDefinition: desc(mea('Overdue value')) },
  { dataPoint: [cover('Short', AMBER), cover('Covered', GREY), cover('Over', PALE)], legend: [{ properties: { show: lit('true'), position: str('Top'), showTitle: lit('false'), labelColor: colour(MID), fontSize: lit('10D') } }], categoryAxis: [{ properties: { showAxisTitle: lit('false'), labelColor: colour(INK), fontSize: lit('10D'), maxMarginFactor: lit('40L') } }], valueAxis: [{ properties: { showAxisTitle: lit('false'), labelColor: colour(MID), fontSize: lit('9D'), gridlineColor: colour('#E4E6E9') } }] }, box('Overdue value, by whether the component is short'));
const late = col('Outstanding', 'Days late'), is = col('Component', 'Cover', 'Component is');
visual('ask', [24, 464, 1232, 240], 'tableEx', { queryState: { Values: { projections: [col('Supplier', 'Supplier'), col('Component', 'Component'), is, col('Outstanding', 'Stage', 'Goods are'), col('Outstanding', 'DueOn', 'Due'), late, mea('Overdue units', 'Units'), mea('Overdue value', 'Value')] } }, sortDefinition: desc([is], late) }, { ...tableLook, ...widths({ 'Supplier.Supplier': 230, 'Component.Component': 280, 'Component.Cover': 140, 'Outstanding.Stage': 140, 'Outstanding.DueOn': 130, 'Outstanding.Days late': 90, 'Outstanding.Overdue units': 80, 'Outstanding.Overdue value': 90 }) }, box('What to ask about'));
put(`${R}/definition/pages/suppliers/page.json`, { $schema: S + 'item/report/definition/page/1.0.0/schema.json', name: 'suppliers', displayName: 'Which supplier first', displayOption: 'FitToPage', height: 720, width: 1280, objects: { background: [{ properties: { color: colour('#ECECEA'), transparency: lit('0D') } }] } });
put(`${R}/definition/pages/pages.json`, { $schema: S + 'item/report/definition/pagesMetadata/1.0.0/schema.json', pageOrder: ['suppliers'], activePageName: 'suppliers' });
put(`${R}/definition/report.json`, { $schema: S + 'item/report/definition/report/1.0.0/schema.json', layoutOptimization: 'None', themeCollection: { baseTheme: { name: 'CY24SU10', reportVersionAtImport: '5.61', type: 'SharedResources' } } });
put(`${R}/definition/version.json`, { $schema: S + 'item/report/definition/versionMetadata/1.0.0/schema.json', version: '2.0.0' });
put(`${R}/definition.pbir`, { $schema: S + 'item/report/definitionProperties/1.0.0/schema.json', version: '4.0', datasetReference: { byPath: { path: `../${M}` } } });
put(`${NAME}.pbip`, { $schema: S + 'pbip/pbipProperties/1.0.0/schema.json', version: '1.0', artifacts: [{ report: { path: R } }], settings: { enableAutoRecovery: true } });
console.log('written: ' + ROOT);
