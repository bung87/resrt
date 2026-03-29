# JavaScript Engine Options for resrt

## Current: JavaScriptCore (JSC)

**Why we use it:**
- ✅ Pre-installed on macOS/iOS (system framework)
- ✅ Fast, mature, Apple-maintained
- ✅ C API is stable

**Drawbacks:**
- ❌ macOS only (by default - Linux ports exist but complex)
- ❌ Large dependency (part of WebKit)

```
ReScript → .bs.js → JSC (our runtime) → Result
```

## Alternative 1: QuickJS (Fabrice Bellard)

**What it is:**
- Small, embeddable JS engine by FFmpeg author
- Single C file (~1MB compiled)
- ES2020 support

**Pros:**
- ✅ Cross-platform (Windows, Linux, macOS)
- ✅ Tiny (1MB vs JSC's ~20MB)
- ✅ Easy to embed
- ✅ Good performance

**Cons:**
- ❌ Slower than JSC on macOS
- ❌ Not pre-installed

```nim
# Using QuickJS instead of JSC
import quickjs

proc execute*(runtime: Runtime, code: string) =
  let ctx = JS_NewContext()
  JS_Eval(ctx, code.cstring, code.len.csize_t, "<input>", 0)
  # ... similar API to JSC
```

## Alternative 2: MuJS

**What it is:**
- Tiny embeddable JS interpreter
- Just C code, no dependencies

**Pros:**
- ✅ Extremely small (~200KB)
- ✅ Simple C API

**Cons:**
- ❌ ES5 only (no modern JS features)
- ❌ Much slower

## Alternative 3: Node-API (Still Node.js)

**What it is:**
- Embed Node.js itself

**Pros:**
- ✅ Full Node.js compatibility
- ✅ npm modules work

**Cons:**
- ❌ Huge (80MB+)
- ❌ Slow startup
- ❌ Defeats the purpose of resrt!

## The Real Question: Can We Avoid JS Entirely?

**Option A: ReScript → Nim Compiler**

Write a compiler that converts ReScript directly to Nim:

```rescript
// ReScript
let x = Int64.of_int(42)
Js.log(x)
```

```nim
# Generated Nim
let x = 42'i64
echo x
```

**Why we DON'T do this:**
- Massive undertaking (write a compiler from scratch)
- ReScript is actively maintained - we'd fork/duplicate effort
- Lose ecosystem compatibility

**Option B: JS → Nim Transpiler**

Convert the generated `.bs.js` to Nim:

```javascript
// Generated JS
var Caml_int64 = require("caml_int64");
var x = Caml_int64.of_int(42);
```

```nim
# Generated Nim (hypothetical)
import caml_int64
let x = camlInt64OfInt(42)
```

**Why we DON'T do this:**
- JavaScript is dynamic, Nim is static - hard to translate
- Runtime JS features (eval, dynamic imports) don't map well
- Still need to implement Caml_* primitives anyway

## What We Actually Want

The ideal is:

```
ReScript → .bs.js → [Tiny JS Engine] → Result
                     (QuickJS/MuJS)
```

This would give us:
- Cross-platform (not just macOS)
- Small binary size
- Fast startup
- No external dependencies

## Current Trade-off

| Engine | Size | Speed | Portable | Pre-installed |
|--------|------|-------|----------|---------------|
| JSC | ~20MB | Fast | ❌ | ✅ macOS |
| QuickJS | ~1MB | Good | ✅ | ❌ |
| MuJS | ~200KB | Slow | ✅ | ❌ |
| Node.js | 80MB | Fast | ✅ | ❌ |

## Recommendation

**Keep JSC for now** (macOS focus), but:

1. **Add QuickJS backend** for Linux/Windows support
2. **Abstract the JS engine** so we can swap:

```nim
type
  JSEngine* = enum
    jeJSC       # macOS (current)
    jeQuickJS   # Cross-platform
    jeNode      # Full Node compat (optional)

proc execute*(engine: JSEngine, code: string) =
  case engine:
    of jeJSC:      executeJSC(code)
    of jeQuickJS:  executeQuickJS(code)
    of jeNode:     executeNode(code)
```

This way:
- macOS users get fast JSC
- Linux/Windows users get QuickJS
- Both run the same `.bs.js` files
