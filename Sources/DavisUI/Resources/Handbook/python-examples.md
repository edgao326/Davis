---
title: Examples
summary: Short Python recipes.
keywords: python, examples, batch, fit, export, automation
---

## Double a column

```
import davis
t = davis.table("Table1")
t["y"] = [v * 2 for v in t["y"]]
```

## List every table

```
import davis
for name in davis.tables():
    print(name)
```
