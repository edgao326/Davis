"""Davis Python scripting API (docs/03-architecture.md §13)."""
import os

_rpc = None

try:
    import numpy as _np
except Exception:
    _np = None


def _set_rpc(fn):
    global _rpc
    _rpc = fn


def _call(method, params=None):
    if _rpc is None:
        raise RuntimeError("davis module must be used inside a Davis scripting session")
    return _rpc(method, params or {})


def _to_array(values):
    if _np is not None:
        return _np.array(values, dtype=float)
    return list(values)


def _from_sequence(values):
    if _np is not None and hasattr(values, "tolist"):
        values = values.tolist()
    return [None if v is None else float(v) for v in values]


class TableProxy:
    def __init__(self, name):
        self.name = name

    def columns(self):
        res = _call("table.read", {"table": self.name})
        return res.get("columns", [])

    def __getitem__(self, column):
        res = _call("table.read", {"table": self.name, "column": column})
        return _to_array(res["values"])

    def __setitem__(self, column, values):
        _call("table.write", {
            "table": self.name,
            "column": column,
            "values": _from_sequence(values),
        })


class MatrixProxy:
    def __init__(self, name):
        self.name = name

    def values(self):
        res = _call("matrix.read", {"matrix": self.name})
        rows = res["rows"]
        cols = res["columns"]
        flat = res["values"]
        if _np is not None:
            return _np.array(flat, dtype=float).reshape((rows, cols))
        return [flat[r * cols:(r + 1) * cols] for r in range(rows)]

    def set_values(self, data):
        if _np is not None and hasattr(data, "tolist"):
            data = data.tolist()
        if data and isinstance(data[0], (list, tuple)):
            rows = len(data)
            cols = len(data[0])
            flat = [float(v) for row in data for v in row]
        else:
            rows = None
            cols = None
            flat = [float(v) for v in data]
        params = {"matrix": self.name, "values": flat}
        if rows is not None:
            params["rows"] = rows
            params["columns"] = cols
        _call("matrix.write", params)


class FigureProxy:
    def __init__(self, name):
        self.name = name

    def add_series(self, tbl, x=None, y=None, kind="scatter", label=None):
        tname = tbl.name if isinstance(tbl, TableProxy) else str(tbl)
        params = {"figure": self.name, "table": tname, "kind": kind}
        if x is not None:
            params["x"] = x
        if y is not None:
            params["y"] = y
        if label is not None:
            params["label"] = label
        _call("figure.addSeries", params)
        return self

    def export(self, path, dpi=300):
        expanded = os.path.expanduser(path)
        _call("figure.export", {"figure": self.name, "path": expanded, "dpi": dpi})


def tables():
    return _call("project.list")["tables"]


def table(name):
    names = tables()
    if name not in names:
        raise KeyError(f"Table not found: {name}")
    return TableProxy(name)


def new_table(name, columns, roles=None):
    cols = {k: _from_sequence(v) for k, v in columns.items()}
    res = _call("table.create", {"name": name, "columns": cols, "roles": roles or {}})
    return TableProxy(res["name"])


def matrix(name):
    names = _call("project.list")["matrices"]
    if name not in names:
        raise KeyError(f"Matrix not found: {name}")
    return MatrixProxy(name)


def plot(tbl, x=None, y=None, kind="scatter", title=None):
    tname = tbl.name if isinstance(tbl, TableProxy) else str(tbl)
    res = _call("figure.create", {
        "table": tname,
        "x": x,
        "y": y,
        "kind": kind,
        "title": title or tname,
    })
    return FigureProxy(res["name"])


def fit(tbl, x=None, y=None, model="linear", order=2):
    tname = tbl.name if isinstance(tbl, TableProxy) else str(tbl)
    return _call("analysis.fit", {
        "table": tname,
        "x": x,
        "y": y,
        "model": model,
        "order": order,
    })


def log(text, title="Python"):
    _call("results.add", {"title": title, "text": str(text)})
