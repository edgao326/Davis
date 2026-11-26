---
title: The davis module
summary: Read and change tables and figures from Python.
keywords: python, davis module, api, table, figure, fit, export, script
---

Scripts run from the Python console can `import davis`.

```
import davis
t = davis.table("Table1")
t["y2"] = [v * 2 for v in t["y"]]
```

Everything a script changes is one undo step.

Next: [Examples](python-examples).
