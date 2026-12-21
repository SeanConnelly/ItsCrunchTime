# <picture><source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/src/web/img/logo-dark.png"><img src="https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/src/web/img/logo.png" width="96" alt="" align="left"></picture> Crunch Time SCO<br><sup><sub>Supply chain management for warehouses, on InterSystems SCO</sub></sup><br clear="left">

Crunch Time SCO is a demonstration project created for the InterSystems Holiday Rush programming contest. It shows how InterSystems IRIS and InterSystems Supply Chain Orchestrator (SCO) can help a warehouse run better.

Follow Sam, CrunchCo's warehouse manager, as he tackles late deliveries, expiring stock, over-ordering and damp weather in the busy weeks leading up to Christmas, finding more than $200,000 in savings and protected sales along the way.

**[Try the live demo](https://itscrunchtime.developer.iris-cloud.app)**. The sign-in form is filled in with the demo account, `sam` / `sam`, so press **Sign in**.

## The Crunch Time Story

<a href="https://www.youtube.com/watch?v=ooT-XdOqLHs"><img src="https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/docs/images/video-tour.png" alt="Play the video on YouTube"></a>

[Watch the video on YouTube](https://www.youtube.com/watch?v=ooT-XdOqLHs)

It's Friday, December 11th, and Sam has two weeks to get Christmas out the door.

Sam runs the CrunchCo warehouse in Harrisburg, where his team packs cookies, candy and nuts into Christmas gift baskets for ten stores. Every morning, he rebuilds the same spreadsheet to work out what's running late.

Today, 82 store orders have missed their shipping dates, he's running short of candy canes, eight lots of stock have expired, and damp weather is threatening to damage what's sitting on his shelves.

Sam is good at his job. Yet every night, he goes home wondering what he's missed.

And those are just the problems he knows about.

What Sam has yet to discover is a serious over-ordering problem and a $198,500 ticking time bomb.

All the information he needs is already there, scattered across his warehouse management system, purchasing system, three carriers' websites and a colleague's inbox. The challenge is bringing it all together, spotting problems early and knowing what to do about them while there's still time.

This is the story of how Sam uncovered that $198,500 and finally reclaimed his mornings.

Follow Sean Connelly, an InterSystems technology specialist, as he works alongside Sam to understand his challenges, define the requirements, write the specification and build Crunch Time SCO using InterSystems IRIS and Supply Chain Orchestrator (SCO).

It's a solution that tracks late deliveries, anticipates stock shortages, warns of impending expiry and potential stock damage, and identifies which purchase orders Sam can cancel before it's too late. Each step, from how the warehouse works today to the test plan, is in the [requirements and specification](https://github.com/SeanConnelly/ItsCrunchTime#requirements-and-specification).

## Contents

- [Features](https://github.com/SeanConnelly/ItsCrunchTime#features)
- [Requirements and specification](https://github.com/SeanConnelly/ItsCrunchTime#requirements-and-specification)
- [Screens](https://github.com/SeanConnelly/ItsCrunchTime#screens)
- [How it works](https://github.com/SeanConnelly/ItsCrunchTime#how-it-works)
- [Which orders can be cancelled](https://github.com/SeanConnelly/ItsCrunchTime#which-orders-can-be-cancelled)
- [A message trace](https://github.com/SeanConnelly/ItsCrunchTime#one-late-shipment-from-issue-to-closed)
- [What is simulated](https://github.com/SeanConnelly/ItsCrunchTime#what-is-simulated)
- [Assumptions](https://github.com/SeanConnelly/ItsCrunchTime#assumptions)
- [Bonus table](https://github.com/SeanConnelly/ItsCrunchTime#bonus-table)
- [Install](https://github.com/SeanConnelly/ItsCrunchTime#install)
- [Install with IPM](https://github.com/SeanConnelly/ItsCrunchTime#install-with-ipm)
- [Try it](https://github.com/SeanConnelly/ItsCrunchTime#try-it)
- [The next lot to pick (REST API)](https://github.com/SeanConnelly/ItsCrunchTime#the-next-lot-to-pick)
- [Tests](https://github.com/SeanConnelly/ItsCrunchTime#tests)

## Features

Late deliveries and shortages:

- Measures how often each supplier delivers on time, as an SCO KPI
- Checks shipments that are more than three days late with the carrier, and updates the delivery record
- Asks the supplier for a new date when an order has not shipped
- Finds the purchase orders to bring forward when a component is short, using SCO Scenario Analysis
- Shows how many baskets can go out each day, and which component the rest are waiting for

Expiring and surplus stock:

- Returns the next lot to pick for a component, from a [REST service](https://github.com/SeanConnelly/ItsCrunchTime#the-next-lot-to-pick). It skips lots that have expired or have 21 days or less left
- Finds lots that have to ship this week, and tells the warehouse system to pick a lot first if all of it will be used. If not, the user decides
- Writes off expired lots, when the user approves
- Finds purchase orders that are not needed, shows how many baskets could be late without them, and cancels them when the user approves

Humidity:

- Reads the forecast from a weather service outside IRIS, and the humidity measured at the dock
- Creates an issue when either is above the limit
- Tells the warehouse system to put cookies and candy away on arrival, when the user approves

![Four screens: the Dashboard, Issues, Baskets and Reports](https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/docs/images/screens.png)

## Requirements and specification

The requirements and specification is the project documentation, in one PDF of 86 pages. It describes how the warehouse works today, the problems and what they cost, the 54 functional requirements, the design, the decision rules, the screens and the test plan. Each requirement names the problem it comes from.

[Open the requirements and specification (PDF)](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/docs/crunch-time-requirements-and-specification.pdf)

[![The cover and the first page of the contents](https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/docs/images/specification.png)](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/docs/crunch-time-requirements-and-specification.pdf)

## Screens

### Dashboard

Shows inbound, inventory, packing and outbound on one screen. The first column lists the open issues in each area and what each is worth, with overdue issues in red. The other cards show:

- How often each supplier delivers on time. In the contest's data this is between 55.6% and 67%
- Stock that is too close to its expiry date to ship, which is 52.6% of the units on hand
- Store orders past their ship date, by store
- Revenue by basket, shipped and still to ship
- Humidity for the next seven days, and the next lots to pick
- The packing plan for the next 14 days, and the baskets that are short

![The Dashboard: four rows, for inbound, inventory, packing and outbound](https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/docs/images/dashboard.png)

### Issues

Lists the open issues, grouped by how soon they need a decision. Each shows what it is worth, such as lost sales or the cost of a write-off. In each group, issues that leave stores without baskets come first, then the highest amount. Select an issue to see what was checked and the options. The recommended option is selected. The Accept button carries out the chosen option, for example by sending a replacement order to the warehouse system and a claim to the carrier.

![The Issues screen. FedEx cannot account for two shipments to stores. The options are to send a replacement or to open a trace.](https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/docs/images/issue-late-delivery.png)

In this example, FedEx cannot account for two deliveries to stores. Of the 52 late shipments, 36 are to stores, shown here, and 16 are from suppliers.

For a shortage, the options come from an SCO Scenario Analysis run. Each option brings forward one open purchase order line. SCO tests each option on a snapshot of the data, and a business rule recommends one. If no order or delivery covers the shortage, the user can instead keep the component for the baskets that earn most from it.

![A shortage of Dark Chocolate Santas, with three orders that could be brought forward and a chart of the stock to the end of January](https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/docs/images/issue-shortage.png)

Humidity works in the same way. Three days above 70% are forecast, with 44,051 units of cookies and candy on hand. The recommended option tells the warehouse system to put cookies and candy away as soon as they arrive, and to cover goods stored near the doors.

![Forecast humidity is above 70% from Monday to Wednesday, with two options and a table of the forecast for each day](https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/docs/images/issue-humidity.png)

### Baskets

Shows the baskets wanted each day to the end of the plan. Green goes out on the day, and amber waits for a component. The table names the component, the first day and the baskets affected. It can also use the rate that stores order at now, instead of the demand plan. Deliveries are counted on the day each supplier usually delivers. A shortage issue uses the dates that were asked for, so it can show a shortage some days earlier.

![The Baskets screen: a bar for each day, green for baskets that go out and amber for those that wait, above a table of the components they are waiting for](https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/docs/images/baskets.png)

### Reports and Settings

Reports has two reports. One is a weekly list, for head office, of stock that is too close to its expiry date to ship. The other compares the season so far, 20 November to 11 December, with a projection of the same weeks with Crunch Time SCO in use. The projection is an estimate, and this report does not change when the data changes. Settings holds the limits, the supplier contacts and the role that receives each kind of issue.

### Power BI

This report shows which supplier to call first. It ranks the suppliers by their overdue units of components that are short. The file contains the contest's data, so it opens without a connection. It is described in [src/bi/README.md](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/bi/README.md).

![The Power BI report](https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/src/bi/which-supplier-first.png)

## How it works

Crunch Time SCO uses the data model, KPIs, issues, Scenario Analysis and workflow of InterSystems SCO. It adds the definitions of the problems, the processes that handle them, and the connections to other systems.

![Architecture. SCO's data model feeds cubes and KPIs, which raise SCO issues. Each issue starts a business process. The process calls the outside systems through operations, receives replies through services, uses SCO Scenario Analysis, updates the SCO records, and creates an SCO workflow task if a decision is needed.](https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/docs/images/architecture.png)

1. A KPI defines each kind of problem. SCO checks the KPIs every minute and raises an issue for each record that matches.
2. SCO starts the business process named in the KPI.
3. The process collects what it needs, for example by asking the carrier. For late shipments, a business rule classifies the answer.
4. If no decision is needed, the process updates the SCO record or sends an instruction to the warehouse system. When the record no longer matches the KPI, SCO closes the issue.
5. If a decision is needed, the process saves the options and a recommendation with the SCO issue, creates an SCO workflow task, and waits.
6. When the user accepts an option, the screen completes the SCO workflow task. The process continues and carries out the option, for example by sending a replacement order to the warehouse system. It then reports the result to SCO, which closes the issue.
7. If the problem is still there later, for example because a supplier has not replied, the issue is checked again.

This is part of the KPI for late store deliveries. `analysisService` is the name of the process that SCO starts. The KPI counts the records in an IRIS BI cube. `Overdue` selects the shipments that are not delivered and are more than three days past the expected date.

```json
{
  "name": "CCStoreDeliveryOverdue",
  "baseObject": "SalesShipment",
  "issueKpi": true,
  "analysisService": "Store Delivery Overdue",
  "deepseeKpiSpec": {
    "cube": "CCStoreShipments",
    "kpiMeasure": "%COUNT",
    "kpiConditions": ["[delivery].[H1].[delivery].&[Overdue]"]
  }
}
```

### Which orders can be cancelled

SCO raises an issue when a component has an open purchase order line that can be cancelled. Each line is tried in 16 cases: the demand plan or higher demand, usual or late deliveries, and new goods that keep 42, 49, 56 or 365 days. A line can be cancelled only if no basket is later without it in any case.

| Answer | Lines | Cost |
|---|---|---|
| Cancel: not needed | 99 | $198,500 |
| Review before it ships: needed only in a harder case, or to keep the minimum stock | 99 | $145,016 |
| Chase: needed and late | 11 | $6,976 |
| Keep: needed | 134 | $187,065 |

Of the 99 lines to cancel, 42 ($73,970) are partly shipped, or due to ship so soon that they may have left already. The option says how many to ask the supplier about first. The table is for the contest's data as supplied. After an install the amount to cancel is $200,537, because suppliers and carriers have given new dates by then.

The rules are plain Python, in [order_rules.py](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCo/Python/order_rules.py). [CrunchCo.OrderRules](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCo/OrderRules.cls) runs them inside IRIS with Embedded Python, and stores an answer for each line. SCO Scenario Analysis then tests the options on a snapshot: cancel the lines that are not needed, also cancel those that only keep the minimum stock, also cancel all the lines to review, or leave them.

![Caramel Popcorn Tin: cancelling 17 lines saves $33,150 and makes no basket late. The other options cancel more lines, with a warning about the minimum stock or the number of baskets that could be late.](https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/docs/images/issue-surplus.png)

When the user accepts, the lines are worked out again, and a line that may now be needed is not cancelled. Nothing is offered for a component if its demand plan is missing or ends in under 30 days, if store orders have nearly stopped, or if one of its records cannot be read.

### What SCO does and what was added

| | InterSystems SCO | Added by Crunch Time SCO |
|---|---|---|
| Data | Data model and REST API | Tables for humidity readings, the original dates of order lines, the answer for each open order line, the baskets that can go out, and changes to settings |
| KPIs | KPI engine and predefined cubes | [15 KPIs](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCo/Kpi), of which 9 raise issues, and [7 cubes](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCo/Cube) for records and conditions that the predefined cubes do not cover, such as the limits on the Settings screen |
| Issues | Raises and closes them, and starts the process | [16 BPL processes](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCo/Process): one for each of the 9 issue KPIs, and 7 for other steps, such as waiting for a supplier's reply. [9 business rules](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCo/Rule) |
| Scenario Analysis | Snapshots, runs and results | [2 templates](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCo/Scenario), for shortages and surplus orders |
| Workflow | Tasks and completion, with IRIS workflow | Five roles, the options, and the actions that follow |
| Integration | Production items that run the analyses | Services and operations for the carriers, suppliers, warehouse, purchasing, weather and email |
| Screens | REST API | Five screens and a REST service. The service reads the SCO records with SQL, and completes a decision through SCO's workflow |

Three things were added because SCO does not cover them here:

- `Cube Refresh` keeps the added cubes up to date. SCO's own task refreshes only its predefined cubes.
- `Issue Upkeep` reopens an issue if the problem returns, and withdraws tasks that are no longer needed. It also sets the status of the SCO issue and its analysis record when a task is waiting or the process has finished. SCO's own check misses a task that is created after a call to another system.
- `CrunchCo.Projection` projects the stock of each component. SCO's `PredictInventory` reads the live tables, and Scenario Analysis needs a projection of the snapshot it is testing.

## One late shipment, from issue to closed

Shipment `e6e5ca3e` carries three baskets to the store Giftly Online. It was due on 7 December and SCO has no delivery recorded. The screenshot shows the IRIS message trace for this shipment, with the carrier's answer selected. The table adds the HTTP call, and the times the issue was raised and closed.

![IRIS Visual Trace. SCO's Run Issue Analysis calls Store Delivery Overdue, which sends a ShipmentQuery to Carrier Tracking UPS, receives a CarrierAnswer with the status Delivered, and sends a ShipmentUpdate to Shipment Records](https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/docs/images/iris-trace.png)

| Time | Step | Data |
|---|---|---|
| 17:30:00.331 | SCO raises an issue | KPI `CCStoreDeliveryOverdue` |
| 17:31:30.804 | SCO starts the process `Store Delivery Overdue` | `IssueAnalysisRequest` |
| 17:31:30.807 | The process asks UPS | `GET /shipments/e6e5ca3e-1919-4b87-a390-5fee5f7c7b8d` |
| 17:31:30.815 | UPS answers | `{"status":"Delivered","deliveredAt":"2026-12-06 10:15:00","signedBy":"Receiving", ...}` |
| | The rule `ShipmentVerdict` classifies the answer | `Delivered` |
| 17:31:30.816 | The process updates the shipment in SCO | `status = DELIVERED`, `actualTimeOfArrival = 2026-12-06 10:15:00` |
| 17:32:00.326 | SCO checks the KPI again and closes the issue | `resolutionType = noLongerValid` |

The data is dated 11 December 2026, and the trace was recorded on 18 December. The issue was open for two minutes, mostly in a queue behind the other issues raised after a reset. SCO starts one queued analysis at each call interval of `Queue Issue Analysis`, which is 1 second here and 30 seconds by default. `Queue Scenario Analysis` works the same way, and is 2 seconds here.

The same process handles the other answers. If the shipment is on its way, the process records the new date and, if the date has changed, emails the store. If the carrier cannot account for the shipment, it creates a task for the warehouse manager. This is the process in the IRIS Business Process Designer:

![Part of the process Store Delivery Overdue. After Ask the carrier and the rule What it means, it branches three ways: Delivered, On its way, and Lost. Lost creates a task with two options: wait and open a trace, or send a replacement.](https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/docs/images/iris-process.png)

### The production

The connections, processes and roles are items in one IRIS production, `CrunchCo.Production`. SCO's own items, such as `Run Issue Analysis` and `Run Scenario Analysis`, run in it too.

![The production in the Management Portal, running: 13 services, 19 processes and 20 operations, all green](https://raw.githubusercontent.com/SeanConnelly/ItsCrunchTime/main/docs/images/iris-production.png)

## What is simulated

CrunchCo is the fictional company in the contest. The orders, shipments, stock, suppliers and stores are the contest's dataset. These outside systems are simulated:

- The carriers: FedEx, UPS and DHL
- The suppliers' replies
- The warehouse system (Bayline) and the purchasing system (Ledgerline)
- The weather service
- The humidity sensor at the dock
- Email, which is written to a folder

The weather service is a Python program in its own container, outside IRIS: [src/weather/server.py](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/weather/server.py). Its requests and replies follow the format of [Open-Meteo](https://open-meteo.com/en/docs), a public weather service.

The other simulators run in the same IRIS instance. The production calls the carriers, the warehouse and purchasing over HTTP. The simulated suppliers and sensor are items in the production, and the suppliers exchange files with it. Their code is in [src/CrunchCoSim](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCoSim).

The answers of the carriers, the suppliers, the weather service and the dock sensor are in a dataset of our own: [src/dataset](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/dataset/README.md). It adds what the contest's dataset does not have, such as where a late shipment is. The warehouse system answers by fixed rules. The figures are the same after every install.

To connect a real carrier, set the address and credentials on its operation, and change the operation class if its paths or JSON differ. The warehouse and purchasing systems are connected in the same way.

The data is a snapshot of Friday 11 December 2026, and Crunch Time SCO treats that day as today.

## Assumptions

- Today is 11 December 2026, the last day of the contest's data.
- The demand plan is used as given. It runs to 31 January and does not fall after Christmas. If demand does fall, more of the open orders are not needed, and the January shortages are smaller.
- The demand plan and the store orders describe the same demand. For each day, the larger of the two is used, not the sum.
- New goods keep for at least 42 days after they arrive. The data does not say. Apart from Candy Canes, nothing in stock has more than 51 days left. If goods keep only 38 days, no basket in the demand plan is late, but up to 165 units are short in the hardest case tested.
- A purchase order line can be cancelled until the day it is due to ship. The supplier may charge for it, so the user decides.
- Stock can ship to a store if it has more than 21 days before it expires.
- Humidity is high above 70% for a day or more. The contest does not give a limit.

The shelf life of new goods, the 21 days and the 70% are on the Settings screen.

## Bonus table

| Bonus Title | Proof | Added |
|---|---|---|
| Embedded Python | [CrunchCo.OrderRules](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCo/OrderRules.cls), with [order_rules.py](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCo/Python/order_rules.py) and [sco_records.py](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCo/Python/sco_records.py) | 3 |
| Docker Container Usage | [docker-compose.yml](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/docker-compose.yml), [install.sh](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/install.sh); the commands are under [Install](https://github.com/SeanConnelly/ItsCrunchTime#install), and a warehouse task to try under [Try it](https://github.com/SeanConnelly/ItsCrunchTime#try-it) | 2 |
| IPM Package Deployment | [crunch-time-sco in the IPM registry](https://pm.community.intersystems.com/packages/crunch-time-sco), [module.xml](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/module.xml), [CrunchCo.Package](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCo/Package.cls); the install command and how to check it are under [Install with IPM](https://github.com/SeanConnelly/ItsCrunchTime#install-with-ipm) | 2 |
| Online Demo | [itscrunchtime.developer.iris-cloud.app](https://itscrunchtime.developer.iris-cloud.app) on InterSystems Developer Cloud. The sign-in form is filled in with the demo account, `sam` / `sam`. The demo goes back to its installed state 30 minutes after a visitor's last change ([Dockerfile](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/Dockerfile), [CrunchCoDemo](https://github.com/SeanConnelly/ItsCrunchTime/tree/main/src/CrunchCoDemo)) | 2 |
| Build Your Own Dataset | [Four data files and their description](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/dataset/README.md), loaded into three new tables by [CrunchCoSim.Dataset](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCoSim/Dataset.cls) | 3 |
| Business Intelligence Visualization | [Power BI report](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/bi/which-supplier-first.pbix) and [its description](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/bi/README.md) | 3 |
| Video | [Crunch Time SCO on YouTube](https://www.youtube.com/watch?v=ooT-XdOqLHs) | 3 |
| Find a Bug in Supply Chain Orchestrator | Six bugs reported in [issue 118](https://github.com/intersystems-community/sco-bug-reports/issues/118). First bug: [one bad issue KPI stops `SC_MasterTask` for every KPI](https://github.com/intersystems-community/sco-bug-reports/issues/118) (finding 1). Second bug: [an issue is never marked as waiting for a person](https://github.com/intersystems-community/sco-bug-reports/issues/118) (finding 2) | 3 |
| Complete the Survey | Done, 20 December 2026 | 1 |
| First Article on Developer Community | [It’s Crunch Time! Building Better Software with AI](https://community.intersystems.com/post/it%E2%80%99s-crunch-time-building-better-software-ai) | 2 |
| Second Article on Developer Community | Link to follow | |

Total claimed: 24 points.

## Install

You need Docker with Compose, a Bash shell, 4 GB of free memory, 12 GB of free disk space and internet access. The scripts do not use `sudo`, and the images download without an account.

```bash
git clone https://github.com/SeanConnelly/ItsCrunchTime.git
cd ItsCrunchTime
./install.sh
```

The script starts the containers, downloads the contest's dataset, loads it, and waits until SCO has raised and analysed the issues. This takes 8 to 9 minutes once the images are downloaded. It has been tested on Ubuntu, and not on Windows or macOS.

When it finishes, open `http://localhost:52773/crunchco/index.html`. The user name is `superuser` and the password is `SYS`. The sign-in form is already filled in with them, so press Sign in.

| Variable | Default | Meaning |
|---|---|---|
| `HR_WEB_PORT` | 52773 | Web port on the host |
| `HR_SUPERSERVER_PORT` | 1972 | Superserver port on the host |
| `HR_AS_OF_DATE` | 2026-12-11 | The day treated as today |

To remove the containers and their data, run `docker compose down -v`.

## Install with IPM

Use this to add Crunch Time SCO to an SCO Community Edition 2026.1 container that has no data of its own. It needs internet access and the `/external` volume of the SCO setup.

The SCO image does not include IPM. Install it first, in an IRIS terminal in the namespace `%SYS`:

```
set r=##class(%Net.HttpRequest).%New(),r.SSLConfiguration="ISC.FeatureTracker.SSL.Config" do r.Get("https://pm.community.intersystems.com/packages/zpm/latest/installer"),$system.OBJ.LoadStream(r.HttpResponse.Data,"c")
zpm "enable -community"
```

Then, in the namespace `SC`:

```
zpm "install crunch-time-sco"
do ##class(CrunchCo.Package).Check()
```

To install from a clone instead, copy the folder into the container and run `zpm "load <folder>"`.

`Check()` prints a line for each part. Two lines say "wait a few minutes" until SCO has analysed the issues. The screens are at `/crunchco/index.html`.

The package uses SCO's account `superuser` with the password `SYS`. For another account, add `-D ScoUser=<user> -D ScoPassword=<password>` to the install command.

A package cannot add a container, so the weather service runs as a Python program beside IRIS. After a restart of the container, start it again with `do ##class(CrunchCo.Package).Weather()`. `reset.sh` works only with `install.sh`.

## Try it

Open `http://localhost:52773/crunchco/index.html` and press Sign in. The form is filled in with the user name `superuser` and the password `SYS`.

1. Open **Dashboard**. The first column shows 18 problems that need a decision. SCO holds one issue for each record, and the screens group those of the same kind, such as 36 late deliveries to stores.
2. Open **Issues** and select the **Late** row for **Store deliveries** to see what the carriers answered.
3. Select **Send a replacement**, then **Accept**. A replacement order goes to the warehouse system and a claim to FedEx. The messages are in the production, under `Warehouse System` and `Carrier Tracking FedEx`.
4. Select the **Short** row for **Dark Chocolate Santas** and compare the three options.

To put the data back to its installed state, run `./reset.sh`. The issues return within a few minutes. Settings that were changed are kept.

### The next lot to pick

A REST service takes a component and returns the lot in stock that expires next. It skips lots that have expired or expire too soon to ship. For Peppermint Bark:

```bash
curl -u superuser:SYS http://localhost:52773/crunchco/api/nextlot/PART002
```

```json
{
  "component": "PART002",
  "name": "Peppermint Bark (8 oz)",
  "asOf": "2026-12-11",
  "usableFrom": "2027-01-02",
  "skipped": { "expired": 0, "shortDated": 3 },
  "lot": {
    "record": "1c9129bd-4003-4e36-a232-46e49e7400e1",
    "quantity": 1560,
    "expiryDate": "2027-01-02",
    "location": "LOC-WARE-001"
  }
}
```

Three lots were skipped because they have 21 days or less until they expire. The limit can be changed on the Settings screen.

### The production, process and rule

To open these pages on your own installation, sign in to the Management Portal as `superuser`:

| Page | Address |
|---|---|
| Production | `http://localhost:52773/csp/sc/EnsPortal.ProductionConfig.zen?PRODUCTION=CrunchCo.Production` |
| Process | `http://localhost:52773/csp/sc/EnsPortal.BPLEditor.zen?BP=CrunchCo.Process.StoreDeliveryOverdue.BPL` |
| Rule | `http://localhost:52773/ui/interop/rule-editor/index.html?$NAMESPACE=SC&rule=CrunchCo.Rule.ShipmentVerdict` |

For a trace, select `Carrier Tracking UPS` in the production, then Messages, then a message.

## Tests

There are [18 workflow tests](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/ui-tests/flows.mjs), [browser tests](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/ui-tests/screens.mjs) of the five screens, and [unit tests](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/src/CrunchCo/Test) of the next lot, the projection, the order rules, late arrivals, the Power BI views and use on days after the install. The workflow and browser tests change the data. Run `./reset.sh` before each of them. Their commands are at the top of each file.

## Next steps

- Raise an issue when store orders and the demand plan differ, or when the plan is missing. Today the Baskets screen shows it
- Read the expiry date of new goods on arrival, so that how long they keep is measured and not assumed
- Let the user see what a change to a setting would do before saving it

## License

[MIT](https://github.com/SeanConnelly/ItsCrunchTime/blob/main/LICENSE)
