# Davis Operation Manual

Version 1.0 · for macOS 15 or later

Davis is a native macOS app for scientific tables, figures and live data analysis. This manual
explains how to operate every part of the app, from installing it to exporting a figure for
publication. Each chapter can be read on its own.

Inside the app, the **Davis Handbook** (**Help ▸ Davis Handbook**, ⌘?) has searchable short pages
on the same topics, and **Help ▸ Operation Manual** opens this document in its own window.

## Contents

1. Installing and starting Davis
2. The window
3. Projects and files
4. Tables
5. Formulas
6. Importing and exporting data
7. Matrices
8. Figures
9. Analysis
10. The Results panel
11. Python scripting
12. Learning inside the app
13. Settings
14. Keyboard shortcuts
15. Coming from SciDAVis
16. Troubleshooting

---

## 1. Installing and starting Davis

### 1.1 Requirements

- A Mac with macOS 15 (Sequoia) or later, Apple silicon or Intel.
- Optional: Python 3.9 or later, for scripting (chapter 11). Davis does not install Python.

### 1.2 Installing

1. Open the `Davis-1.0.0.dmg` disk image.
2. Drag **Davis** onto the **Applications** folder shown in the same window.
3. Eject the disk image.

If macOS says Davis "cannot be opened because the developer cannot be verified", the copy is
not notarized. Control-click Davis in Applications, choose **Open**, then click **Open** again.
macOS remembers the choice.

### 1.3 The Welcome window

When Davis starts it shows the **Welcome to Davis** window. Reopen it at any time with
**Window ▸ Welcome to Davis** (⇧⌘1).

![Welcome window, Samples](images/welcome-samples.png)

- **Left column**: **New Project**, **Open…**, **Import Data…**, and your recent projects.
- **Samples**: ten ready-made projects. Click one to open it as a new untitled copy; the original
  is never changed.
- **Learn**: six guided tutorials. A checkmark marks the ones you have finished.
- **Show this window at launch**: turn it off to start with an empty project instead.

![Welcome window, Learn](images/welcome-learn.png)

---

## 2. The window

Each project opens in one window. The window has six parts.

![Main window with a table and a figure side by side](images/shell-two-panes.png)

| Part | Where | What it does |
|---|---|---|
| Toolbar | Top | Create items, import, plot, analyze, choose figure tools, export, search commands |
| Sidebar | Left | Lists every table, matrix, figure, fit and note in the project |
| Editor area | Centre | Open items as tabs; can be split into two panes |
| Inspector | Right | Settings for the active item and its selection: **Format**, **Data**, **Analysis** |
| Panel | Bottom | **Results** cards and the Python **Console** |
| Status bar | Bottom edge | What is open, the hint for the current tool, statistics of the selection |

### 2.1 Toolbar

From left to right:

| Button | Action |
|---|---|
| Sidebar | Show or hide the sidebar (⌃⌘S) |
| **＋** Create | New Table, Matrix, Note, Folder, or a new plot from the Plot gallery |
| Import | **File ▸ Import Data…** (⇧⌘I) |
| Plot | Opens the Plot gallery (section 8.1) |
| Analyze | Opens the **Analysis** tab of the inspector |
| Figure tools | Select, Zoom, Pan, Data Reader, Range, Text, Line, Arrow. Shown only while a 2D figure is active |
| Export | Export the table as CSV or LaTeX, the results, the figure, or all figures |
| Quick Actions | The command palette (⌘K) |
| Inspector | Show or hide the inspector (⌥⌘I) |

Hover over any button to see its name. A button that cannot be used right now is dimmed, and
its tooltip says why.

### 2.2 Sidebar

- Items are grouped under **Tables**, **Plots**, **Fits** and **Notes**. Folders you make with
  **File ▸ New ▸ Folder** (⇧⌘N) appear inside these groups.
- Click an item to open it in the focused pane. If it is already open, its tab becomes active.
- Type in the **Filter** field at the top to show only items whose names match.
- Drag items to reorder them or to move them into a folder.
- Control-click an item for Open, Open in Split, Rename, Duplicate, Move To, Export and Delete.
- The **＋** button at the bottom of the sidebar is the same as the Create button.

### 2.3 Tabs and split panes

- Each open item has a tab. Closing a tab (⌘W, or the × on the tab) does not delete the item;
  it stays in the sidebar.
- **＋** at the end of the tab strip creates a new item.
- **View ▸ Open in Split** (⌘\\) opens a second pane to the right, so a table and its figure can
  be seen together. **View ▸ Close Split** returns to one pane.
- **View ▸ Next Tab** (⌃⇥) and **Previous Tab** (⌃⇧⇥) move between tabs.
- The pane you last clicked is the focused pane. It drives the inspector and the sidebar
  selection.

### 2.4 Inspector

The inspector follows what is selected. It has three tabs:

- **Format**: how the active item looks (columns and formulas for a table; figure, axes, series
  and text for a figure).
- **Data**: which data a figure series uses.
- **Analysis**: setting up and editing fits and other analyses (chapter 9).

Section headers with an ⓘ button open the matching Handbook page.

### 2.5 Panel and status bar

**View ▸ Show Panel** (⇧⌘Y) shows or hides the bottom panel with its **Results** and
**Console** tabs.

The status bar shows, from left to right: the active item and its size (for example
`Table1 · 30 × 2`), the hint for the current tool, and statistics of the selected cells
(count, sum, mean, standard deviation, minimum, maximum).

### 2.6 Quick Actions (command palette)

Press **⌘K** or click the magnifying glass. Type a few letters of any command, item name,
Handbook page or sample, then press Return. Arrow keys move through the list and Esc closes it.
Each row shows the menu the command lives in and its shortcut. Commands that cannot run right
now are listed with the reason.

![Quick Actions](images/palette.png)

---

## 3. Projects and files

A **project** holds four kinds of items:

- **Tables**: columns of numbers, text or dates.
- **Matrices**: a grid of numbers with X and Y coordinates.
- **Figures**: one or more plot layers on a page of a fixed physical size.
- **Notes**: plain text, including Python scripts.

Fits and other analyses are stored in the project too, with links to the data they use.

### 3.1 Creating, opening and saving

| Task | Command |
|---|---|
| New empty project | **File ▸ New Project** (⌘N) |
| New table / matrix / note / folder | **File ▸ New ▸ …** (⌘T, ⌃⌘M, ⌥⌘N, ⇧⌘N) |
| Open a project | **File ▸ Open…** (⌘O), or double-click a `.davis` file in Finder |
| Recent projects | **File ▸ Open Recent** or the Welcome window |
| Open a sample | **File ▸ Open Sample ▸ …** |
| Save | **File ▸ Save** (⌘S) |
| Save a copy | **File ▸ Duplicate** |
| Rename or move the file | **File ▸ Rename…**, **File ▸ Move To…** |
| Go back to the saved version | **File ▸ Revert To ▸ Last Saved** |
| Close the active tab | **File ▸ Close Tab** (⌘W) |
| Close the project window | **File ▸ Close Project** (⇧⌘W) |

Davis uses standard macOS documents: the window title shows **Edited** when there are unsaved
changes, and you can click the title to rename the project or see its versions.

### 3.2 The `.davis` file

A `.davis` project is a package (a folder that Finder shows as one file). It contains
`project.json` (items, formulas and analyses), `workspace.json` (open tabs and layout), a
`data/` folder with the numbers, and `preview.png`, the thumbnail of the first figure.

### 3.3 Undo

Every change, including an import, a paste, a fit or a Python script run, is one undo step.
Use **Edit ▸ Undo** (⌘Z) and **Edit ▸ Redo** (⇧⌘Z). The number of undo levels is set in
**Settings ▸ General**.

---

## 4. Tables

![A table with a formula column](images/table-formula.png)

### 4.1 Entering data

- Click a cell and type to replace its contents. Double-click a cell, or press Return, to edit
  the existing text.
- **Return** commits and moves down, **Tab** commits and moves right, **Esc** cancels.
- Paste (⌘V) tab- or comma-separated text from a spreadsheet. The table grows when the pasted
  block is larger than the table. **Edit ▸ Paste Transposed** (⌥⌘V) swaps rows and columns.
- Text typed into a numeric column that is not a number is refused, and the status bar says why.
  Nothing is converted silently.
- Clearing a numeric cell leaves it empty. Plots and analyses skip empty cells.

### 4.2 Selecting

- Click a cell, drag across cells, or Shift-click to extend a range.
- Click a column header to select the column; ⌘-click or Shift-click headers to select several.
- Click a row number to select the row; click the top-left corner to select everything (⌘A).
- **Edit ▸ Go to Cell…** (⌃G) jumps to a row and column.
- **Edit ▸ Find…** (⌘F) opens a find bar above the table with Match Case, Previous, Next, Replace
  and Replace All.

![Find and replace](images/find-replace.png)

### 4.3 Columns, roles and types

Each column header shows the column name and, under it, its role. A coloured bar at the top of
the header shows the role at a glance. A trailing `ƒ` marks a column made by a formula or an
analysis.

| Role | Used for |
|---|---|
| X | Horizontal values |
| Y | Vertical values |
| Z | Third coordinate (3D plots) |
| xErr / yErr | Error bars in X or Y |
| Lbl | Text labels |
| – | Not used for plotting |

When you plot, each Y column pairs with the nearest X column to its left, and error columns next
to it attach automatically.

Set a column's role with **Table ▸ Role**, the header's context menu, or the **Role** pop-up in
the inspector. Set its type with **Table ▸ Type**: **Numeric**, **Text** or **Date & Time**.

![Column settings in the inspector](images/table-metadata.png)

The **Column** section of the inspector also has **Name**, **Format** (Automatic, Decimal,
Scientific), **Decimal places**, **Unit**, **Long Name** (used for axis titles) and **Comment**.
With several columns selected, these fields edit them all at once.

The **Table** section has the table **Name**, the **Display Label** (the title of new plots),
the number of **Rows** and **Columns**, and **Show comment row**.

### 4.4 Changing the shape of a table

All of these are in the **Table** menu and the header or cell context menu:

- **Add Column**, **Insert Column Left/Right**, **Insert Row Above/Below**.
- **Delete Columns**, **Delete Rows**, **Clear** (empties the selected cells).
- **Dimensions…** sets exact row and column counts.
- The **＋** at the right end of the header row adds a column.

### 4.5 Filling, sorting and normalizing

- **Table ▸ Fill ▸ Row Numbers** or **Random Values** fills the selected column.
- **Table ▸ Sort Columns…** sorts the selected columns; **Sort Table…** reorders whole rows by a
  leading column.
- **Table ▸ Normalize ▸ Columns** or **Selection** scales values to the range 0 to 1.
- **Table ▸ Convert to Matrix** makes a matrix from the table's numbers.

### 4.6 Masking

**Table ▸ Mask** excludes the selected cells from plots and fits without deleting them. Masked
cells stay visible with a tint. **Unmask** brings them back; **Clear All Masks** unmasks the
whole table. In a figure, you can also click a point and press Delete to mask its cell.

### 4.7 Statistics

Select numeric column headers and open **Statistics** in the menu bar or table toolbar.
The same tools are available by right-clicking a column header.

- **Column Statistics** summarizes each selected column. **Row Statistics** summarizes each
  row across the selected columns. Both include count, mean, sample standard deviation,
  variance, sum, minimum and maximum. Column Statistics also reports standard error and median.
- **Quartiles** reports minimum, Q1, median, Q3, maximum and the interquartile range (Q3 − Q1).
- **Pearson Correlation** compares two columns for a linear relationship. **Spearman
  Correlation** compares their ranks, averaging tied ranks. Both use only rows with two usable
  values. A constant column or fewer than two pairs leaves the coefficient blank.
- **Frequency Count** bins one numeric column and lists each bin's start, count, running total
  and running percentage. Turn off **Automatic** in the Analysis inspector to set the bins.

The tools skip empty, masked and non-finite cells. Their output tables update as source data changes.

For a quick look, the status bar always shows count, sum, mean, standard deviation, minimum and
maximum of the selected cells.

---

## 5. Formulas

A formula column computes its values from other columns and stays current when they change.

### 5.1 Writing a formula

1. Select a column.
2. Type an expression in the **Formula ▸ Expression** field of the inspector, or choose
   **Table ▸ Edit Formula…** (⌥⌘=).
3. Press Return. Davis fills every row.

```
sin(col("x")) / col("x")
2*col("A") + 1
```

- `i` is the row number, starting at 1.
- `col("name")` refers to another column by name. Click a column chip under the expression to
  insert it.
- **Insert Function** lists every function with its signature, a description and an example.
- If a formula has an error, or formulas refer to each other in a loop, the message appears
  under the expression in plain words. The column keeps its last good values until the formula
  works again.
- To stop a column from updating, remove its formula; its current values stay as plain data.

### 5.2 Functions

Davis has 49 functions in these groups: basic arithmetic, trigonometric, exponential and
logarithmic, rounding, statistics, special functions, and table functions. The complete list is
in **Help ▸ Function Reference**.

---

## 6. Importing and exporting data

### 6.1 Importing a text file

Choose **File ▸ Import Data…** (⇧⌘I), the Import button in the toolbar, or **Import Data…** in
the Welcome window. You can also drag a file from Finder onto the sidebar.

![Import sheet](images/import-sheet.png)

The sheet shows a live preview of the file. Davis detects the separator, the decimal mark, the
header row and the text encoding; cells it cannot read as numbers are shown in red and counted
in the footer.

| Option | Choices |
|---|---|
| Import as | New table · New columns · New rows · Replace current table |
| Separator | Automatic, comma, tab, semicolon, spaces, or custom |
| Decimal | Point or comma (European files are detected automatically) |
| Header | Use the first line as column names |
| Skip lines | Ignore lines at the top of the file |
| Comments | Skip lines that start with a chosen prefix |
| Missing values | Words treated as empty cells, such as `NA` |
| Encoding | UTF-8, with Latin-1 as a fallback |

In the preview, each column header has a type and a role menu. Set them before you click
**Import**. The import is one undo step.

### 6.2 Importing an image as a matrix

**File ▸ Import Image as Matrix…** reads a PNG, JPEG, TIFF, BMP, GIF, HEIC or WebP image into a
matrix. Choose the channel (luminance, red, green, blue or alpha) and the scale (0–255 or 0–1).

### 6.3 Importing a SciDAVis project

**File ▸ Import SciDAVis Project…** converts a `.sciprj` or `.sciprj.gz` file into a new Davis
project: folders, tables, matrices, notes, formulas and figures with their styles. A report
lists anything that could not be carried over. See chapter 15.

### 6.4 Exporting

| What | Command |
|---|---|
| Active table as CSV | **File ▸ Export ▸ Table as CSV…** |
| Active table as a LaTeX table | **File ▸ Export ▸ Table as LaTeX…** |
| Result cards | **File ▸ Export ▸ Results…** |
| Active figure | **File ▸ Export ▸ Figure…** (section 8.8) |
| Every figure, to a folder | **File ▸ Export ▸ All Figures…** |

The Export button in the toolbar has the same commands.

---

## 7. Matrices

A matrix is a grid of numbers with X and Y coordinates, used for heatmaps, contours and 3D
surfaces.

![Matrix editor](images/matrix.png)

- Create one with **File ▸ New ▸ Matrix** (⌃⌘M), **Table ▸ Convert to Matrix**, or an image
  import.
- **Matrix ▸ Dimensions…** sets rows and columns; **Coordinates…** sets the X and Y range.
- **Matrix ▸ Edit Formula…** (⌥⌘=) fills the matrix from an expression in `i`, `j`, `x` and `y`,
  for example `exp(-(x^2+y^2))`.
- **Transpose**, **Mirror Horizontally**, **Mirror Vertically** and **Invert** change the matrix;
  **Determinant** puts its determinant in the Results panel.
- The **Image** tab above the grid shows the matrix as a heatmap.
- **Insert Rows**, **Delete Rows**, **Insert Columns**, **Delete Columns** and **Clear** act on
  the selected rows, columns or cells; they are also in the grid's right-click menu.
- **Convert to Table** turns it into columns.

To plot a matrix, open it and choose a matrix type from the Plot gallery (Heatmap, Contour) or
**Plot ▸ 3D ▸ Matrix Surface**.

---

## 8. Figures

![A figure with its inspector](images/figure-s03.png)

### 8.1 Making a plot

1. In a table, select the columns to plot (for example an X column and one or more Y columns).
2. Click **Plot** in the toolbar, or open the **Plot** menu.
3. Choose a plot type.

![Plot gallery](images/plot-gallery.png)

The footer of the gallery says, in one sentence, which columns will become X, Y and error bars
before you click. The new figure opens beside the table. With a figure active, the gallery adds
a series to it instead.

When the selected columns look like a decay curve, the gallery also offers
**Scatter + Exponential Decay Fit**, which plots the data and fits it in one step.

### 8.2 Plot types

| Group | Types |
|---|---|
| Lines and points | Line, Scatter, Line + Symbol, Spline, Steps, Drop Lines, Area |
| Bars and statistics | Columns, Bars, Histogram, Box, Pie |
| Vectors and functions | Vectors, Function curves |
| Matrices | Heatmap, Contour |
| 3D (**Plot ▸ 3D**) | Matrix Surface, Function Surface…, XYZ Scatter, XYZ Line, XYZ Bars |

Histograms choose a bin width automatically. For fixed bins, select a histogram and go to
**Format ▸ Series ▸ Histogram Bins**. Turn off **Automatic bins**, enter the start, end and
positive bin width, then click **Apply Bins**. Box plots show quartiles, whiskers, the mean and
outliers. **Plot ▸ Plot Gallery…** opens the full gallery.

**Plot ▸ Function…** creates a 2D curve from an expression without a table. Choose
Cartesian y(x), parametric x(t) and y(t), or polar r(t) with an optional angle θ(t).
The default polar angle is t in radians. Enter increasing range limits and a sample
count from 2 to 10,000. To overlay a function on data, use **Data ▸ Add Function…**
in the existing figure and choose its layer. Use **Edit Function…** to revise it.

### 8.3 Selecting and editing on the canvas

- The figure is a page of a fixed physical size. It looks exactly like the exported file.
- Click any element (page, layer, axis, axis title, tick labels, series, legend, text, line,
  arrow) to select it. The inspector switches to it, and a breadcrumb above the canvas shows the
  path, for example `Figure ▸ Layer 1 ▸ Series "signal"`. Click a crumb to select that level.
- Double-click a text, title or legend to edit it in place.
- Drag the legend, texts, lines and arrows to move them.
- With a series selected, Option-drag a point to move it. This changes the table, and is one
  undo step. Click a point and press Delete to mask it.
- **View ▸ Zoom In** (⌘+), **Zoom Out** (⌘−) and **Zoom to Fit** (⌘0) change the view. Pinch to
  zoom on a trackpad.
- **Figure ▸ Rescale to Show All** (⇧⌘R) resets the axes to show all data.
- In **Format ▸ Axes ▸ Ticks and Labels**, set tick direction, label visibility, format,
  or rotation. On linear axes without date labels, enter the major step (0 for automatic)
  and choose how many minor ticks to draw between major ticks. Decimal and scientific
  formats have a precision control; date labels accept a custom date pattern. To label
  ticks with a text column, choose **From text column** and select the column: tick value
  0 maps to the first row.

### 8.4 Figure tools

The tool buttons in the toolbar appear while a figure is active. Esc returns to Select.

| Tool | How to use it |
|---|---|
| Select | Select, move and edit elements |
| Zoom | Drag a rectangle to zoom the axes; Option-click to zoom out |
| Pan | Drag the plot area to move the visible range |
| Data Reader | Move over a series to read x, y and the row; left and right arrow keys step along it |
| Range | Drag the two markers to choose the part of the data an analysis uses |
| Text | Click to place a text and type. `^` starts a superscript, `_` a subscript |
| Line | Drag to draw a line |
| Arrow | Drag to draw an arrow |

The status bar shows a hint for the active tool and the cursor coordinates over a plot.

### 8.5 The Format inspector

The **Format** tab has four scopes at the top. Clicking on the canvas switches to the right one.

- **Figure**: page size preset and size, theme, font and font size, layers and their
  arrangement.
- **Axes**: for each axis (bottom, left, top, right): show, title, scale (Linear, Log10, Ln,
  Reciprocal), range (automatic, or from–to), inverted, major and minor ticks, tick direction,
  labels, line, and grid lines.
- **Series**: the list of series (eye button to hide one, drag to reorder), and for the selected
  series its legend label, plot type, axes, line (style, width, colour), symbol (shape, size,
  fill, edge), fill and error bars.
- **Text**: content, size, style, colour, alignment and frame of the selected text, legend,
  line or arrow.

![Axes settings](images/figure-inspector-axes.png)
![Series settings](images/figure-inspector-series.png)

The **Data** tab lists the series and their source columns. Choose the layer if the figure has
more than one, then click **Add Series…** to choose a table, X and Y columns, optional numeric
X and Y uncertainty columns, and a plot type. Use **Row number** if there is no X column.
**Edit Data…** changes an existing series' columns without resetting its style. Table role changes
do not replace these explicit column selections. **Show in Table** opens the source table in the split.

### 8.6 Two Y axes, layers and panels

- Select a series and use **Format ▸ Series ▸ Axis Assignment** to choose **Bottom** or
  **Top** for its horizontal axis and **Left** or **Right** for its vertical axis.
  Assigning a series to **Top** or **Right** shows that axis. Set its title and range
  in **Format ▸ Axes**. The Two Y Axes sample shows how separate axes can compare units.
- **Figure ▸ Add Layer** puts the second layer beside the first, each with its own axes.
  **Figure ▸ Arrange Layers 2 × 2** lays
  out four layers in a grid. **Arrange** in the **Layers** section of the Figure scope has the
  other arrangements: 2 Stacked, 2 Side by Side, 2 × 2 and One per Series. **Remove Layer**
  deletes the selected layer.

### 8.7 Sizes and themes

Each figure has a physical size, so type and line weights come out right in print.

- **Size presets**: Default (432 × 324 pt), Single column, 1.5 column, Double column, Square,
  Slide 16:9, and custom width × height.
- **Themes**: Modern (the default), Plain, Boxed, Grid and Presentation.

New figures use **Modern**: Avenir Next type, slate axes with an open frame, short minor ticks,
soft gridlines along the value axis, and a muted colour-blind-safe palette. **Plain** is a
classic publication preset. Choose a theme in the **Figure** scope of the inspector; the page
stays white in Dark Mode, because that is what you will print and export.
Default size and theme are set in **Settings ▸ Figures**.

### 8.8 Exporting, copying and printing

**File ▸ Export ▸ Figure…** saves the active figure:

- **PDF**: lines stay sharp and text stays selectable. Best for papers.
- **SVG**: for web pages and drawing apps.
- **PNG**: at 72, 150, 300 or 600 dpi or a custom resolution, with a white or transparent
  background. The sheet shows the resulting size in pixels.

**File ▸ Export ▸ All Figures…** saves every figure in the project into one folder.
**Edit ▸ Copy Figure** puts the figure on the clipboard as PDF and PNG, ready to paste into
Keynote, Pages, Word or PowerPoint. **File ▸ Print…** (⌘P) prints it at its physical size.

### 8.9 3D plots

Choose a type from **Plot ▸ 3D**: a surface from a matrix or a function, or a scatter, line or
bar plot from three table columns with roles X, Y and Z. Drag to rotate, and scroll or pinch to
zoom. The Format inspector sets the axes, colour scale and style. The view is saved with the
project.

![3D matrix surface](images/3d-matrix.png)

---

## 9. Analysis

Every fit, filter, smoothing and transform in Davis is **live**: it stays linked to its input
columns. Edit an input cell and the output columns, the curve on the figure and the result card
all update.

![Gaussian fit in the Analysis tab](images/analysis-gauss.png)

### 9.1 How an analysis works

1. Select a series on a figure (or columns in a table).
2. Choose a command from the **Analysis** menu, or click **Analyze** in the toolbar.
3. The **Analysis** tab of the inspector opens with four blocks:
   - **Input**: the series, the range (all data, or the range set with the Range tool), and
     weighting.
   - **Model** or **Parameters**: what the analysis does.
   - **Output**: what is created, for example the fit curve with 100 points or at the same x as
     the data, and an optional residuals column.
   - **Result**: the numbers, or a plain-language message if something went wrong.
4. While you change the settings, a dashed preview curve shows the result on the figure.
   Nothing changes in the project until you click **Fit** (or **Run**). **Revert** discards the
   changes.

**Update when data changes**, at the bottom of the tab, keeps the analysis live. Turn it off to
freeze the current output. To edit an existing analysis later, select its curve or its result
table, or click **Edit Analysis** on its result card.

### 9.2 Curve fitting

| Command | What it does |
|---|---|
| **Analysis ▸ Quick Fit ▸ Linear** | Straight line |
| **Quick Fit ▸ Polynomial…** | Polynomial of a chosen order |
| **Quick Fit ▸ Exponential Decay** | `y0 + A·exp(−x/t)` |
| **Quick Fit ▸ Gaussian** | Gaussian peak on a baseline |
| **Quick Fit ▸ Lorentzian** | Lorentzian peak on a baseline |
| **Analysis ▸ Multi-Peak Fit…** | Several peaks on a shared baseline |
| **Analysis ▸ Custom Fit…** | Any expression you type |

A quick fit runs at once with automatic starting values, then shows the result in the Analysis
tab, where you can adjust it. Fits use the Levenberg–Marquardt method by default (the method,
tolerance and iteration limit are in **Settings ▸ Fitting**).

**Reading the result**

- **Parameter ± error**: each fitted value with its standard error.
- **χ²/dof**: near 1 means the curve fits within the stated errors. Much larger than 1 means the
  model does not suit the data, or the errors are too small.
- **R²**: near 1 means the model explains most of the variation.

**Weighting**: when points have different uncertainties, set **Weighting** to the Y error
column. A yErr column next to the Y column is picked up automatically.

**Fixed parameters**: tick **Fixed** next to a parameter to keep it at the value you type.

**Custom fit**: type an expression in `x`, such as `y0 + A*exp(-x/t)`. Every unknown name becomes
a parameter. Give starting values, fix parameters, or set bounds. **Save as My Function** keeps
the model for other projects.

**Multi-peak fit**: set the number of peaks, then click **Pick Centres** and click each peak on
the figure; the status bar says which peak is next, and Esc cancels. The result lists each
peak's centre, width and area with errors.

### 9.3 Signal processing and calculus

| Command | What it does |
|---|---|
| **Analysis ▸ Smooth…** | Savitzky–Golay (keeps peak heights), moving average, or FFT smoothing |
| **Analysis ▸ FFT Filter…** | Low-pass, high-pass, band-pass or band-block, with an option to keep the DC offset |
| **Analysis ▸ FFT…** | Frequency spectrum: frequency, real, imaginary, amplitude and phase columns; any length |
| **Analysis ▸ Correlate** / **Autocorrelate** | Cross-correlation of two selected columns, or of one with itself, by lag |
| **Analysis ▸ Convolve** / **Deconvolve** | Combines the first selected column with the second as a response, or removes it |
| **Analysis ▸ Interpolate…** | Linear, cubic spline or Akima, at evenly spaced points |
| **Analysis ▸ Integrate…** | Running integral, with the total area on a result card |
| **Analysis ▸ Differentiate** | Slope at each point |
| **Analysis ▸ Translate ▸ Vertical / Horizontal** | Shift a curve by clicking a start and an end point on the figure |

In the Analysis tab, the correlation form measures how alike two signals are at each lag, and
the convolution form convolves or deconvolves a signal with a response.

---

## 10. The Results panel

Fits, statistics and other analyses put a **card** in the **Results** tab of the bottom panel
(⇧⌘Y), newest first.

![A fit result card](images/results-fit-card.png)

Each card shows the analysis name, the time, every parameter as `value ± error`, and one line of
statistics. Hover over a card for its actions:

- **Copy**: plain text.
- **Copy as Markdown** and **Copy as LaTeX**: a table ready for a document.
- **Edit Analysis**: open the analysis in the inspector.
- **Delete**: remove the card.

Type in **Filter results** to find a card. **File ▸ Export ▸ Results…** saves all cards to a file.

---

## 11. Python scripting

Davis runs Python scripts with a Python 3 that is already on your Mac. It never installs or
changes Python.

### 11.1 Setting up Python

Davis looks for Python in this order: the path chosen in Settings, the `DAVIS_PYTHON`
environment variable, Homebrew, pyenv, and `/usr/bin/python3`. Version 3.9 or later is needed.
If none is found, the Console says "Python was not found on this Mac" with a button to set it up.

![Python console](images/console.png)

### 11.2 Running scripts

- **Console**: open the **Console** tab of the bottom panel, type a line of Python and press
  Return. Variables persist between lines until you restart Python.
- **Script notes**: a note can hold a script. Its header shows the Python status with **Run** and
  **Stop**. Output appears in the Console.
- Everything a script changes in the project is one undo step. **Stop** interrupts a running
  script.

### 11.3 The `davis` module

```
import davis
t = davis.table("Table1")            # read a table by name
t["y2"] = [v * 2 for v in t["y"]]    # write a column
for name in davis.tables():           # list every table
    print(name)
```

The module also has `new_table`, `matrix`, `plot`, `fit` and `log`. Values come back as NumPy
arrays when NumPy is installed, and as lists otherwise.

---

## 12. Learning inside the app

### 12.1 Davis Handbook

**Help ▸ Davis Handbook** (⌘?) opens a reading window with a contents list and a search field.
Its pages are short, link to each other, and have buttons that open the matching sample or start
a tutorial. **Help ▸ Function Reference**, **Coming from SciDAVis** and **Keyboard Shortcuts**
open specific pages.

![Davis Handbook](images/handbook-page.png)

### 12.2 Tutorials

Six guided tutorials are in the Welcome window's **Learn** tab and in **Help ▸ Tutorials**:

1. Your first plot
2. Import a data file
3. Plot a function
4. Fit a curve
5. Clean a noisy signal
6. Export for publication

A tutorial shows a **Guide bar** above the editor with the current step. Do the step yourself
and the bar moves on by itself, or click **Do It for Me**. The arrows move between steps, and
the bar can be collapsed.

![Guide bar](images/guide-bar.png)

### 12.3 Samples

Ten sample projects are in the Welcome window's **Samples** tab and in **File ▸ Open Sample**:
First Plot, Two Y Axes, Fit with Error Bars, Function Plots, Exponential Decay, Multi-Peak
Spectrum, Signal Processing, Statistics, Matrix and Contour, and Time Series. Each opens as an
untitled copy you are free to change.

---

## 13. Settings

Open **Davis ▸ Settings…** (⌘,).

![Settings, General](images/settings-general.png)

| Pane | Settings |
|---|---|
| General | Show Welcome window at launch · Undo levels · Default location for new projects (Documents by default) |
| Tables | New table size · Number format · Decimal separator (System, Period, Comma) · Missing-value words |
| Figures | Default theme · Default size · PNG export DPI |
| Fitting | Algorithm (Scaled L-M, Unscaled L-M, Nelder-Mead) · Tolerance · Maximum iterations · Curve points |

---

## 14. Keyboard shortcuts

**Help ▸ Keyboard Shortcuts** lists every shortcut in the app. The main ones:

| Shortcut | Command |
|---|---|
| ⌘N | New Project |
| ⌘T | New Table |
| ⌃⌘M | New Matrix |
| ⌥⌘N | New Note |
| ⇧⌘N | New Folder |
| ⌘O | Open… |
| ⌘S | Save |
| ⌘W | Close Tab |
| ⇧⌘W | Close Project |
| ⇧⌘I | Import Data… |
| ⌘P | Print… |
| ⌘Z / ⇧⌘Z | Undo / Redo |
| ⌘X / ⌘C / ⌘V | Cut / Copy / Paste |
| ⌥⌘V | Paste Transposed |
| ⌘A | Select All |
| ⌘D | Duplicate |
| ⌘F | Find… |
| ⌃G | Go to Cell… |
| ⌥⌘= | Edit Formula… |
| ⌃⌘S | Show Sidebar |
| ⌥⌘I | Show Inspector |
| ⇧⌘Y | Show Panel |
| ⌘\\ | Open in Split |
| ⌃⇥ / ⌃⇧⇥ | Next Tab / Previous Tab |
| ⌘+ / ⌘− / ⌘0 | Zoom In / Zoom Out / Zoom to Fit |
| ⌘K | Quick Actions… |
| ⇧⌘R | Rescale to Show All |
| ⌃⌘F | Enter Full Screen |
| ⌘M | Minimize |
| ⇧⌘1 | Welcome to Davis |
| ⌘? | Davis Handbook |

**In a table**: arrow keys move, Shift extends the selection, Return edits or commits and moves
down, Tab commits and moves right, Esc cancels, Delete clears.

**On a figure**: Esc returns to the Select tool; Delete masks the selected point; left and right
arrows step the Data Reader.

---

## 15. Coming from SciDAVis

Davis keeps the work you did in SciDAVis, and replaces floating windows and dialogs with one
window and an inspector.

| SciDAVis | Davis |
|---|---|
| Project Explorer | Sidebar |
| Graph window | Figure |
| Plot Details dialog | Figure inspector (Format tab) |
| Curve | Series |
| Set Column Values | Formula field in the inspector |
| Fit Wizard | Analysis tab |
| Results Log | Results panel |
| Export Graph | **File ▸ Export ▸ Figure…** |
| Import ASCII | **File ▸ Import Data…** |

Open an old project with **File ▸ Import SciDAVis Project…**, or with **File ▸ Open…**. The
original file is never changed; save the result as a new `.davis` project.

---

## 16. Troubleshooting

| Problem | What to do |
|---|---|
| macOS will not open Davis | Control-click Davis in Applications and choose **Open** (section 1.2) |
| A plot is empty | Check that the columns have roles X and Y, and that the cells are not text or masked |
| Numbers imported as text | In the import sheet, check the decimal mark and the separator |
| A formula shows an error | Read the message under the expression and check the column names in `col("…")` |
| The fit did not converge | Check that the model suits the data; give better starting values or fix a parameter |
| χ²/dof is far from 1 | The model may be wrong, or the error column is too small or missing |
| A result does not update | Make sure **Update when data changes** is on for that analysis |
| Python was not found | Install Python 3.9 or later (for example with Homebrew), then choose it in Settings |
| Something changed by mistake | Press ⌘Z. Every import, paste, analysis and script is one undo step |

For anything not covered here, search the Davis Handbook (⌘?) or Quick Actions (⌘K).
