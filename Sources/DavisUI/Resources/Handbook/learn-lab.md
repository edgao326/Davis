---
title: From measurements to a report
summary: One lab, start to finish: import, check, analyse, plot and report.
keywords: lab, tutorial, workflow, student, IB, internal assessment, report, cooling, Newton's law of cooling, measurements
---

The function bar along the top of the window follows the order of a lab: **Data**, **Explore**, **Analyze**, **Plot**, **Report**. Work from left to right and every result stays linked to the table it came from.

Start the tutorial, or open the finished lab to compare with your own.

[Start the tutorial](davis://tutorial/lab-report) [Open the finished lab](davis://sample/cooling-lab)

## The experiment

A beaker of hot water cools for ten minutes and its temperature is read every 30 s with a thermometer good to ±0.5 °C. One reading, at 330 s, was missed. A second table records how far the temperature fell in an insulated and a plain cup over eight trials each.

## 1. Bring the data in

Choose **Data ▸ Import…** and open `cooling-lab.csv`. The preview shows the separator, the column types and the first rows before anything is added. You can also copy cells from a spreadsheet and choose **Data ▸ Paste with Preview…**. See [Importing data](tables-importing).

[Data ▸ Import…](davis://command/file.importData) [Data ▸ Paste with Preview…](davis://command/edit.pastePreview)

## 2. Check units, types and roles

In the preview each column shows its detected type and a Unit field. Keep the unit in the column name, such as `Time (s)`, or type it in the Unit field; graphs take their axis titles from the column. Check that each column is a number column, and give the uncertainty column the Y Error role. See [Columns](tables-columns).

## 3. Look before you analyse

Select a column and choose **Explore ▸ Summarize**. It reports how many values were used and how many are missing. An empty cell or `NA` is missing: Davis leaves it out and says so. See [Missing and excluded data](learn-missing-data).

[Explore ▸ Summarize](davis://command/table.statisticsColumns)

## 4. Choose the analysis from the question

Pick the question you are asking, not the test you have heard of. A trend over time is a fit; two cups are a comparison of two groups. See [Choosing an analysis](learn-choosing).

## 5. Make the figure

Choose **Plot ▸ Create Graph…**. Use a scatter plot for separate readings, with error bars from the uncertainty column. See [Making a figure](figures-making).

[Plot ▸ Create Graph…](davis://command/plot.gallery)

## 6. Fit and check

Choose **Analyze ▸ Fit a Relationship…**, pick the model the physics predicts, and weight it by the uncertainty. Read each parameter with its standard error, then the residuals. See [Checking a fit](learn-fit-checks).

[Analyze ▸ Fit a Relationship…](davis://command/analysis.fit.wizard)

## 7. Write and export the report

Select the fit result and choose **Report ▸ Add to Notebook**, then add the figure the same way. Open the Notebook with **Report ▸ Open Notebook** and write the conclusion with the numbers, their uncertainties and the counts. Freeze the blocks when the numbers are final, then choose **Report ▸ Export Notebook…** for a Markdown report with its figures; the method, settings and counts travel with the numbers. See [Writing a supported conclusion](learn-reporting).

[Report ▸ Add to Notebook](davis://command/report.addToNotebook) [Report ▸ Open Notebook](davis://command/view.notebook) [Report ▸ Export Notebook…](davis://command/file.exportNotebook)

## Try it on new data

`pilot-spring.csv` (mass and extension of a spring) and `pilot-reaction.csv` (reaction times with each hand) are in the sample data. Use the same steps: a straight-line fit for the spring, and **Analyze ▸ Compare Two Groups…** for the reaction times.
