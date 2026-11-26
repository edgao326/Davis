#!/usr/bin/env python3
"""Out-of-process JSON-RPC 2.0 host for Davis Python scripting (architecture §13)."""
import io
import json
import os
import signal
import sys
import traceback

_real_in = sys.stdin
_real_out = sys.stdout
_rpc_id = 0
_pending_commands = []


def _send(obj):
    line = json.dumps(obj, allow_nan=True) + "\n"
    _real_out.write(line)
    _real_out.flush()


class _StreamWriter(io.TextIOBase):
    def __init__(self, name):
        self._name = name

    def write(self, text):
        if text:
            _send({"jsonrpc": "2.0", "method": "output", "params": {"stream": self._name, "text": text}})
        return len(text)

    def flush(self):
        pass


def rpc_call(method, params=None):
    """Synchronous request from Python to the Davis app over the JSON-RPC channel."""
    global _rpc_id
    _rpc_id += 1
    req_id = _rpc_id
    _send({"jsonrpc": "2.0", "id": req_id, "method": method, "params": params or {}})
    while True:
        line = _real_in.readline()
        if not line:
            raise EOFError("Davis host channel closed")
        msg = json.loads(line)
        if "method" in msg and "id" not in msg:
            if msg["method"] == "interrupt":
                raise KeyboardInterrupt()
            continue
        if msg.get("id") == req_id and ("result" in msg or "error" in msg):
            if "error" in msg and msg["error"] is not None:
                err = msg["error"]
                raise RuntimeError(err.get("message", str(err)))
            return msg.get("result")
        _pending_commands.append(msg)


def _sigint_handler(signum, frame):
    raise KeyboardInterrupt()


def main():
    signal.signal(signal.SIGINT, _sigint_handler)
    sys.stdout = _StreamWriter("stdout")
    sys.stderr = _StreamWriter("stderr")

    # Expose rpc_call to the davis module.
    import davis
    davis._set_rpc(rpc_call)

    namespace = {"__name__": "__main__", "davis": davis}

    while True:
        try:
            if _pending_commands:
                msg = _pending_commands.pop(0)
            else:
                line = _real_in.readline()
                if not line:
                    break
                line = line.strip()
                if not line:
                    continue
                msg = json.loads(line)
        except KeyboardInterrupt:
            continue
        except Exception:
            break

        method = msg.get("method")
        req_id = msg.get("id")
        params = msg.get("params") or {}

        if method == "shutdown":
            if req_id is not None:
                _send({"jsonrpc": "2.0", "id": req_id, "result": {"status": "ok"}})
            break
        elif method == "interrupt":
            continue
        elif method == "exec":
            code = params.get("code", "")
            name = params.get("name", "<console>")
            try:
                compiled = compile(code, name, "exec")
                exec(compiled, namespace, namespace)
                _send({"jsonrpc": "2.0", "id": req_id, "result": {"status": "ok"}})
            except KeyboardInterrupt:
                _send({"jsonrpc": "2.0", "id": req_id, "result": {"status": "interrupted"}})
            except BaseException:
                tb = traceback.format_exc()
                _send({"jsonrpc": "2.0", "id": req_id, "result": {"status": "error", "traceback": tb}})


if __name__ == "__main__":
    main()
