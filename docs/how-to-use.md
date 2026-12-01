# How to Use the Dashboard

Connecting the dashboard to your own Report Server takes about five minutes.
You only need to change two parameters; every visual and measure is calculated
from your data after the first refresh.

## Prerequisites

| Requirement | Details |
|---|---|
| **Power BI Desktop (optimized for Report Server)** | Use the version that matches your Power BI Report Server release, so that you can publish the file back to the server. |
| **Read access to the catalog database** | A login with `db_datareader` on the Report Server database (default name `ReportServer`, or `PBIReportServer`). |
| **Enough execution history** | The server keeps 60 days of logs by default. For year-to-date views, see [Execution Log Retention](execution-log-retention.md). |

## Step 1: Pick a version and open it

Download one of the files in [`dashboard/`](https://github.com/MostafaTabiefar/Report-Server-Monitoring/tree/main/dashboard) and open it in Power BI Desktop:

| File | Language |
|---|---|
| [`Report-Server-Monitoring-EN-v2.13.pbix`](../dashboard/Report-Server-Monitoring-EN-v2.13.pbix) | English |
| [`Report-Server-Monitoring-FA-v2.13.pbix`](../dashboard/Report-Server-Monitoring-FA-v2.13.pbix) | Persian |

Both files ship **without data**, so the visuals are empty until you refresh.

## Step 2: Point the parameters at your server

1. On the **Home** tab, open the **Transform data** drop-down and choose **Edit parameters**.
2. Fill in the two parameters:

   | Parameter | Example |
   |---|---|
   | **Server** | `dashboards` or `SQLHOST\INSTANCE` |
   | **Database** | `PBIReportServer` |

3. Click **OK**, then **Apply changes** when Power BI asks.

## Step 3: Refresh

Click **Refresh** on the **Home** tab. Power BI connects to the catalog database
and loads the data. If it asks for credentials, choose **Windows** (or **Database**)
authentication with the login from the prerequisites.

## Step 4: Explore

- Start on the **Home** page; the buttons under *Detail Contents* open each detail page.
- Use the period buttons (**Today, 7 Days, 30 Days, 90 Days, Last 6 Months, YTD**) to change the time window. The default is the last 30 days.
- Most pages have slicers for folder, dashboard, user and path.

## Step 5 (optional): Publish and schedule

1. **File → Save as → Power BI Report Server** and choose a folder.
2. In the Report Server web portal, open the report's **Manage → Scheduled refresh** and add a daily refresh plan.
3. Make sure the stored data source credentials can read the catalog database.

## Troubleshooting

| Symptom | What to check |
|---|---|
| *Cannot connect to the server* | The **Server** parameter (including instance name) and that the SQL Server port is reachable from your machine. |
| *Login failed* or *permission denied* | The login has `db_datareader` on the catalog database, not only on `master`. |
| Visuals show only the last ~60 days | The execution log retention is still at its default. See [Execution Log Retention](execution-log-retention.md). |
| The *Schedule Refresh Monitoring* page is empty | No subscriptions or scheduled refresh plans exist on the server yet. |
